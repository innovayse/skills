#!/usr/bin/env python3
"""Read and operate the iPhone or iPad Simulator on a Mac, in the background, by text.

Never moves the pointer, never sends keys, never raises a window: the Simulator's screen is read and
pressed through the Mac's Accessibility API, everything else goes through simctl.
Output: JSON on stdout, "ok" true or false.
Exit codes: 0 done, 1 failed, 2 wrong usage, 3 no simulator or Accessibility not granted,
4 not found or ambiguous, 5 refused (the message says what to do), 6 timed out.
"""
import argparse
import json
import os
import plistlib
import re
import subprocess
import sys
import tempfile
import time

BUNDLE = re.compile(r"^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$")
SECRET = re.compile(r"pass(word|code|phrase)|\bpin\b|\bcv[vc]\b|one-time"
                    r"|\u043f\u0430\u0440\u043e\u043b|\u0563\u0561\u0572\u057f\u0576\u0561\u0562\u0561\u057c", re.I)
FIELDS = ("AXTextField", "AXTextArea", "AXSearchField")
DEVICE = None

# The program text is fixed; the caller's words reach it only as the JSON constant ARG.
JXA = r"""
ObjC.import('Cocoa');
ObjC.import('ApplicationServices');
ObjC.bindFunction('AXIsProcessTrusted', ['bool', []]);
ObjC.bindFunction('AXUIElementCreateApplication', ['id', ['int']]);
ObjC.bindFunction('AXUIElementCreateSystemWide', ['id', []]);
ObjC.bindFunction('AXUIElementSetMessagingTimeout', ['int', ['id', 'float']]);
ObjC.bindFunction('AXUIElementCopyAttributeValue', ['int', ['id', 'id', 'id*']]);
ObjC.bindFunction('AXUIElementCopyElementAtPosition', ['int', ['id', 'float', 'float', 'id*']]);
ObjC.bindFunction('CFCopyDescription', ['id', ['id']]);
ObjC.bindFunction('AXUIElementCopyActionNames', ['int', ['id', 'id*']]);
ObjC.bindFunction('AXUIElementSetAttributeValue', ['int', ['id', 'id', 'id']]);
ObjC.bindFunction('AXUIElementPerformAction', ['int', ['id', 'id']]);
function raw(e, n) {
  const o = Ref();
  if ($.AXUIElementCopyAttributeValue(e, $(n), o) !== 0) return null;
  const v = o[0];
  return !v || (typeof v.isNil === 'function' && v.isNil()) ? null : v;
}
function plain(e, n) {
  const v = raw(e, n);
  const u = v === null ? null : ObjC.unwrap(v);
  return ['string', 'number', 'boolean'].indexOf(typeof u) >= 0 ? u : null;
}
function list(e, n) {
  const v = raw(e, n), out = [];
  if (v !== null) for (let i = 0; i < Number(v.count); i++) out.push(v.objectAtIndex(i));
  return out;
}
function actions(e) {
  const o = Ref();
  return $.AXUIElementCopyActionNames(e, o) === 0 ? ObjC.deepUnwrap(o[0]) || [] : [];
}
function frame(e) {
  const v = raw(e, 'AXFrame');
  const m = v && /x:([-\d.]+) y:([-\d.]+) w:([-\d.]+) h:([-\d.]+)/.exec(ObjC.unwrap($.CFCopyDescription(v)));
  return m ? m.slice(1).map(Number) : null;
}
// Bars at the edge of the screen often list no children, but answer when asked what is at a point.
// Such an element is remembered as a point, counted from the corner of the screen: {point: [x, y]}.
function under(app, root, point) {
  const o = Ref(), f = frame(root);
  return f && $.AXUIElementCopyElementAtPosition(app, f[0] + point[0], f[1] + point[1], o) === 0 ? o[0] : null;
}
function hidden(app, root, group) {
  const g = frame(group), f = frame(root), out = [], seen = {};
  if (!g || !f) return out;
  const wide = g[3] > 200 ? 60 : 16;
  for (let y = g[1] + 11; y < g[1] + g[3]; y += 22) {
    for (let x = g[0] + 8; x < g[0] + g[2]; x += wide) {
      const e = under(app, root, [x - f[0], y - f[1]]);
      const b = e && frame(e);
      if (!b || seen[b.join()]) continue;
      seen[b.join()] = true;
      const cx = b[0] + b[2] / 2, cy = b[1] + b[3] / 2;
      const inside = cx > g[0] && cx < g[0] + g[2] && cy > g[1] && cy < g[1] + g[3];
      if (inside && plain(e, 'AXRole') !== 'AXGroup') out.push(look(e, { point: [x - f[0], y - f[1]] }));
    }
  }
  return out;
}
function look(e, path) {
  const v = plain(e, 'AXValue');
  return { path: path, type: plain(e, 'AXRole') || '', subtype: plain(e, 'AXSubrole') || '',
    text: plain(e, 'AXDescription') || plain(e, 'AXTitle') || '', value: v === null ? '' : String(v),
    hint: plain(e, 'AXPlaceholderValue') || '', id: plain(e, 'AXIdentifier') || '',
    enabled: Number(plain(e, 'AXEnabled')) !== 0, selected: Number(plain(e, 'AXSelected')) === 1,
    focused: Number(plain(e, 'AXFocused')) === 1 };
}
function screen() {
  if (!$.AXIsProcessTrusted()) return { trusted: false };
  $.AXUIElementSetMessagingTimeout($.AXUIElementCreateSystemWide(), 4);
  const apps = $.NSRunningApplication.runningApplicationsWithBundleIdentifier('com.apple.iphonesimulator');
  if (!Number(apps.count)) return { trusted: true, windows: null };
  const app = $.AXUIElementCreateApplication(Number(apps.objectAtIndex(0).processIdentifier));
  const wins = list(app, 'AXWindows');
  const mine = wins.filter(function (w) {
    const t = plain(w, 'AXTitle') || '';
    return t === ARG.device || t.indexOf(ARG.device + ' \u2013 ') === 0;
  });
  const res = { trusted: true, windows: mine.length, app: app };
  if (mine.length === 1) {
    res.root = list(mine[0], 'AXChildren').filter(function (c) { return plain(c, 'AXSubrole') === 'iOSContentGroup'; })[0] || null;
  }
  return res;
}
function run() {
  const s = screen();
  const root = s.root, app = s.app;
  delete s.root;
  delete s.app;
  if (!root) return JSON.stringify(s);
  if (ARG.op === 'tree') {
    const end = Date.now() + 25000;
    s.elements = [];
    (function visit(e, path) {
      if (s.elements.length > 3000 || Date.now() > end) { s.truncated = true; return; }
      const kids = list(e, 'AXChildren');
      if (!kids.length && path.length && plain(e, 'AXRole') === 'AXGroup') {
        s.elements = s.elements.concat(hidden(app, root, e));
      }
      kids.forEach(function (c, i) {
        const p = path.concat(i);
        s.elements.push(look(c, p));
        visit(c, p);
      });
    })(root, []);
    return JSON.stringify(s);
  }
  let e = root;
  if (ARG.path === null) {
    // Scrolling and going back work from any element that offers the action.
    e = null;
    (function visit(x) {
      if (e) return;
      if (actions(x).indexOf(ARG.action) >= 0) { e = x; return; }
      list(x, 'AXChildren').forEach(visit);
    })(root);
    if (!e) { s.offered = false; return JSON.stringify(s); }
  } else {
    if (ARG.path.point) e = under(app, root, ARG.path.point);
    else ARG.path.forEach(function (i) { e = e && list(e, 'AXChildren')[i]; });
    const now = e ? look(e, ARG.path) : null;
    if (!now || now.type !== ARG.type || now.text !== ARG.text || now.id !== ARG.id) { s.moved = true; return JSON.stringify(s); }
  }
  s.offered = true;
  if (ARG.op === 'set') {
    s.error = $.AXUIElementSetAttributeValue(e, $('AXValue'), $(ARG.value));
    delay(0.3);
    s.now = look(e, ARG.path);
  } else if (actions(e).indexOf(ARG.action) < 0) s.offered = false;
  else s.error = $.AXUIElementPerformAction(e, $(ARG.action));
  return JSON.stringify(s);
}
"""


class Fail(Exception):
    def __init__(self, code, message, **extra):
        super().__init__(message)
        self.code, self.extra = code, extra


def call(cmd, timeout=60, check=True, stdin=None):
    feed = {"input": stdin} if stdin is not None else {"stdin": subprocess.DEVNULL}
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, errors="replace", timeout=timeout, **feed)
    except subprocess.TimeoutExpired:
        raise Fail(6, f"{' '.join(cmd[:3])} did not answer in {timeout} s")
    except FileNotFoundError:
        raise Fail(3, f"{cmd[0]} not found: this skill needs a Mac with Xcode")
    if check and r.returncode:
        raise Fail(1, (r.stderr or r.stdout).strip()[-500:])
    return r.stdout


def simctl(*args, **kw):
    return call(["xcrun", "simctl", *args], **kw)


def devices():
    found = json.loads(simctl("list", "devices", "available", "-j"))["devices"]
    return [{"name": d["name"], "udid": d["udid"], "state": d["state"],
             "system": k.rsplit(".", 1)[-1].replace("-", " ", 1).replace("-", ".")} for k, v in found.items() for d in v]


def choose(wanted, booted=True):
    every = devices()
    pool = [d for d in every if d["state"] == "Booted"] if booted else every
    if wanted:
        pool = [d for d in pool if wanted in (d["name"], d["udid"])]
    if len(pool) == 1:
        return pool[0]
    if pool:
        raise Fail(4, "several simulators match: pass --device with the udid", devices=pool)
    raise Fail(3, "no such simulator is running: boot one of these" if booted else "no such simulator",
               available=[f"{d['name']} ({d['system']})" for d in every])


def ax(op, **arg):
    arg.update(op=op, device=DEVICE["name"])
    out = call(["/usr/bin/osascript", "-l", "JavaScript", "-"], timeout=60, stdin=f"const ARG = {json.dumps(arg)};\n{JXA}")
    r = json.loads(out)
    if not r["trusted"]:
        raise Fail(3, "Accessibility is not granted to the program that runs this command: the person turns on their editor "
                      "or terminal in System Settings > Privacy & Security > Accessibility, then restarts it")
    if not r.get("windows"):
        raise Fail(3, "the simulator has no window that can be read: run boot. If it is open, it is on another desktop (Space)")
    if r["windows"] > 1:
        raise Fail(4, "two simulators have the same name: ask the person to close or rename one")
    if r.get("moved"):
        raise Fail(4, "the screen changed meanwhile: look again")
    return r


def secret(e):
    return "Secure" in e["subtype"] or (e["type"] in FIELDS and bool(SECRET.search(" ".join((e["text"], e["hint"], e["id"])))))


def tree(patience=6):
    """The screen. While an app opens it is empty, or the window cannot be read, for some seconds."""
    end = time.time() + patience
    while True:
        try:
            r = ax("tree")
            if r.get("elements") or time.time() >= end:
                break
        except Fail as e:
            if "no window" not in str(e) or time.time() >= end:
                raise
        time.sleep(0.5)
    if "elements" not in r:
        raise Fail(3, "the simulator shows no screen yet: wait until it has started")
    for e in r["elements"]:
        if secret(e):
            e["secret"], e["value"] = True, "(hidden)" if e["value"] else ""
    return r["elements"]


def show(e):
    out = {k: e[k] for k in ("text", "value", "hint", "id") if e[k]}
    out["type"] = e["type"][2:]
    out.update({k: True for k in ("selected", "focused", "secret") if e.get(k)})
    if not e["enabled"]:
        out["disabled"] = True
    return out


def find(items, text, by_id, index):
    """Exact text wins over contained text, so that "Save" does not hit "Save as"."""
    if by_id:
        items = [e for e in items if e["id"] == by_id]
    if text:
        want = text.casefold()
        labels = [[e[k].casefold() for k in ("text", "value", "hint") if e[k]] for e in items]
        items = ([e for e, l in zip(items, labels) if want in l]
                 or [e for e, l in zip(items, labels) if any(want in s.split("\n") for s in l)]
                 or [e for e, l in zip(items, labels) if any(want in s for s in l)])
    if index is not None:
        if index >= len(items):
            raise Fail(4, f"only {len(items)} matches", matches=[show(e) for e in items[:20]])
        return [items[index]]
    return items


def one(a, only=None):
    if not a.text and not a.id:
        raise Fail(2, "give a text or --id")
    end = time.time() + a.timeout
    while True:
        items = tree()
        hit = find([e for e in items if not only or e["type"] in only], a.text, a.id, a.index)
        if len(hit) == 1:
            return hit[0]
        if hit:
            raise Fail(4, f"{len(hit)} matches: use a longer text, --id or --index", matches=[show(e) for e in hit[:20]])
        if time.time() >= end:
            raise Fail(4, "not on this screen", visible=[e["text"] or e["value"] for e in items if e["text"] or e["value"]][:40])


def act(e, action):
    if not e["enabled"]:
        raise Fail(5, "the element is disabled", element=show(e))
    r = ax("act", action=action, path=e["path"], type=e["type"], text=e["text"], id=e["id"])
    if not r["offered"]:
        raise Fail(5, "the element cannot be pressed", element=show(e))
    # A press that opens a new screen often gets no answer in time, although it worked.
    if r["error"] == -25204:
        return {"uncertain": True}
    if r["error"]:
        raise Fail(1, f"accessibility error {r['error']}", element=show(e))
    return {}


def bundle(name):
    if not BUNDLE.match(name):
        raise Fail(2, f"not a bundle id: {name}")
    return name


def apps():
    text = simctl("listapps", DEVICE["udid"])
    data = plistlib.loads(call(["plutil", "-convert", "xml1", "-o", "-", "-"], stdin=text).encode())
    return {k: v for k, v in data.items()}


def pid(name):
    for line in simctl("spawn", DEVICE["udid"], "launchctl", "list").splitlines():
        if f"UIKitApplication:{name}[" in line and line.split()[0].isdigit():
            return int(line.split()[0])
    return None


def cmd_check(a):
    return {"device": DEVICE, "screen_readable": bool(tree()), "xcode": call(["xcodebuild", "-version"]).split("\n")[0]}


def cmd_devices(a):
    return {"devices": devices()}


def cmd_boot(a):
    d = choose(a.name, booted=False)
    if d["state"] != "Booted":
        simctl("boot", d["udid"])
    call(["open", "-g", "-a", "Simulator"])
    simctl("bootstatus", d["udid"], timeout=300)
    return {"booted": d["name"], "udid": d["udid"], "system": d["system"]}


def cmd_apps(a):
    return {"apps": sorted(f"{k} ({v.get('CFBundleDisplayName') or v.get('CFBundleName')})" for k, v in apps().items()
                           if (v.get("ApplicationType") == "User" or a.all) and (a.filter or "").lower() in k.lower())}


def cmd_tree(a):
    keep = [e for e in tree() if a.full or e["text"] or e["value"] or e["hint"] or e["type"] in FIELDS]
    return {"count": len(keep), "elements": [show(e) for e in keep[:a.limit]]}


def cmd_tap(a):
    e = one(a)
    return {"tapped": show(e), **act(e, "AXPress")}


def cmd_type(a):
    value = sys.stdin.read().rstrip("\n") if a.value == "-" else a.value
    a.text = a.into
    if a.into or a.id:
        e = one(a, FIELDS)
    else:
        e = next((x for x in tree() if x["focused"] and x["type"] in FIELDS), None)
        if not e:
            raise Fail(4, "no text field has the focus: pass --into or --id")
    if e.get("secret") and not a.test_account:
        raise Fail(5, "password field: the person types it. For a test account pass --test-account and the text on stdin")
    r = ax("set", value=value, path=e["path"], type=e["type"], text=e["text"], id=e["id"])
    if r["error"]:
        raise Fail(5, f"the field does not take text this way (error {r['error']}): the person types it", field=show(e))
    if e.get("secret"):
        return {"typed": True}
    return {"typed": True, "exact": r["now"]["value"] == value, "field": show(r["now"])}


def cmd_back(a):
    r = ax("act", action="AXCancel", path=None)
    if not r["offered"]:
        raise Fail(5, "this screen offers no way back: tap its back or close button")
    return {"back": True}


def cmd_scroll(a):
    r = ax("act", action="AXScrollDownByPage" if a.direction == "down" else "AXScrollUpByPage", path=None)
    if not r["offered"]:
        raise Fail(5, "nothing on this screen scrolls")
    return {"scrolled": a.direction, "moved": r["error"] == 0}


def cmd_wait(a):
    if not a.text and not a.id:
        raise Fail(2, "give a text or --id")
    end = time.time() + a.timeout
    while True:
        hit = find(tree(), a.text, a.id, None)
        if bool(hit) != a.gone:
            return {"gone": True} if a.gone else {"found": [show(e) for e in hit[:5]]}
        if time.time() >= end:
            raise Fail(6, "still there" if a.gone else "did not appear")
        time.sleep(0.4)


def cmd_screenshot(a):
    path = a.out
    if not path:
        fd, path = tempfile.mkstemp(prefix="simulator-", suffix=".png")
        os.close(fd)
    simctl("io", DEVICE["udid"], "screenshot", path)
    return {"file": os.path.abspath(path)}


def cmd_start(a):
    out = simctl("launch", *(["--terminate-running-process"] if a.restart else []), DEVICE["udid"], bundle(a.bundle))
    time.sleep(1.5)
    return {"started": a.bundle, "running": pid(a.bundle) is not None, "elements": len(tree(12)), "answer": out.strip()}


def cmd_stop(a):
    simctl("terminate", DEVICE["udid"], bundle(a.bundle), check=False)
    return {"stopped": a.bundle, "running": pid(a.bundle) is not None}


def cmd_open(a):
    if not re.match(r"^[a-z][a-z0-9+.-]*:", a.url, re.I):
        raise Fail(2, "not a link")
    simctl("openurl", DEVICE["udid"], a.url)
    return {"opened": a.url}


def cmd_install(a):
    plist = os.path.join(a.app, "Info.plist")
    if not os.path.isfile(plist):
        raise Fail(2, "not an .app folder. An .ipa for the store or a phone does not run in a simulator: build for the simulator")
    with open(plist, "rb") as f:
        info = plistlib.load(f)
    if "iPhoneSimulator" not in info.get("CFBundleSupportedPlatforms", ["iPhoneSimulator"]):
        raise Fail(5, "this app is built for a real iPhone: build it for the simulator")
    simctl("install", DEVICE["udid"], a.app, timeout=180)
    return {"installed": info["CFBundleIdentifier"], "version": info.get("CFBundleShortVersionString")}


def cmd_log(a):
    if a.crash:
        folder = os.path.expanduser("~/Library/Logs/DiagnosticReports")
        info = apps().get(bundle(a.bundle)) or {}
        name = info.get("CFBundleExecutable", a.bundle.split(".")[-1])
        files = sorted((os.path.join(folder, f) for f in os.listdir(folder) if f.startswith(name + "-")), key=os.path.getmtime)
        return {"reports": files[-5:]}
    number = pid(bundle(a.bundle))
    if not number:
        raise Fail(4, "the app is not running. If it crashed: log --crash")
    out = simctl("spawn", DEVICE["udid"], "log", "show", "--style", "compact", "--last", a.last, "--predicate",
                 f"processID == {number}", *(["--info", "--debug"] if a.verbose else []), timeout=110).splitlines()[1:]
    out = [l for l in out if not a.grep or re.search(a.grep, l, re.I)]
    return {"pid": number, "count": len(out), "lines": out[-a.lines:]}


def render(result):
    """JSON with one list item per line: short for the reader, still valid."""
    def value(v):
        if isinstance(v, list) and v and isinstance(v[0], (dict, str)):
            return "[\n  " + ",\n  ".join(json.dumps(i, ensure_ascii=False) for i in v) + "]"
        return json.dumps(v, ensure_ascii=False)
    return "{" + ",\n ".join(f"{json.dumps(k)}: {value(v)}" for k, v in result.items()) + "}"


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--device", help="name or udid, when several simulators run")
    sub = p.add_subparsers(dest="command", required=True)

    def add(name, fn, text):
        s = sub.add_parser(name, help=text, description=text)
        s.set_defaults(fn=fn)
        return s

    def target(s, timeout):
        s.add_argument("--id", help="accessibility identifier")
        s.add_argument("--index", type=int, help="which match, from 0")
        s.add_argument("--timeout", type=float, default=timeout, help="seconds to keep looking")

    add("devices", cmd_devices, "all simulators")
    add("boot", cmd_boot, "start a simulator behind the person's windows").add_argument("name", nargs="?")
    add("check", cmd_check, "which simulator runs, and can its screen be read")
    s = add("apps", cmd_apps, "installed apps")
    s.add_argument("filter", nargs="?")
    s.add_argument("--all", action="store_true", help="also Apple's own apps")
    s = add("tree", cmd_tree, "texts, fields and buttons on the screen")
    s.add_argument("--full", action="store_true", help="also elements without text")
    s.add_argument("--limit", type=int, default=150)
    s = add("tap", cmd_tap, "press the element with this text")
    s.add_argument("text", nargs="?")
    target(s, 0)
    s = add("type", cmd_type, "replace the text of a field; - reads it from stdin")
    s.add_argument("value")
    s.add_argument("--into", help="text, hint or label of the field")
    s.add_argument("--test-account", action="store_true", help="allow a password field")
    target(s, 0)
    add("back", cmd_back, "go back or close, like the back gesture")
    add("scroll", cmd_scroll, "scroll one page").add_argument("direction", choices=["down", "up"])
    s = add("wait", cmd_wait, "wait until a text appears or goes")
    s.add_argument("text", nargs="?")
    s.add_argument("--gone", action="store_true")
    target(s, 15)
    add("screenshot", cmd_screenshot, "save the screen as PNG").add_argument("--out")
    s = add("start", cmd_start, "open an app")
    s.add_argument("bundle")
    s.add_argument("--restart", action="store_true", help="stop it first")
    add("stop", cmd_stop, "stop an app; its data stays").add_argument("bundle")
    add("open", cmd_open, "open a web or app link").add_argument("url")
    add("install", cmd_install, "install or update an .app built for the simulator").add_argument("app")
    s = add("log", cmd_log, "log lines of one app")
    s.add_argument("bundle")
    s.add_argument("--crash", action="store_true", help="paths of its newest crash reports")
    s.add_argument("--last", default="2m", help="how far back, such as 30s, 5m")
    s.add_argument("--grep")
    s.add_argument("--verbose", action="store_true", help="also info and debug lines")
    s.add_argument("--lines", type=int, default=100)
    a = p.parse_args()
    global DEVICE
    try:
        if sys.platform != "darwin":
            raise Fail(3, "ios-ui.py works on a Mac only")
        if a.command not in ("devices", "boot"):
            DEVICE = choose(a.device)
        result, code = {"ok": True, **a.fn(a)}, 0
    except Fail as e:
        result, code = {"ok": False, "error": str(e), **{k: v for k, v in e.extra.items() if v}}, e.code
    print(render(result))
    return code


if __name__ == "__main__":
    sys.exit(main())
