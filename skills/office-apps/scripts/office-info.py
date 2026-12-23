#!/usr/bin/env python3
"""List office programs on this computer and their open documents, as JSON.

Usage: office-info.py [-h]

Read-only. It starts no office program: documents are asked for only from programs
that are already running. On macOS the system may ask once whether this editor may
control a running program (Automation).

Fields per program: name, installed, running, documents (null = unknown, see note),
and per document: name, path (null = never saved), unsaved (null = unknown).
"""
import argparse
import base64
import csv
import io
import json
import os
import platform
import shutil
import subprocess

TIMEOUT = 30
# name: (mac app name, collection, windows ProgID, windows process)
PROGRAMS = {
    "Word": ("Microsoft Word", "documents", "Word.Application", "winword.exe"),
    "Excel": ("Microsoft Excel", "workbooks", "Excel.Application", "excel.exe"),
    "PowerPoint": ("Microsoft PowerPoint", "presentations", "PowerPoint.Application", "powerpnt.exe"),
    "Pages": ("Pages", "documents", None, None),
    "Numbers": ("Numbers", "documents", None, None),
    "Keynote": ("Keynote", "documents", None, None),
    "LibreOffice": ("LibreOffice", None, None, "soffice.bin"),
}
UNO_NOTE = "open documents of LibreOffice cannot be listed from outside"

JXA = """
function run(argv) {
  var app = Application(argv[0]), kind = argv[1];
  if (!app.running()) return "null";
  function get(f) { try { var v = f(); return v === undefined ? null : v; } catch (e) { return null; } }
  var docs = app[kind](), out = [];
  for (var i = 0; i < docs.length; i++) {
    var d = docs[i], path = null, unsaved = null;
    if (argv[2] === "iwork") {
      var file = get(function () { return d.file(); });
      path = file === null ? null : String(file);
      unsaved = get(function () { return d.modified(); });
    } else {
      // Word on the Mac gives an HFS path as fullName; it has a POSIX one too.
      var full = get(function () { return d.posixFullName(); }) || get(function () { return d.fullName(); });
      path = full && /[\\/:]/.test(full) ? full : null;
      var saved = get(function () { return d.saved(); });
      unsaved = saved === null ? null : !saved;
    }
    out.push({name: get(function () { return d.name(); }), path: path, unsaved: unsaved});
  }
  return JSON.stringify(out);
}
"""

POWERSHELL = r"""
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$app = [Runtime.InteropServices.Marshal]::GetActiveObject('__PROGID__')
$list = @()
foreach ($d in $app.__KIND__) {
  $path = $null
  if ($d.Path) { $path = $d.FullName }
  $list += @{ name = $d.Name; path = $path; unsaved = -not [bool]$d.Saved }
}
ConvertTo-Json -Compress -InputObject @($list)
"""


def run(cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8",
                              errors="replace", timeout=TIMEOUT)
    except (OSError, subprocess.TimeoutExpired) as e:
        return subprocess.CompletedProcess(cmd, 1, "", str(e))


def parse(result):
    """Return (documents, note)."""
    if result.returncode == 0:
        try:
            return json.loads(result.stdout.strip() or "null"), None
        except ValueError:
            return None, "unreadable answer from the program"
    lines = result.stderr.strip().splitlines()
    return None, lines[-1][:300] if lines else "the program did not answer"


def entry(name, installed, running, documents=None, note=None):
    item = {"name": name, "installed": installed, "running": running,
            "documents": documents if running else []}
    if note:
        item["note"] = note
    return item


def mac():
    ps = run(["ps", "-axo", "comm="])
    commands = ps.stdout.splitlines()
    folders = ["/Applications", os.path.expanduser("~/Applications")]
    for name, (app, kind, _, _) in PROGRAMS.items():
        binary = "soffice" if name == "LibreOffice" else app
        tail = f"/{app}.app/Contents/MacOS/{binary}"
        bundle = next((c[:c.index("/Contents/MacOS/")] for c in commands if c.endswith(tail)), None)
        installed = bool(bundle) or any(os.path.isdir(os.path.join(f, app + ".app")) for f in folders)
        documents = note = None
        if bundle and kind:
            style = "iwork" if name in ("Pages", "Numbers", "Keynote") else "office"
            documents, note = parse(run(["osascript", "-l", "JavaScript", "-e", JXA, bundle, kind, style]))
        elif bundle:
            note = UNO_NOTE
        yield entry(name, installed, bool(bundle), documents, note)


def windows():
    import winreg

    def registered(progid):
        try:
            winreg.CloseKey(winreg.OpenKey(winreg.HKEY_CLASSES_ROOT, progid + "\\CLSID"))
            return True
        except OSError:
            return False

    tasks = run(["tasklist", "/fo", "csv", "/nh"])
    processes = {row[0].lower() for row in csv.reader(io.StringIO(tasks.stdout)) if row}
    for name, (_, kind, progid, process) in PROGRAMS.items():
        if name in ("Pages", "Numbers", "Keynote"):
            continue
        running = process in processes
        documents = note = None
        if progid:
            installed = registered(progid)
            if running:
                script = POWERSHELL.replace("__PROGID__", progid).replace("__KIND__", kind.capitalize())
                encoded = base64.b64encode(script.encode("utf-16-le")).decode("ascii")
                documents, note = parse(run(["powershell.exe", "-NoProfile", "-NonInteractive",
                                             "-EncodedCommand", encoded]))
        else:
            roots = [os.environ.get(v) for v in ("ProgramFiles", "ProgramFiles(x86)")]
            installed = any(r and os.path.isfile(os.path.join(r, "LibreOffice", "program", "soffice.exe"))
                            for r in roots)
            note = UNO_NOTE if running else None
        yield entry(name, installed or running, running, documents, note)


def linux():
    running = False
    for pid in os.listdir("/proc") if os.path.isdir("/proc") else []:
        if pid.isdigit():
            try:
                with open(f"/proc/{pid}/comm", encoding="utf-8", errors="replace") as f:
                    running = running or f.read().strip() == "soffice.bin"
            except OSError:
                pass
    installed = bool(shutil.which("soffice") or shutil.which("libreoffice")) or any(
        os.path.exists(p) for p in ("/var/lib/flatpak/app/org.libreoffice.LibreOffice",
                                    os.path.expanduser("~/.local/share/flatpak/app/org.libreoffice.LibreOffice"),
                                    "/snap/bin/libreoffice"))
    yield entry("LibreOffice", installed or running, running, None, UNO_NOTE if running else None)


def main():
    argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter).parse_args()
    system = platform.system()
    collect = {"Darwin": mac, "Windows": windows}.get(system, linux)
    print(json.dumps({"system": system, "programs": list(collect())}, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
