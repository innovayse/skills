#!/usr/bin/env python3
"""Read and operate Linux desktop programs through AT-SPI, in the background.

Never moves the pointer, never sends keys, never raises a window.
Output: JSON on stdout, "ok" true or false.
Exit codes: 0 done, 1 failed, 2 wrong usage, 3 AT-SPI not available, 4 not found, stale or
ambiguous, 5 refused or no usable action (tell the person what to press), 6 wait timed out.
"""
import argparse
import hashlib
import json
import os
import re
import sys
import time

INSTALL = ("Debian/Ubuntu: sudo apt install python3-gi gir1.2-atspi-2.0 at-spi2-core; "
           "Fedora: sudo dnf install python3-gobject at-spi2-core; "
           "Arch: sudo pacman -S python-gobject at-spi2-core. "
           "The packages belong to the system Python: run this script with /usr/bin/python3.")
# Action names of the toolkits that do what a click on the element does, best first.
ACTIONS = ("click", "clicked", "press", "activate", "toggle", "dodefault", "jump",
           "expand or collapse", "expand or contract")
# Pressing these opens a menu on the person's screen and takes the keyboard.
OPENS_MENU = ("menu", "combo box")
TEXT_ROLES = ("text", "entry", "password text", "paragraph", "terminal", "document text",
              "document frame", "document web", "combo box", "spin button", "autocomplete", "editbar")
SECRET = re.compile(r"pass(word|code|phrase|wort)|contrase|mot de passe|\bpin\b|\bcv[vc]\b|one-time"
                    r"|\u043f\u0430\u0440\u043e\u043b|\u0563\u0561\u0572\u057f\u0576\u0561\u0562\u0561\u057c", re.I)
# Permission dialogs, sign-in panels and password stores belong to the person alone.
BLOCKED = re.compile(r"polkit|gcr-prompter|pinentry|seahorse|keepass|kwallet|ksshaskpass|ssh-askpass"
                     r"|gnome-shell|xdg-desktop-portal|bitwarden|1password", re.I)
REF = re.compile(r"^(\d+)/([0-9a-f]{8})/(\d+(?:\.\d+)*)/([0-9a-f]{8})$")
AGAIN = "run tree again and use the new ref"
Atspi = None
GLibError = Exception


class Fail(Exception):
    def __init__(self, code, message, missing=False, **extra):
        super().__init__(message)
        self.code, self.missing, self.extra = code, missing, extra


def load():
    """Load AT-SPI only when a command needs it, so that -h works everywhere."""
    global Atspi, GLibError
    if not sys.platform.startswith("linux"):
        raise Fail(3, "linux-ui.py works on Linux only")
    try:
        import gi
        gi.require_version("Atspi", "2.0")
        from gi.repository import Atspi as atspi, GLib
    except (ImportError, ValueError) as e:
        raise Fail(3, f"AT-SPI for Python is not installed: {e}", install=INSTALL)
    bus = f"/run/user/{os.getuid()}/bus"
    if not os.environ.get("DBUS_SESSION_BUS_ADDRESS"):
        if not os.path.exists(bus):
            raise Fail(3, "no desktop session for this user: run it inside the person's session, not as root or over SSH")
        os.environ["DBUS_SESSION_BUS_ADDRESS"] = f"unix:path={bus}"
    Atspi, GLibError = atspi, GLib.Error
    Atspi.init()
    Atspi.set_timeout(3000, 5000)


def safe(call, default=None):
    """A program may close or hang while it is read: a missing answer is not an error."""
    try:
        value = call()
    except (GLibError, AttributeError, TypeError):
        return default
    return default if value is None else value


def digest(text):
    return hashlib.sha256(text.encode("utf-8", "replace")).hexdigest()[:8]


def clip(value):
    return value[:200] + "\u2026" if isinstance(value, str) and len(value) > 200 else value


def has(hay, needle):
    return needle.lower() in hay.lower()


def role_of(node):
    return safe(node.get_role_name, "")


def children(node):
    """(index, child) pairs; holes keep their index so that paths stay right."""
    for i in range(min(safe(node.get_child_count, 0), 5000)):
        child = safe(lambda: node.get_child_at_index(i))
        if child is not None:
            yield i, child


def state(node, name):
    states = safe(node.get_state_set)
    return bool(states is not None and states.contains(getattr(Atspi.StateType, name)))


def label_of(node):
    for rel in safe(node.get_relation_set, []):
        if safe(rel.get_relation_type) == Atspi.RelationType.LABELLED_BY:
            target = safe(lambda: rel.get_target(0))
            if target is not None:
                return safe(target.get_name, "").strip()
    return ""


def is_text(node, role):
    return role in TEXT_ROLES or state(node, "EDITABLE")


def is_secret(node, role):
    if role == "password text":
        return True
    if not is_text(node, role):
        return False
    attrs = safe(node.get_attributes, {})
    words = [safe(node.get_name, ""), safe(node.get_description, ""), label_of(node)]
    words += [str(attrs.get(k, "")) for k in ("placeholder-text", "placeholder", "id", "text-input-type")]
    return bool(SECRET.search(" ".join(words)))


def row_text(node, depth, found):
    """A row or cell often has no name: its first texts tell it from its neighbours."""
    if depth > 4:
        return found
    for i, child in children(node):
        if len(found) >= 3 or i >= 12:
            break
        role = role_of(child)
        name = safe(child.get_name, "").strip()
        if name and role in ("label", "static", "text", "table cell", "link") and not is_secret(child, role):
            found.append(name[:80])
        else:
            row_text(child, depth + 1, found)
    return found


def describe(node, parent_chain):
    role = role_of(node)
    name = safe(node.get_name, "").strip() or label_of(node)
    if not name and role in ("table row", "table cell", "list item", "tree item"):
        name = " | ".join(row_text(node, 0, []))
    return {"node": node, "role": role, "name": name, "chain": f"{parent_chain}>{role}|{name}"}


def value_of(node, role):
    """The caller has made sure that the element is not a password field."""
    if role not in ("spin button", "slider", "progress bar", "scroll bar", "level bar"):
        text = safe(node.get_text_iface)
        if text is not None:
            size = safe(lambda: Atspi.Text.get_character_count(text), 0)
            return safe(lambda: Atspi.Text.get_text(text, 0, size), "") if size > 0 else ""
    number = safe(node.get_value_iface)
    return safe(lambda: Atspi.Value.get_current_value(number)) if number is not None else None


def actions_of(node):
    """(index, name) of the actions that are safe to run in the background, best first."""
    iface = safe(node.get_action_iface)
    if iface is None:
        return []
    found = []
    for i in range(safe(lambda: Atspi.Action.get_n_actions(iface), 0)):
        name = safe(lambda: Atspi.Action.get_action_name(iface, i), "")
        if name.lower() in ACTIONS:
            found.append((i, name))
    return sorted(found, key=lambda a: ACTIONS.index(a[1].lower()))


def programs():
    out = []
    for _, node in children(Atspi.get_desktop(0)):
        out.append({"node": node, "name": safe(node.get_name, ""), "pid": safe(node.get_process_id, 0),
                    "toolkit": safe(node.get_toolkit_name, "")})
    return out


def executable(pid):
    try:
        return os.path.basename(os.readlink(f"/proc/{pid}/exe"))
    except OSError:
        return ""


def blocked(app):
    return bool(BLOCKED.search(app["name"]) or BLOCKED.search(executable(app["pid"])))


def find_app(want):
    everything = programs()
    hits = [a for a in everything if str(a["pid"]) == want or a["name"].lower() == want.lower()]
    if not hits:
        raise Fail(4, f"no accessible program is called {want}; see apps and check", missing=True)
    if len(hits) > 1:
        full = [a for a in hits if safe(a["node"].get_child_count, 0) > 0]
        if len(full) != 1:
            raise Fail(4, "several programs match; use the pid", pids=[a["pid"] for a in hits])
        hits = full
    if blocked(hits[0]):
        raise Fail(5, f"{hits[0]['name']} shows permission, sign-in or password windows. "
                      "The person answers these, not Sonik.")
    return hits[0]


def windows_of(app):
    out = []
    for _, node in children(app["node"]):
        role, title = role_of(node), safe(node.get_name, "").strip()
        out.append({"node": node, "role": role, "title": title, "hash": digest(f"{role}|{title}")})
    return out


def pick_window(app, want):
    everything = windows_of(app)
    if not everything:
        raise Fail(4, f"{app['name']} publishes no window", missing=True)
    titles = [w["title"] for w in everything]
    if want:
        hits = [w for w in everything if w["title"] == want] or [w for w in everything if has(w["title"], want)]
        if not hits:
            raise Fail(4, f"no window title contains {want}", missing=True, windows=titles)
        if len(hits) > 1:
            raise Fail(4, "several windows match; give more of the title", windows=titles)
        win = hits[0]
    else:
        win = next((w for w in everything if state(w["node"], "ACTIVE")), None) \
            or next((w for w in everything if state(w["node"], "SHOWING")), everything[0])
    win["twin"] = sum(w["hash"] == win["hash"] for w in everything) > 1
    return win


def walk(app, win, role=None, name=None, depth=20, limit=200, full=False, seconds=25.0):
    out, seen, truncated = [], 0, False
    end = time.monotonic() + seconds
    stack = [(c, str(i), 1, "") for i, c in children(win["node"])][::-1]
    while stack:
        if len(out) >= limit or seen >= 6000 or time.monotonic() > end:
            truncated = True
            break
        node, path, level, parent = stack.pop()
        seen += 1
        d = describe(node, parent)
        secret = is_secret(node, d["role"])
        value = None if secret else value_of(node, d["role"])
        acts = [] if d["role"] in OPENS_MENU else [a for _, a in actions_of(node)]
        if role or name:
            wanted = (not role or d["role"] == role) and (not name or has(d["name"], name))
        else:
            wanted = full or d["name"] or acts or value not in (None, "") or secret
        if wanted:
            item = {"ref": None if win["twin"] else f"{app['pid']}/{win['hash']}/{path}/{digest(d['chain'])}",
                    "depth": level, "role": d["role"], "name": clip(d["name"]), "value": clip(value),
                    "enabled": state(node, "SENSITIVE") or state(node, "ENABLED"),
                    "showing": state(node, "SHOWING"), "actions": acts}
            if state(node, "CHECKED") or state(node, "PRESSED"):
                item["checked"] = True
            if state(node, "SELECTED"):
                item["selected"] = True
            if secret:
                item["secret"] = True
            out.append(item)
        kids = [(c, f"{path}.{i}", level + 1, d["chain"]) for i, c in children(node)]
        if kids and level >= depth:
            truncated = True
        else:
            stack.extend(kids[::-1])
    return out, truncated


def resolve(ref):
    m = REF.match(ref)
    if not m:
        raise Fail(2, "REF must be a ref printed by tree")
    app = find_app(m.group(1))
    wins = [w for w in windows_of(app) if w["hash"] == m.group(2)]
    if not wins:
        raise Fail(4, f"the window is closed or renamed; {AGAIN}")
    if len(wins) > 1:
        raise Fail(4, "two windows now have the same title, so the ref is ambiguous")
    node, d = wins[0]["node"], {"chain": ""}
    for i in m.group(3).split("."):
        parent, node = node, None
        if int(i) < safe(parent.get_child_count, 0):
            node = safe(lambda: parent.get_child_at_index(int(i)))
        if node is None:
            raise Fail(4, f"the element is gone; {AGAIN}")
        d = describe(node, d["chain"])
    if digest(d["chain"]) != m.group(4):
        raise Fail(4, f"another element is in this place now ({d['role']} \"{clip(d['name'])}\"); {AGAIN}")
    d["app"] = app["name"]
    d["label"] = clip(d["name"]) or d["role"]
    return d


def no_secret(d):
    if is_secret(d["node"], d["role"]):
        raise Fail(5, "this is a password field: Sonik neither reads nor fills it", tell="Ask the person to type it.")


def need_enabled(d):
    if not (state(d["node"], "SENSITIVE") or state(d["node"], "ENABLED")):
        raise Fail(5, "the element is disabled")


def cmd_check(_):
    res = {"session": os.environ.get("XDG_SESSION_TYPE", "unknown"), "apps": len(programs())}
    try:
        from gi.repository import Gio
        bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        props = Gio.DBusProxy.new_sync(bus, Gio.DBusProxyFlags.NONE, None, "org.a11y.Bus", "/org/a11y/bus",
                                       "org.a11y.Status", None)
        flag = props.get_cached_property("IsEnabled")
        res["enabled"] = flag.unpack() if flag is not None else None
    except (ImportError, GLibError) as e:
        raise Fail(3, f"the accessibility bus does not answer: {e}", install=INSTALL)
    if not res["enabled"]:
        res["tell"] = ("Some programs publish nothing until accessibility is on. With the person's agreement: "
                       "gsettings set org.gnome.desktop.interface toolkit-accessibility true, "
                       "then the person restarts the program.")
    return res


def cmd_apps(_):
    return {"apps": [{"name": a["name"], "pid": a["pid"], "toolkit": a["toolkit"],
                      "windows": safe(a["node"].get_child_count, 0)} for a in programs() if not blocked(a)]}


def cmd_windows(o):
    app = find_app(o.app)
    return {"app": app["name"], "pid": app["pid"],
            "windows": [{"title": w["title"], "role": w["role"], "active": state(w["node"], "ACTIVE"),
                         "showing": state(w["node"], "SHOWING")} for w in windows_of(app)]}


def cmd_tree(o):
    app = find_app(o.app)
    win = pick_window(app, o.window)
    elements, truncated = walk(app, win, o.role, o.name, o.depth, o.limit, o.full)
    res = {"app": app["name"], "pid": app["pid"], "window": win["title"], "truncated": truncated}
    if win["twin"]:
        res["note"] = "two windows have the same title, so there are no refs: ask the person to close or rename one"
    res["elements"] = elements
    return res


def cmd_get_value(o):
    d = resolve(o.ref)
    no_secret(d)
    return {"role": d["role"], "name": d["name"], "value": value_of(d["node"], d["role"])}


def cmd_press(o):
    d = resolve(o.ref)
    tell = f"Ask the person to press \"{d['label']}\" in {d['app']}."
    if d["role"] in OPENS_MENU:
        raise Fail(5, f"a {d['role']} would open a menu on the screen; press the item inside it when tree lists one", tell=tell)
    need_enabled(d)
    acts = [a for a in actions_of(d["node"]) if not o.action or a[1].lower() == o.action.lower()]
    if not acts:
        raise Fail(5, "the element offers no usable action", tell=tell)
    index, name = acts[0]
    try:
        done = Atspi.Action.do_action(d["node"].get_action_iface(), index)
    except GLibError as e:
        raise Fail(1, f"no clear answer ({e}). The action may have worked and opened a dialog: "
                      "look with tree before you repeat it.", uncertain=True)
    if not done:
        raise Fail(5, f"the program refused {name}", tell=tell)
    return {"action": name, "role": d["role"], "name": d["name"]}


def cmd_set_value(o):
    d = resolve(o.ref)
    no_secret(d)
    need_enabled(d)
    node = d["node"]
    tell = f"Ask the person to fill \"{d['label']}\" in {d['app']}."
    number = safe(node.get_value_iface)
    field = safe(node.get_editable_text_iface) if state(node, "EDITABLE") else None
    try:
        if number is not None:
            try:
                wanted = float(o.value)
            except ValueError:
                raise Fail(2, f"{d['role']} needs a number")
            low = safe(lambda: Atspi.Value.get_minimum_value(number))
            high = safe(lambda: Atspi.Value.get_maximum_value(number))
            if low is not None and high is not None and low < high and not low <= wanted <= high:
                raise Fail(2, f"the value must be {low} to {high}")
            done = Atspi.Value.set_current_value(number, wanted)
            now = safe(lambda: Atspi.Value.get_current_value(number))
            exact = now is not None and abs(now - wanted) < 1e-6
        elif field is not None:
            done = Atspi.EditableText.set_text_contents(field, o.value)
            now = value_of(node, d["role"])
            exact = now == o.value
        else:
            raise Fail(5, f"the {d['role']} cannot be edited through AT-SPI", tell=tell)
    except GLibError as e:
        raise Fail(1, f"no clear answer ({e}): read the value before you repeat it", uncertain=True)
    if not done:
        raise Fail(5, "the program refused the value", tell=tell)
    return {"role": d["role"], "name": d["name"], "value": clip(now), "exact": exact}


def cmd_wait(o):
    end = time.monotonic() + o.timeout
    while True:
        found, unsure, why = None, False, "no such element"
        try:
            app = find_app(o.app)
            win = pick_window(app, o.window)
            if not o.role and not o.name:
                found = {"window": win["title"]}
            else:
                hits, truncated = walk(app, win, o.role, o.name, 60, 1, seconds=max(0.5, end - time.monotonic()))
                found = hits[0] if hits else None
                unsure = not hits and truncated
        except Fail as e:
            if not e.missing:
                raise
            why = str(e)
        if o.gone and not found and not unsure:
            return {"gone": True, "reason": why}
        if found and not o.gone:
            return {"found": found}
        if time.monotonic() >= end:
            raise Fail(6, f"still {'there' if o.gone else 'not there'} after {o.timeout} s")
        time.sleep(0.5)


def between(low, high):
    def number(text):
        value = int(text)
        if not low <= value <= high:
            raise argparse.ArgumentTypeError(f"must be {low} to {high}")
        return value
    return number


def arguments():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="command", required=True, metavar="command")

    def add(name, func, text):
        s = sub.add_parser(name, help=text, description=text)
        s.set_defaults(func=func)
        return s

    def target(s, element=True):
        s.add_argument("--app", required=True, help="program name from apps, or pid")
        if element:
            s.add_argument("--window", help="text contained in the window title")
            s.add_argument("--role", help="exact role, e.g. 'push button'")
            s.add_argument("--name", help="text contained in the element's name")

    add("check", cmd_check, "is AT-SPI installed, switched on and answering")
    add("apps", cmd_apps, "programs that publish an accessibility tree")
    target(add("windows", cmd_windows, "windows of a program"), element=False)
    s = add("tree", cmd_tree, "elements of one window, with refs")
    target(s)
    s.add_argument("--depth", type=between(1, 60), default=20)
    s.add_argument("--limit", type=between(1, 2000), default=200)
    s.add_argument("--full", action="store_true", help="also list unnamed containers")
    add("get-value", cmd_get_value, "full value of one element").add_argument("ref", metavar="REF")
    s = add("press", cmd_press, "run the element's own click action")
    s.add_argument("ref", metavar="REF")
    s.add_argument("--action", help="one of the actions tree lists for the element")
    s = add("set-value", cmd_set_value, "replace the WHOLE value of a field, slider or spin button; "
                                        "put -- before a value that starts with a dash")
    s.add_argument("ref", metavar="REF")
    s.add_argument("value", metavar="VALUE")
    s = add("wait", cmd_wait, "wait until a window or element is there, or gone")
    target(s)
    s.add_argument("--gone", action="store_true")
    s.add_argument("--timeout", type=between(1, 110), default=10, help="seconds")
    o = p.parse_args()
    if o.command == "wait" and not (o.window or o.role or o.name):
        p.error("wait needs --window, --role or --name")
    return o


def show(res):
    """One list entry per line, so that long trees stay readable."""
    parts = []
    for key, value in res.items():
        if isinstance(value, list) and value and isinstance(value[0], dict):
            text = "[\n" + ",\n".join(json.dumps(v, ensure_ascii=False) for v in value) + "\n]"
        else:
            text = json.dumps(value, ensure_ascii=False)
        parts.append(f"{json.dumps(key)}:{text}")
    print("{" + ",".join(parts) + "}")


def main():
    o = arguments()
    try:
        load()
        show({"ok": True, **o.func(o)})
        return 0
    except Fail as e:
        show({"ok": False, "error": str(e), **e.extra})
        return e.code
    except GLibError as e:
        show({"ok": False, "error": f"{type(e).__name__}: {e}"})
        return 1


if __name__ == "__main__":
    sys.exit(main())
