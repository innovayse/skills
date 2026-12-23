#!/usr/bin/env python3
"""Finds the code editors of this computer, opens files and folders in them, and hands a task to Sonik Code.

  editors.py list                                     editors, their command, and whether Sonik Code is in them
  editors.py open --editor ID PATH[:LINE[:COLUMN]]... opens a folder or files
  editors.py task --editor ID --folder DIR --file F   puts the text of F in Sonik Code's message field, unsent

ID is the "id" that list prints (code, cursor, codium, ...). Output is JSON.
Exit codes: 0 done, 2 wrong use, 3 no such editor, 4 Sonik Code is not in it, 5 the editor refused, 6 the task was not taken.
"""
import argparse
import glob
import json
import os
import platform
import re
import subprocess
import sys
import tempfile
import time
import uuid

SONIK = "innovayse.sonik"
MAX_TASK_BYTES = 64 * 1024
HOME = os.path.expanduser("~")
SYSTEM = platform.system()

# Editors that are not built on VS Code: id, name, command, places of the command.
OTHERS = [
    ("zed", "Zed", ["/Applications/Zed.app/Contents/MacOS/cli", "/usr/local/bin/zed", "zed", "zeditor"]),
    ("subl", "Sublime Text", ["/Applications/Sublime Text.app/Contents/SharedSupport/bin/subl",
                              r"C:\Program Files\Sublime Text\subl.exe", "subl"]),
    ("xed", "Xcode", ["/usr/bin/xed"]),
]
JETBRAINS = ["idea", "webstorm", "pycharm", "phpstorm", "rider", "goland", "clion", "rubymine", "studio"]


def out(data, code=0):
    print(json.dumps(data, ensure_ascii=False, indent=1))
    sys.exit(code)


def which(name):
    for folder in os.environ.get("PATH", "").split(os.pathsep):
        for ending in ([".cmd", ".exe", ".bat"] if SYSTEM == "Windows" else [""]):
            path = os.path.join(folder, name + ending)
            if folder and os.path.isfile(path) and os.access(path, os.X_OK):
                return path
    return None


def product_files():
    """product.json of every editor built on VS Code: it names the command, the link scheme and the data folder."""
    if SYSTEM == "Darwin":
        roots = ["/Applications/*.app", "/Applications/*/*.app", HOME + "/Applications/*.app"]
        return [f for r in roots for f in glob.glob(r + "/Contents/Resources/app/product.json")]
    if SYSTEM == "Windows":
        bases = [os.path.join(os.environ.get("LOCALAPPDATA", ""), "Programs"), os.environ.get("ProgramFiles", "")]
        return [f for b in bases if b for d in ("*", r"*\*")
                for f in glob.glob(os.path.join(b, d, "resources", "app", "product.json"))]
    roots = ["/usr/share/*", "/opt/*", "/usr/lib/*", "/snap/*/current/usr/share/*", HOME + "/.local/share/*",
             "/var/lib/flatpak/app/*/current/active/files/*"]
    return [f for r in roots for f in glob.glob(r + "/resources/app/product.json")]


def vscode_family():
    found = {}
    for file in product_files():
        try:
            with open(file, encoding="utf-8") as handle:
                product = json.load(handle)
        except (OSError, ValueError):
            continue
        command = product.get("applicationName")
        if not command or not product.get("urlProtocol") or command in found:
            continue
        app = os.path.dirname(file)
        # Newer Windows builds keep the app in a folder named after the version, with bin beside that folder.
        ups = {"Darwin": ["bin"], "Windows": ["../../bin", "../../../bin", "bin"]}.get(SYSTEM, ["../../bin", "bin"])
        ending = ".cmd" if SYSTEM == "Windows" else ""
        tries = [os.path.normpath(os.path.join(app, up, command + ending)) for up in ups]
        path = next((p for p in tries if os.path.isfile(p)), None) or which(command)
        found[command] = {
            "id": command, "name": product.get("nameLong") or product.get("nameShort") or command, "kind": "vscode",
            "command": path, "scheme": product["urlProtocol"], "extensions": True,
            "sonik": sonik_version(product.get("dataFolderName", "")),
        }
    return list(found.values())


def sonik_version(data_folder):
    """The Sonik Code version an editor has, read from its extension list; None when it has none."""
    if not data_folder:
        return None
    file = os.path.join(HOME, data_folder, "extensions", "extensions.json")
    try:
        with open(file, encoding="utf-8") as handle:
            versions = [e.get("version", "") for e in json.load(handle)
                        if e.get("identifier", {}).get("id", "").lower() == SONIK]
    except (OSError, ValueError, AttributeError):
        return None
    return max(versions, key=lambda v: [int(n) for n in re.findall(r"\d+", v)]) if versions else None


def others():
    found = []
    for name, title, places in OTHERS:
        path = next((p if os.path.isabs(p) and os.path.isfile(p) else which(p) if not os.path.isabs(p) else None
                     for p in places if (os.path.isfile(p) if os.path.isabs(p) else which(p))), None)
        if path and (name != "xed" or glob.glob("/Applications/Xcode*.app")):
            found.append({"id": name, "name": title, "kind": name, "command": path, "extensions": False, "sonik": None})
    toolbox = {"Darwin": HOME + "/Library/Application Support/JetBrains/Toolbox/scripts",
               "Windows": os.path.join(os.environ.get("LOCALAPPDATA", ""), "JetBrains", "Toolbox", "scripts"),
               "Linux": HOME + "/.local/share/JetBrains/Toolbox/scripts"}.get(SYSTEM, "")
    for name in JETBRAINS:
        inside = os.path.join(toolbox, name + (".cmd" if SYSTEM == "Windows" else ""))
        app = [p for p in glob.glob("/Applications/*.app/Contents/MacOS/" + name)]
        path = inside if os.path.isfile(inside) else which(name) or (app[0] if app else None)
        if path:
            found.append({"id": name, "name": "JetBrains " + name if name != "studio" else "Android Studio",
                          "kind": "jetbrains", "command": path, "extensions": False, "sonik": None})
    return found


def editors():
    return vscode_family() + others()


def pick(wanted):
    known = editors()
    for editor in known:
        if editor["id"] == wanted and editor["command"]:
            return editor
    out({"ok": False, "error": "No such editor, or it has no command.", "editors": [e["id"] for e in known]}, 3)


def call(command, wait=30):
    # A .cmd file runs through the shell on Windows, where a % or & in a path or a link would be read by it.
    if SYSTEM == "Windows" and command[0].lower().endswith((".cmd", ".bat")) and any(re.search(r'[%&|<>^"]', a) for a in command[1:]):
        out({"ok": False, "error": "A path has a character that the Windows shell would read (% & | < > ^ \")."}, 2)
    try:
        with tempfile.TemporaryFile() as log:
            process = subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=log, stderr=log)
            try:
                code = process.wait(wait)
            except subprocess.TimeoutExpired:
                return  # Some editors stay in the terminal while their window is open; it must not be closed.
            log.seek(0)
            said = log.read().decode("utf-8", "replace").strip()[-500:]
    except OSError as error:
        out({"ok": False, "error": str(error)}, 5)
    if code != 0:
        out({"ok": False, "error": said}, 5)


def split_place(text):
    """A path with an optional line and column; a drive letter is no line."""
    match = re.match(r"^(.*?)(?::(\d+))?(?::(\d+))?$", text)
    path = match.group(1)
    return os.path.abspath(os.path.expanduser(path)), match.group(2), match.group(3)


def open_places(editor, places, new_window):
    for text in places:
        path, line, column = split_place(text)
        if not os.path.exists(path):
            out({"ok": False, "error": "Does not exist: " + path}, 2)
        spot = path + (":" + line if line else "") + (":" + column if column else "")
        kind = editor["kind"]
        if kind == "vscode":
            flags = ["--new-window"] if new_window else []
            command = flags + (["--goto", spot] if line else [path])
        elif kind == "jetbrains":
            command = (["--line", line] if line else []) + (["--column", column] if column else []) + [path]
        elif kind == "xed":
            command = (["-l", line] if line else []) + [path]
        else:
            command = [spot]
        call([editor["command"]] + command)


def hand_over(editor, folder, text_file, wait):
    if not editor.get("scheme"):
        out({"ok": False, "error": "This editor cannot hold Sonik Code."}, 4)
    if not editor["sonik"]:
        out({"ok": False, "error": "Sonik Code is not in this editor.",
             "install": [editor["command"], "--install-extension", SONIK]}, 4)
    with open(text_file, encoding="utf-8-sig") as handle:
        text = handle.read().strip()
    if not text or len(text.encode("utf-8")) > MAX_TASK_BYTES:
        out({"ok": False, "error": "The task is empty or larger than 64 KB."}, 2)
    if folder:
        open_places(editor, [folder], False)
        time.sleep(4)  # The link goes to the window that was in front last, so the folder's window has to be there.
    task = str(uuid.uuid4())
    tasks = os.path.join(HOME, ".sonik", "tasks")
    os.makedirs(tasks, mode=0o700, exist_ok=True)
    file = os.path.join(tasks, task + ".md")
    with os.fdopen(os.open(file, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "w", encoding="utf-8") as handle:
        handle.write(text)
    try:
        call([editor["command"], "--open-url", f"{editor['scheme']}://{SONIK}/task?id={task}"])
        end = time.time() + wait
        while time.time() < end:
            if not os.path.exists(file):  # Sonik Code deletes the file when it takes the task.
                out({"ok": True, "taken": True, "sent": False, "editor": editor["id"]})
            time.sleep(0.5)
    finally:
        if os.path.exists(file):
            os.remove(file)
    out({"ok": False, "taken": False, "error": "Sonik Code did not take the task: the editor may be asking the person to "
         "allow the link, or this version of Sonik Code cannot take tasks yet."}, 6)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("list", help="the editors of this computer")
    opening = commands.add_parser("open", help="open a folder or files")
    opening.add_argument("--editor", required=True)
    opening.add_argument("--new-window", action="store_true", help="editors built on VS Code only")
    opening.add_argument("places", nargs="+", metavar="PATH[:LINE[:COLUMN]]")
    task = commands.add_parser("task", help="hand a task to Sonik Code, unsent")
    task.add_argument("--editor", required=True)
    task.add_argument("--folder", help="the project to open first")
    task.add_argument("--file", required=True, help="a UTF-8 text file with the task")
    task.add_argument("--wait", type=int, default=45, help="seconds to wait for Sonik Code (default 45)")
    args = parser.parse_args()
    if args.command == "list":
        out({"ok": True, "editors": editors()})
    editor = pick(args.editor)
    if args.command == "open":
        open_places(editor, args.places, args.new_window)
        out({"ok": True, "opened": args.places, "editor": editor["id"]})
    hand_over(editor, args.folder, args.file, args.wait)


if __name__ == "__main__":
    main()
