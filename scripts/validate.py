#!/usr/bin/env python3
"""Validate every skill in skills/ and the template. Exit 1 on any error.

Checks: frontmatter (name equals folder, description 1-300 chars), required sections,
relative links to references/, scripts/ and assets/ exist and every such file is linked,
scripts are executable with a shebang and pass a syntax check (.ps1 only in windows-* skills, with
comment-based help, parsed when pwsh is installed), marketplace.json lists every skill exactly
once, and no AI vendor names appear in skill files.
"""
import json
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SECTIONS = ["Inputs to collect", "Procedure", "Verification", "Output", "Rules", "Common mistakes"]
NAME = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
VENDORS = re.compile(r"\b(" + "|".join(["cla" + "ude", "anthro" + "pic", "open" + "ai"]) + r")\b", re.I)
LINK = re.compile(r"((?:references|scripts|assets)/[A-Za-z0-9_.\-]+)")
PS_HELP = re.compile(r"<#(?:(?!#>).)*^\s*\.SYNOPSIS\b", re.S | re.M)
PS_PARSE = (
    "$e = $null; [void][System.Management.Automation.Language.Parser]::ParseFile($env:PS1_FILE, [ref]$null, [ref]$e); "
    "if ($e) { [Console]::Error.WriteLine(\"line $($e[0].Extent.StartLineNumber): $($e[0].Message)\"); exit 1 }"
)
errors = []


def err(where, msg):
    errors.append(f"{where}: {msg}")


def frontmatter(text):
    if not text.startswith("---\n"):
        return None
    end = text.find("\n---", 4)
    if end < 0:
        return None
    fields = {}
    for line in text[4:end].splitlines():
        if ":" in line and not line.startswith(" "):
            key, value = line.split(":", 1)
            fields[key.strip()] = value.strip()
    return fields


def check_skill(folder, is_template=False):
    path = os.path.join(folder, "SKILL.md")
    rel = os.path.relpath(path, ROOT)
    if not os.path.isfile(path):
        err(rel, "missing")
        return None
    text = open(path, encoding="utf-8").read()
    fm = frontmatter(text)
    if fm is None:
        err(rel, "no YAML frontmatter")
        return None
    name, desc = fm.get("name", ""), fm.get("description", "")
    if not NAME.match(name):
        err(rel, f"invalid name '{name}'")
    if not is_template and name != os.path.basename(folder):
        err(rel, f"name '{name}' must equal folder '{os.path.basename(folder)}'")
    if not 1 <= len(desc) <= 300:
        err(rel, f"description must be 1-300 chars (is {len(desc)})")
    if is_template:
        return name
    for section in SECTIONS:
        if f"\n## {section}" not in text:
            err(rel, f"missing section '## {section}'")
    links = set(LINK.findall(text))
    for link in links:
        if not os.path.exists(os.path.join(folder, link)):
            err(rel, f"broken link {link}")
    for sub in ("references", "scripts", "assets"):
        d = os.path.join(folder, sub)
        if not os.path.isdir(d):
            continue
        for f in sorted(os.listdir(d)):
            fp = os.path.join(d, f)
            frel = os.path.relpath(fp, ROOT)
            if f"{sub}/{f}" not in links:
                err(frel, "not linked from SKILL.md")
            if sub == "scripts":
                check_script(fp, frel)
    for dirpath, _, files in os.walk(folder):
        for f in files:
            fp = os.path.join(dirpath, f)
            try:
                content = open(fp, encoding="utf-8").read()
            except UnicodeDecodeError:
                err(os.path.relpath(fp, ROOT), "not UTF-8 text")
                continue
            if VENDORS.search(content):
                err(os.path.relpath(fp, ROOT), "mentions an AI vendor")
    return name


def check_script(fp, frel):
    if not os.access(fp, os.X_OK):
        err(frel, "not executable")
    first = open(fp, encoding="utf-8").readline()
    if not first.startswith("#!"):
        err(frel, "no shebang")
    if fp.endswith(".ps1"):
        check_powershell(fp, frel)
        return
    if fp.endswith(".py"):
        cmd = [sys.executable, "-c", "import ast,sys; ast.parse(open(sys.argv[1]).read())", fp]
    else:
        cmd = ["bash", "-n", fp]
    result = subprocess.run(cmd, capture_output=True, text=True)
    if result.returncode != 0:
        err(frel, "syntax error: " + (result.stderr.strip().splitlines() or ["?"])[-1])


def check_powershell(fp, frel):
    skill = os.path.basename(os.path.dirname(os.path.dirname(fp)))
    if not skill.startswith("windows-"):
        err(frel, "PowerShell is only for Windows-only skills (name starts with 'windows-')")
    text = open(fp, encoding="utf-8").read()
    if not text.isascii():
        err(frel, "not ASCII (Windows PowerShell 5.1 would misread it)")
    if not PS_HELP.search(text):
        err(frel, "no comment-based help with .SYNOPSIS")
    pwsh = shutil.which("pwsh")
    if not pwsh:
        print(f"note: {frel}: syntax not checked, pwsh is not installed")
        return
    result = subprocess.run([pwsh, "-NoProfile", "-NonInteractive", "-Command", PS_PARSE],
                            capture_output=True, text=True, env={**os.environ, "PS1_FILE": fp})
    if result.returncode != 0:
        err(frel, "syntax error: " + (result.stderr.strip().splitlines() or ["?"])[-1])


def main():
    skills_dir = os.path.join(ROOT, "skills")
    names = []
    for entry in sorted(os.listdir(skills_dir)):
        folder = os.path.join(skills_dir, entry)
        if os.path.isdir(folder):
            names.append(check_skill(folder))
    check_skill(os.path.join(ROOT, "template"), is_template=True)
    market = json.load(open(os.path.join(ROOT, "marketplace.json"), encoding="utf-8"))
    listed = [s.split("/")[-1] for p in market.get("plugins", []) for s in p.get("skills", [])]
    for name in names:
        if name and listed.count(name) != 1:
            err("marketplace.json", f"'{name}' listed {listed.count(name)} times (must be 1)")
    for name in set(listed) - set(names):
        err("marketplace.json", f"'{name}' has no skill folder")
    for e in errors:
        print(f"::error::{e}")
    print(f"{len(names)} skills checked, {len(errors)} error(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
