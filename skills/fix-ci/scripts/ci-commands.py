#!/usr/bin/env python3
"""List the commands and runtime versions a CI config runs, so they can be reproduced locally.

Supports GitHub Actions (.github/workflows/*.yml|yaml) and GitLab CI (.gitlab-ci.yml)
with a line-based parser (no PyYAML needed). Read-only.
"""
import argparse
import glob
import os
import re
import sys


def parse_args():
    p = argparse.ArgumentParser(
        description="Print CI jobs, run commands and runtime versions from CI config files."
    )
    p.add_argument("dir", nargs="?", default=".", help="repository root (default: .)")
    p.add_argument("--job", help="only show jobs whose name contains this text")
    return p.parse_args()


VERSION_KEYS = re.compile(
    r"^\s*-?\s*(node-version|node-version-file|python-version|php-version|go-version|"
    r"go-version-file|java-version|dotnet-version|ruby-version|toolchain|"
    r"working-directory)\s*:\s*(.+?)\s*$"
)


def github(path, job_filter):
    lines = open(path, encoding="utf-8", errors="replace").read().splitlines()
    print("== %s" % path)
    in_jobs = False
    job = None
    i = 0
    while i < len(lines):
        line = lines[i]
        if re.match(r"^jobs:\s*$", line):
            in_jobs = True
        elif in_jobs:
            m = re.match(r"^  ([A-Za-z0-9_-]+):\s*$", line)
            if m:
                job = m.group(1)
                if not job_filter or job_filter in job:
                    print("job: %s" % job)
        show = in_jobs and job and (not job_filter or job_filter in job)
        if show:
            n = re.match(r"^\s*-?\s*name:\s*(.+)$", line)
            if n:
                print("  step: %s" % n.group(1).strip())
            v = VERSION_KEYS.match(line)
            if v:
                print("  %s: %s" % (v.group(1), v.group(2)))
            u = re.match(r"^\s*-?\s*uses:\s*(.+)$", line)
            if u:
                print("  uses: %s" % u.group(1).strip())
            r = re.match(r"^(\s*)-?\s*run:\s*(.*)$", line)
            if r:
                rest = r.group(2).strip()
                if rest in ("|", ">", "|-", ">-", "|+"):
                    indent = len(r.group(1)) + 2
                    i += 1
                    while i < len(lines):
                        ln = lines[i]
                        if ln.strip() == "":
                            i += 1
                            continue
                        if len(ln) - len(ln.lstrip()) < indent:
                            i -= 1
                            break
                        print("  run: %s" % ln.strip())
                        i += 1
                else:
                    print("  run: %s" % rest)
            e = re.match(r"^\s*(NODE_ENV|CI|TZ|[A-Z_]+_VERSION)\s*:\s*(.+)$", line)
            if e:
                print("  env: %s=%s" % (e.group(1), e.group(2)))
        i += 1


def gitlab(path, job_filter):
    print("== %s" % path)
    job = None
    lines = open(path, encoding="utf-8", errors="replace").read().splitlines()
    for line in lines:
        m = re.match(r"^([A-Za-z0-9_.-]+):\s*$", line)
        if m:
            job = m.group(1)
            if not job_filter or job_filter in job:
                print("job: %s" % job)
        if job and (not job_filter or job_filter in job):
            im = re.match(r"^\s+image:\s*(.+)$", line)
            if im:
                print("  image: %s" % im.group(1).strip())
            c = re.match(r"^\s+-\s+(.+)$", line)
            if c:
                print("  cmd: %s" % c.group(1).strip())


def main():
    a = parse_args()
    root = a.dir
    found = False
    for path in sorted(glob.glob(os.path.join(root, ".github", "workflows", "*.y*ml"))):
        found = True
        github(path, a.job)
    gl = os.path.join(root, ".gitlab-ci.yml")
    if os.path.exists(gl):
        found = True
        gitlab(gl, a.job)
    for other in (".circleci/config.yml", "azure-pipelines.yml", "Jenkinsfile", "bitbucket-pipelines.yml"):
        if os.path.exists(os.path.join(root, other)):
            found = True
            print("== %s present (not parsed; read it directly)" % other)
    if not found:
        print("no CI config found under %s" % root)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
