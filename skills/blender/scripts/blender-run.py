#!/usr/bin/env python3
"""Run a Python script in a background Blender and report the result as JSON.

Exit codes: 0 done, 2 wrong usage, 3 Blender not installed, 4 input refused (missing file,
copy target exists), 5 the script or Blender failed, 6 timeout.
"""
import argparse
import glob
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile

SCRIPT_FAILED = 71  # what Blender is told to exit with when the script raises


def version_key(path):
    return [int(n) for n in re.findall(r"\d+", path)]


def works(command):
    try:
        return subprocess.run(command, capture_output=True, timeout=30).returncode == 0
    except (OSError, subprocess.TimeoutExpired):
        return False


def candidates(explicit):
    """Yield the commands that may start Blender, best first."""
    chosen = explicit or os.environ.get("BLENDER")
    if chosen:
        found = shutil.which(chosen)
        if found:
            yield [found]
        return
    found = shutil.which("blender")
    if found:
        yield [found]
    patterns = []
    if sys.platform == "darwin":
        for base in ("/Applications", os.path.expanduser("~/Applications")):
            patterns.append(os.path.join(base, "Blender*.app/Contents/MacOS/Blender"))
    elif os.name == "nt":
        for var in ("ProgramFiles", "ProgramW6432"):
            base = os.environ.get(var)
            if base:
                patterns.append(os.path.join(base, "Blender Foundation", "Blender*", "blender.exe"))
    else:
        patterns.append("/snap/bin/blender")
    for pattern in patterns:
        for match in sorted(glob.glob(pattern), key=version_key, reverse=True):
            yield [match]
    if shutil.which("flatpak") and works(["flatpak", "info", "org.blender.Blender"]):
        yield ["flatpak", "run", "org.blender.Blender"]


def find_blender(explicit):
    """Return (command, version) of the first Blender that starts, or (None, None).

    A launcher left behind by a removed installation is on PATH but cannot start.
    """
    for command in candidates(explicit):
        version = blender_version(command)
        if version:
            return command, version
    return None, None


def blender_version(command):
    try:
        out = subprocess.run(command + ["--version"], capture_output=True, text=True,
                             errors="replace", timeout=60).stdout
    except (OSError, subprocess.TimeoutExpired):
        return None
    match = re.search(r"^Blender (\d+\.\d+(?:\.\d+)?)", out, re.M)
    return match.group(1) if match else None


def snapshot(folders):
    seen = {}
    for folder in folders:
        for dirpath, _, names in os.walk(folder):
            for name in names:
                path = os.path.join(dirpath, name)
                try:
                    stat = os.stat(path)
                except OSError:
                    continue
                seen[path] = (stat.st_mtime_ns, stat.st_size)
    return seen


def run(command, timeout, log):
    """Return the exit code, or None after a timeout."""
    process = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT,
                               stdin=subprocess.DEVNULL, start_new_session=os.name != "nt")
    try:
        return process.wait(timeout=timeout)
    except (subprocess.TimeoutExpired, KeyboardInterrupt) as stop:
        if os.name == "nt":
            process.kill()
        else:
            os.killpg(process.pid, signal.SIGKILL)
        process.wait()
        if isinstance(stop, KeyboardInterrupt):
            raise
        return None


def finish(code, **result):
    print(json.dumps(result, indent=2, ensure_ascii=False))
    return code


def main():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="Arguments after -- go to the script. The script reports a file it made by "
               "printing a line 'WROTE <path>'.")
    parser.add_argument("script", nargs="?", help="Python file to run inside Blender")
    parser.add_argument("--blend", help=".blend file to open before the script runs")
    parser.add_argument("--copy-to", help="copy --blend to this new file and open the copy")
    parser.add_argument("--trust", action="store_true",
                        help="let scripts stored in the .blend run (default: blocked)")
    parser.add_argument("--factory-startup", action="store_true",
                        help="ignore the person's preferences, startup file and add-ons")
    parser.add_argument("--watch", action="append", default=[], metavar="DIR",
                        help="also report files made or changed under DIR (repeatable)")
    parser.add_argument("--timeout", type=int, default=600, help="seconds (default 600)")
    parser.add_argument("--tail", type=int, default=40, help="output lines kept (default 40)")
    parser.add_argument("--blender", help="Blender executable (or set BLENDER)")
    parser.add_argument("--find", action="store_true", help="only report which Blender is used")
    argv = sys.argv[1:]
    script_args = []
    if "--" in argv:
        cut = argv.index("--")
        argv, script_args = argv[:cut], argv[cut + 1:]
    args = parser.parse_args(argv)
    if not args.find and not args.script:
        parser.error("give a script, or --find")
    if args.copy_to and not args.blend:
        parser.error("--copy-to needs --blend")

    blender, version = find_blender(args.blender)
    if not blender:
        return finish(3, ok=False, error="Blender is not installed or was not found")
    if args.find:
        return finish(0, ok=True, blender=blender, version=version)

    for path in (args.script, args.blend):
        if path and not os.path.isfile(path):
            return finish(4, ok=False, error="no such file: " + path)
    blend = args.blend
    if args.copy_to:
        if os.path.exists(args.copy_to):
            return finish(4, ok=False, error="copy target already exists: " + args.copy_to)
        shutil.copy2(args.blend, args.copy_to)
        blend = args.copy_to

    command = blender + ["--background"]
    if args.factory_startup:
        command.append("--factory-startup")
    command.append("--enable-autoexec" if args.trust else "--disable-autoexec")
    if blend:
        command.append(os.path.abspath(blend))
    command += ["--python-exit-code", str(SCRIPT_FAILED),
                "--python", os.path.abspath(args.script)]
    if script_args:
        command += ["--"] + script_args

    before = snapshot(args.watch)
    with tempfile.TemporaryFile() as log:
        status = run(command, args.timeout, log)
        log.seek(0)
        lines = log.read().decode("utf-8", "replace").splitlines()

    written = [line[6:].strip() for line in lines if line.startswith("WROTE ")]
    written = [os.path.abspath(p) for p in written if os.path.exists(p)]
    after = snapshot(args.watch)
    written += [os.path.abspath(p) for p, state in after.items() if before.get(p) != state]
    result = {"ok": status == 0, "version": version, "exit": status,
              "files": sorted(set(written)), "tail": lines[-args.tail:] if args.tail > 0 else []}
    if blend:
        result["opened"] = os.path.abspath(blend)
    if status is None:
        result["error"] = "timeout after %d s; files may be incomplete" % args.timeout
        return finish(6, **result)
    if status != 0:
        result["error"] = "the script raised" if status == SCRIPT_FAILED else "Blender failed"
        return finish(5, **result)
    return finish(0, **result)


if __name__ == "__main__":
    sys.exit(main())
