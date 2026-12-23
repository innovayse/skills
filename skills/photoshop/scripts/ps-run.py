#!/usr/bin/env python3
"""Run a JSX script in Adobe Photoshop on macOS or Windows and print one JSON answer."""
import argparse
import glob
import json
import os
import subprocess
import sys
import tempfile

BUNDLE_ID = "com.adobe.Photoshop"
HELPERS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "helpers.jsx")
EXIT_OK, EXIT_FAILED, EXIT_USAGE, EXIT_NOT_INSTALLED = 0, 1, 2, 3
EXIT_REFUSED, EXIT_SCRIPT, EXIT_TIMEOUT, EXIT_UNSUPPORTED = 4, 5, 6, 7

APPLESCRIPT = """on run argv
  set jsxFile to (POSIX file (item 1 of argv)) as alias
  with timeout of ((item 2 of argv) as integer) seconds
    tell application id "com.adobe.Photoshop" to do javascript jsxFile
  end timeout
end run
"""

POWERSHELL = """$ErrorActionPreference = 'Stop'
try { $app = New-Object -ComObject Photoshop.Application } catch { [Console]::Error.WriteLine("NOCOM " + $_); exit 3 }
[void]$app.DoJavaScriptFile($env:PS_RUN_JSX)
"""

# The answer is written to a file by Photoshop, so that no console encoding can damage it.
WRAPPER = """var ARGS = %(args)s;
var __dialogs = app.displayDialogs;
var __ruler = app.preferences.rulerUnits;
var __type = app.preferences.typeUnits;
var __answer;
try {
    app.displayDialogs = DialogModes.NO;
    app.preferences.rulerUnits = Units.PIXELS;
    app.preferences.typeUnits = TypeUnits.PIXELS;
    var __value = $.evalFile(new File(%(job)s));
    __answer = {ok: true, result: __value === undefined ? null : __value, error: null, line: null};
} catch (e) {
    __answer = {ok: false, result: null, error: String(e.message || e), line: e.line || null};
} finally {
    app.preferences.typeUnits = __type;
    app.preferences.rulerUnits = __ruler;
    app.displayDialogs = __dialogs;
}
var __out = new File(%(out)s);
__out.encoding = "UTF8";
__out.open("w");
__out.write(toJSON(__answer));
__out.close();
"""


def answer(code, ok=False, result=None, error=None, line=None):
    print(json.dumps({"ok": ok, "result": result, "error": error, "line": line}, ensure_ascii=False))
    return code


def installed():
    """Return where Photoshop was found, or None."""
    if sys.platform == "win32":
        import winreg
        try:
            winreg.CloseKey(winreg.OpenKey(winreg.HKEY_CLASSES_ROOT, "Photoshop.Application"))
            return "HKEY_CLASSES_ROOT\\Photoshop.Application"
        except OSError:
            return None
    try:
        found = subprocess.run(["mdfind", "kMDItemCFBundleIdentifier == '%s'" % BUNDLE_ID],
                               capture_output=True, text=True, timeout=20).stdout.split("\n")
    except (OSError, subprocess.TimeoutExpired):
        found = []
    found += glob.glob("/Applications/Adobe Photoshop*/Adobe Photoshop*.app")
    found += glob.glob("/Applications/Adobe Photoshop*.app")
    for path in found:
        name = os.path.basename(path)
        if path and "Elements" not in name and "Lightroom" not in name and os.path.isdir(path):
            return path
    return None


def write_jsx(path, text):
    # The byte order mark makes Photoshop read Armenian, Russian and other text as UTF-8.
    with open(path, "w", encoding="utf-8-sig", newline="\n") as handle:
        handle.write(text)


def run(job_source, args, timeout):
    with tempfile.TemporaryDirectory(prefix="ps-run-") as folder:
        folder = os.path.realpath(folder)
        job, wrapper, out = (os.path.join(folder, n) for n in ("job.jsx", "run.jsx", "answer.json"))
        with open(HELPERS, encoding="utf-8-sig") as handle:
            helpers = handle.read()
        write_jsx(job, job_source)
        write_jsx(wrapper, helpers + "\n" + WRAPPER % {
            "args": json.dumps(args), "job": json.dumps(job), "out": json.dumps(out)})
        if sys.platform == "win32":
            command = ["powershell", "-NoProfile", "-NonInteractive", "-Command", POWERSHELL]
            stdin, env = None, dict(os.environ, PS_RUN_JSX=wrapper)
        else:
            command = ["osascript", "-", wrapper, str(timeout)]
            stdin, env = APPLESCRIPT, None
        try:
            done = subprocess.run(command, input=stdin, env=env, capture_output=True, text=True,
                                  errors="replace", timeout=timeout + 10)
        except subprocess.TimeoutExpired:
            return answer(EXIT_TIMEOUT, error="no answer in %d s: Photoshop is busy, starting or shows a window; "
                          "the script may still finish, so look before running it again" % timeout)
        if os.path.isfile(out):
            with open(out, encoding="utf-8-sig") as handle:
                data = json.load(handle)
            return answer(EXIT_OK if data["ok"] else EXIT_SCRIPT, **data)
        message = done.stderr.strip() or "Photoshop returned no answer"
        if "-1743" in message:
            return answer(EXIT_REFUSED, error="macOS refused Automation (-1743): the person allows it in "
                          "System Settings > Privacy & Security > Automation")
        if "-1712" in message:
            return answer(EXIT_TIMEOUT, error="Photoshop did not answer in time (-1712); look before retrying")
        if "NOCOM" in message:
            return answer(EXIT_NOT_INSTALLED, error="Photoshop cannot be started over COM: " + message)
        return answer(EXIT_SCRIPT if done.returncode else EXIT_FAILED, error=message)


def main():
    parser = argparse.ArgumentParser(
        description=__doc__,
        epilog="The script sees the helpers of assets/helpers.jsx and ARGS; its last expression is the result. "
               "Exit: 0 ok, 1 failed, 2 usage, 3 Photoshop not installed, 4 permission refused, "
               "5 script error, 6 timeout, 7 system without Photoshop.")
    parser.add_argument("script", nargs="?", help="the .jsx file to run")
    parser.add_argument("--arg", action="append", default=[], metavar="NAME=VALUE",
                        help="text the script reads as ARGS.NAME; repeat for more")
    parser.add_argument("--timeout", type=int, default=120, help="seconds to wait (default 120)")
    parser.add_argument("--check", action="store_true", help="only say whether Photoshop is installed")
    options = parser.parse_args()
    if not options.check and not options.script:
        parser.error("give a .jsx file or --check")
    if options.timeout < 1:
        parser.error("--timeout must be positive")
    bad = [a for a in options.arg if "=" not in a]
    if bad:
        parser.error("--arg needs NAME=VALUE: " + bad[0])
    if sys.platform not in ("darwin", "win32"):
        return answer(EXIT_UNSUPPORTED, error="Photoshop runs only on macOS and Windows")
    where = installed()
    if not where:
        return answer(EXIT_NOT_INSTALLED, error="Photoshop is not installed on this computer")
    if options.check:
        return answer(EXIT_OK, ok=True, result=where)
    try:
        with open(options.script, encoding="utf-8-sig") as handle:
            source = handle.read()
        return run(source, dict(a.split("=", 1) for a in options.arg), options.timeout)
    except (OSError, ValueError) as problem:
        return answer(EXIT_FAILED, error=str(problem))


if __name__ == "__main__":
    sys.exit(main())
