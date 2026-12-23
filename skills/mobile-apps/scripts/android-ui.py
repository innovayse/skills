#!/usr/bin/env python3
"""Read and operate an Android phone or emulator through adb, by text instead of coordinates.

Output: JSON on stdout, "ok" true or false.
Exit codes: 0 done, 1 failed, 2 wrong usage, 3 no usable device, 4 not found or ambiguous,
5 refused (the message says what to do), 6 timed out.
"""
import argparse
import ipaddress
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET

# Windows that ask "install this app?" on phones that confirm every USB install.
INSTALLERS = ("com.miui.securitycenter", "com.miui.packageinstaller", "com.miui.global.packageinstaller")
INSTALL_WORDS = ("install", "continue installing", "install anyway", "\u0443\u0441\u0442\u0430\u043d\u043e\u0432\u0438\u0442\u044c",
                 "\u057f\u0565\u0572\u0561\u0564\u0580\u0565\u056c", "\u5b89\u88c5", "\u7ee7\u7eed\u5b89\u88c5")
HINTS = {
    "INSTALL_FAILED_USER_RESTRICTED": "the phone refused: run again with --accept-prompt, or the person turns on "
                                      "'Install via USB' in Developer options (Xiaomi asks for a SIM and an account)",
    "INSTALL_FAILED_UPDATE_INCOMPATIBLE": "the installed app has another signature (release against debug). Uninstalling "
                                          "deletes its data: ask the person, or build a variant with another application id",
    "INSTALL_FAILED_VERSION_DOWNGRADE": "the installed version is newer: raise versionCode, or ask before uninstalling",
    "INSTALL_FAILED_INSUFFICIENT_STORAGE": "the phone is full: tell the person",
    "INSTALL_FAILED_NO_MATCHING_ABIS": "the APK has no code for this processor: build for the ABI of `check`",
}
KEYS = {"back": 4, "home": 3, "enter": 66, "tab": 61, "delete": 67, "wake": 224, "search": 84}
PACKAGE = re.compile(r"^[A-Za-z][\w]*(\.[A-Za-z]\w*)+$")
SERIAL = None


class Fail(Exception):
    def __init__(self, code, message, **extra):
        super().__init__(message)
        self.code, self.extra = code, extra


def adb_path():
    home = os.path.expanduser("~")
    roots = [os.environ.get("ANDROID_HOME"), os.environ.get("ANDROID_SDK_ROOT"),
             home + "/Library/Android/sdk", home + "/Android/Sdk"]
    found = shutil.which("adb") or next(
        (p for p in (r + "/platform-tools/adb" for r in roots if r) if os.access(p, os.X_OK)), None)
    if not found:
        raise Fail(3, "adb not found: install Android platform-tools")
    return found


def adb(*args, timeout=30, stdin=None, binary=False):
    cmd = [adb_path()] + (["-s", SERIAL] if SERIAL else []) + list(args)
    # Without input, stdin must be closed: adb shell would swallow the caller's.
    feed = {"input": stdin.encode()} if stdin is not None else {"stdin": subprocess.DEVNULL}
    try:
        r = subprocess.run(cmd, capture_output=True, timeout=timeout, **feed)
    except subprocess.TimeoutExpired:
        raise Fail(6, f"adb {args[0]} did not answer in {timeout} s")
    if r.returncode and re.search(rb"device .*(not found|offline|unauthorized)|no devices", r.stderr):
        raise Fail(3, r.stderr.decode("utf-8", "replace").strip())
    return r.stdout if binary else r.stdout.decode("utf-8", "replace").strip()


def shell(command, timeout=30):
    return adb("shell", command, timeout=timeout)


def choose(serial):
    global SERIAL
    rows = [l.split() for l in adb("devices").splitlines()[1:] if l.strip()]
    ready = [r[0] for r in rows if r[1] == "device"]
    wanted = serial or os.environ.get("ANDROID_SERIAL")
    if wanted:
        if wanted not in ready:
            raise Fail(3, f"{wanted} is not ready", devices=rows)
        SERIAL = wanted
    elif len(ready) == 1:
        SERIAL = ready[0]
    elif ready:
        raise Fail(4, "several devices: pass --serial", devices=ready)
    else:
        raise Fail(3, "no device ready. 'unauthorized': the person accepts the USB debugging question on the phone. "
                      "Nothing listed: check the cable and USB debugging in Developer options", devices=rows)


def package(name):
    if not PACKAGE.match(name):
        raise Fail(2, f"not a package name: {name}")
    if not shell(f"pm path {name}"):
        near = [p[8:] for p in shell("pm list packages").splitlines() if name.split(".")[1] in p]
        raise Fail(4, f"{name} is not installed", similar=near[:20])
    return name


def focus():
    m = re.search(r"mCurrentFocus=Window\{\S+ \S+ ([^}\s]+)", shell("dumpsys window | grep mCurrentFocus"))
    return m.group(1) if m else ""


def locked():
    return "isKeyguardShowing=true" in shell("dumpsys window | grep isKeyguardShowing")


def dump(tries=3):
    out = ""
    for i in range(tries):
        out = adb("exec-out", "uiautomator dump /dev/tty 2>/dev/null", timeout=40)
        # Some phones print a stack trace before the XML, all print a line after it.
        a, b = out.find("<?xml"), out.rfind("</hierarchy>")
        if a >= 0 and b > a:
            return [n for n in map(node, ET.fromstring(out[a:b + 12]).iter("node")) if n]
        time.sleep(0.5)
    raise Fail(6, "the screen could not be read: it never stops moving (video, animation), or it is off. "
                  "Use screenshot", detail=out[-200:])


def node(e):
    m = re.match(r"\[(-?\d+),(-?\d+)\]\[(-?\d+),(-?\d+)\]", e.get("bounds", ""))
    if not m:
        return None
    x1, y1, x2, y2 = map(int, m.groups())
    if x2 <= x1 or y2 <= y1:
        return None
    n = {"text": e.get("text", ""), "desc": e.get("content-desc", ""), "hint": e.get("hint", ""),
         "id": e.get("resource-id", ""), "type": e.get("class", "").split(".")[-1],
         "package": e.get("package", ""), "at": [(x1 + x2) // 2, (y1 + y2) // 2]}
    for flag in ("clickable", "checked", "selected", "focused", "password", "scrollable"):
        if e.get(flag) == "true":
            n[flag] = True
    if e.get("enabled") == "false":
        n["disabled"] = True
    if n.get("password"):
        n["text"] = "(hidden)" if n["text"] else ""
    return n


def show(n):
    return {k: v for k, v in n.items() if v and k != "package"}


def find(nodes, text, by_id, index):
    """Exact text wins over contained text, so that "Save" does not hit "Save as"."""
    if by_id:
        nodes = [n for n in nodes if n["id"] == by_id or n["id"].endswith("/" + by_id)]
    if text:
        want = text.casefold()
        labels = [[n[k].casefold() for k in ("text", "desc", "hint") if n[k]] for n in nodes]
        nodes = ([n for n, l in zip(nodes, labels) if want in l]
                 # Flutter joins a label with its details, one per line.
                 or [n for n, l in zip(nodes, labels) if any(want in s.split("\n") for s in l)]
                 or [n for n, l in zip(nodes, labels) if any(want in s for s in l)])
    unique = list({tuple(n["at"]): n for n in nodes}.values())
    if index is not None:
        if index >= len(unique):
            raise Fail(4, f"only {len(unique)} matches", matches=[show(n) for n in unique[:20]])
        return [unique[index]]
    return unique


def keyboard_top():
    if "mInputShown=true" not in shell("dumpsys input_method | grep mInputShown"):
        return None
    m = re.search(r"touchable region=SkRegion\(\((-?\d+),(\d+)", shell("dumpsys window InputMethod"))
    return int(m.group(2)) if m else None


def one(a):
    if not a.text and not a.id:
        raise Fail(2, "give a text or --id")
    end = time.time() + a.timeout
    while True:
        nodes = dump()
        hit = find(nodes, a.text, a.id, a.index)
        if len(hit) == 1:
            return hit[0]
        if hit:
            raise Fail(4, f"{len(hit)} matches: use a longer text, --id or --index",
                       matches=[show(n) for n in hit[:20]])
        if time.time() >= end:
            raise Fail(4, "not on this screen", window=focus(),
                       visible=[n["text"] or n["desc"] for n in nodes if n["text"] or n["desc"]][:40])


def touch(n, long=False):
    if n.get("disabled"):
        raise Fail(5, "the element is disabled", element=show(n))
    x, y = n["at"]
    top = keyboard_top()
    if top is not None and y >= top:
        raise Fail(5, "the keyboard covers it: run `key back`, then again", element=show(n))
    shell(f"input swipe {x} {y} {x} {y} 800" if long else f"input tap {x} {y}")


def cmd_check(a):
    out = shell("getprop ro.product.manufacturer; getprop ro.product.model; getprop ro.build.version.release; "
                "getprop ro.product.cpu.abi; getprop persist.sys.locale; dumpsys power | grep mWakefulness=").splitlines()
    out += [""] * (6 - len(out))
    return {"serial": SERIAL, "maker": out[0], "model": out[1], "android": out[2], "abi": out[3],
            "language": out[4], "awake": "Awake" in out[5], "locked": locked(), "window": focus()}


def cmd_apps(a):
    return {"apps": sorted(p[8:] for p in shell("pm list packages -3").splitlines() if (a.filter or "") in p)}


def cmd_tree(a):
    keep = [n for n in dump() if n["text"] or n["desc"] or n["hint"] or n.get("password")
            or n["type"].endswith("EditText") or a.full]
    return {"window": focus(), "count": len(keep), "elements": [show(n) for n in keep[:a.limit]]}


def cmd_tap(a):
    n = one(a)
    touch(n, a.long)
    return {"tapped": show(n)}


def cmd_type(a):
    value = sys.stdin.read().rstrip("\n") if a.value == "-" else a.value
    if not value or not value.isascii() or not value.isprintable():
        raise Fail(5, "adb types one line of ASCII only. For other text the person types it, "
                      "or the app is opened with the text already in it (a link or a share intent)")
    n = None
    if a.into or a.id:
        a.text = a.into
        n = one(a)
        touch(n)
        time.sleep(0.6)
    target = next((m for m in dump() if m.get("focused") and (m["type"].endswith("EditText") or m.get("password"))), None)
    if not target:
        raise Fail(4, "no text field has the focus: pass --into or --id", tapped=show(n) if n else None)
    if target.get("password") and not a.test_account:
        raise Fail(5, "password field: the person types it. For a test account pass --test-account and the text on stdin")
    if a.clear and target["text"]:
        shell("input keyevent 123; input keyevent " + " ".join(["67"] * (len(target["text"]) + 1)))
    # `input` turns %s into a space, so a literal %s is typed in two parts.
    # Sent on stdin: the text does not show up in this computer's process list.
    parts = value.replace("%s", "%\0s").split("\0")
    adb("shell", stdin="".join(f"input text {shlex.quote(p.replace(' ', '%s'))}\n" for p in parts))
    after = next((m for m in dump() if m.get("focused")), {})
    if target.get("password"):
        return {"typed": True, "field": show(after)}
    return {"typed": True, "exact": after.get("text") == value, "field": show(after)}


def cmd_key(a):
    shell(f"input keyevent {KEYS[a.key]}")
    return {"key": a.key, "window": focus()}


def cmd_scroll(a):
    w, h = map(int, re.findall(r"(\d+)x(\d+)", shell("wm size"))[-1])
    y1, y2 = (h * 7 // 10, h * 3 // 10) if a.direction == "down" else (h * 3 // 10, h * 7 // 10)
    shell(f"input swipe {w // 2} {y1} {w // 2} {y2} 400")
    return {"scrolled": a.direction}


def cmd_wait(a):
    if not a.text and not a.id:
        raise Fail(2, "give a text or --id")
    end = time.time() + a.timeout
    while True:
        hit = find(dump(), a.text, a.id, None)
        if bool(hit) != a.gone:
            return {"gone": True} if a.gone else {"found": [show(n) for n in hit[:5]]}
        if time.time() >= end:
            raise Fail(6, "still there" if a.gone else "did not appear", window=focus())


def cmd_screenshot(a):
    data = adb("exec-out", "screencap -p", binary=True)
    start = data.find(b"\x89PNG")  # foldables print a warning first
    if start < 0:
        raise Fail(1, "no picture: the window may forbid screenshots")
    path = a.out
    if not path:
        fd, path = tempfile.mkstemp(prefix="phone-", suffix=".png")
        os.close(fd)
    with open(path, "wb") as f:
        f.write(data[start:])
    return {"file": os.path.abspath(path), "window": focus()}


def cmd_start(a):
    pkg = package(a.package)
    if a.restart:
        shell(f"am force-stop {pkg}")
    activity = shell(f"cmd package resolve-activity --brief -c android.intent.category.LAUNCHER {pkg}").splitlines()[-1]
    if "/" not in activity:
        raise Fail(1, "the app has no launcher screen")
    out = shell(f"am start -W -n {shlex.quote(activity)}", timeout=60)
    if "Error" in out:
        raise Fail(1, out)
    window = focus()
    return {"started": activity, "window": window, "in_front": window.startswith(pkg + "/"), "locked": locked()}


def cmd_stop(a):
    shell(f"am force-stop {package(a.package)}")
    return {"stopped": a.package, "running": bool(shell(f"pidof {a.package}"))}


def cmd_install(a):
    if not os.path.isfile(a.apk):
        raise Fail(2, f"no such file: {a.apk}")
    accepted = None
    with tempfile.TemporaryFile() as log:
        p = subprocess.Popen([adb_path(), "-s", SERIAL, "install", "-r"] + (["-t"] if a.test_only else []) + [a.apk],
                             stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT)
        end = time.time() + a.timeout
        while p.poll() is None:
            if time.time() > end:
                p.kill()
                raise Fail(6, "the install did not finish: the phone may be waiting for an answer", window=focus())
            if a.accept_prompt and not accepted and focus().startswith(INSTALLERS):
                try:
                    nodes = dump(1)
                except Fail:
                    continue
                b = next((n for n in nodes if n["package"] in INSTALLERS and not n.get("disabled")
                          and (n["text"] or n["desc"]).strip().casefold() in INSTALL_WORDS), None)
                if b:
                    shell(f"input tap {b['at'][0]} {b['at'][1]}")
                    accepted = b["text"] or b["desc"]
            time.sleep(0.4)
        log.seek(0)
        out = log.read().decode("utf-8", "replace")
    if p.returncode or "Success" not in out:
        code = re.search(r"INSTALL_\w+", out)
        raise Fail(5 if code and code.group() in HINTS else 1, HINTS.get(code.group() if code else "", "install failed"),
                   reason=code.group() if code else None, detail=out.strip()[-400:])
    return {"installed": a.apk, "prompt_accepted": accepted}


def cmd_log(a):
    if a.crash:
        out = adb("logcat", "-d", "-b", "crash", "-v", "time", timeout=60).splitlines()
        return {"lines": out[-a.lines:]}
    pid = shell(f"pidof -s {package(a.package)}")
    if not pid:
        raise Fail(4, "the app is not running. If it crashed: log --crash")
    out = adb("logcat", "-d", "-v", "time", f"--pid={pid}", f"*:{a.level}", timeout=60).splitlines()
    out = [l for l in out if not a.grep or re.search(a.grep, l, re.I)]
    return {"pid": int(pid), "count": len(out), "lines": out[-a.lines:]}


def own_addresses():
    tool = ["ip", "-4", "addr"] if shutil.which("ip") else ["ifconfig"]
    out = subprocess.run(tool, capture_output=True, text=True).stdout
    return [i for i in re.findall(r"inet (?:addr:)?(\d+\.\d+\.\d+\.\d+)", out) if not i.startswith("127.")]


def cmd_net(a):
    m = re.search(r"inet (\S+)", shell("ip -4 addr show wlan0"))
    dns = re.search(r"InterfaceName: wlan0.*?DnsAddresses: \[([^\]]*)\]", shell("dumpsys connectivity"))
    mine = own_addresses()
    wifi = ipaddress.ip_interface(m.group(1)) if m else None
    same = [i for i in mine if wifi and ipaddress.ip_address(i) in wifi.network]
    servers = re.findall(r"[0-9a-fA-F.:]{3,}", dns.group(1)) if dns else []
    res = {"phone": str(wifi) if wifi else None, "phone_dns": servers, "computer": mine, "same_network": bool(same),
           "computer_address_for_phone": same[0] if same else None,
           "private_dns": shell("settings get global private_dns_mode")}
    if not same:
        res["problem"] = ("the phone is not on Wi-Fi" if not wifi else
                          f"no address of this computer is in the phone's network {wifi.network}")
    if a.host:
        if not re.match(r"^[A-Za-z0-9.-]+$", a.host) or a.host.startswith("-"):
            raise Fail(2, "not a host name")
        r = re.search(r"PING \S+ \(([^)]+)\)", shell(f"ping -c 1 -W 2 {a.host} 2>&1"))
        res.update(host=a.host, resolves_to=r.group(1) if r else None,
                   points_here=bool(r and r.group(1) in mine))
    return res


def render(result):
    """JSON with one list item per line: short for the reader, still valid."""
    def value(v):
        if isinstance(v, list) and v and isinstance(v[0], (dict, str)):
            return "[\n  " + ",\n  ".join(json.dumps(i, ensure_ascii=False) for i in v) + "]"
        return json.dumps(v, ensure_ascii=False)
    return "{" + ",\n ".join(f"{json.dumps(k)}: {value(v)}" for k, v in result.items()) + "}"


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--serial", help="device id, when several are connected (or ANDROID_SERIAL)")
    sub = p.add_subparsers(dest="command", required=True)

    def add(name, fn, text):
        s = sub.add_parser(name, help=text, description=text)
        s.set_defaults(fn=fn)
        return s

    def target(s, timeout):
        s.add_argument("--id", help="resource id, with or without the package")
        s.add_argument("--index", type=int, help="which match, from 0")
        s.add_argument("--timeout", type=float, default=timeout, help="seconds to keep looking")

    add("check", cmd_check, "device, language, lock state, window in front")
    add("apps", cmd_apps, "installed apps").add_argument("filter", nargs="?")
    s = add("tree", cmd_tree, "texts, fields and buttons on the screen")
    s.add_argument("--full", action="store_true", help="also elements without text")
    s.add_argument("--limit", type=int, default=150)
    s = add("tap", cmd_tap, "tap the element with this text")
    s.add_argument("text", nargs="?")
    s.add_argument("--long", action="store_true")
    target(s, 0)
    s = add("type", cmd_type, "type ASCII text into a field; - reads it from stdin")
    s.add_argument("value")
    s.add_argument("--into", help="text, hint or label of the field")
    s.add_argument("--clear", action="store_true", help="empty the field first")
    s.add_argument("--test-account", action="store_true", help="allow a password field")
    target(s, 0)
    add("key", cmd_key, "press a key").add_argument("key", choices=sorted(KEYS))
    add("scroll", cmd_scroll, "scroll the screen").add_argument("direction", choices=["down", "up"])
    s = add("wait", cmd_wait, "wait until a text appears or goes")
    s.add_argument("text", nargs="?")
    s.add_argument("--gone", action="store_true")
    target(s, 15)
    add("screenshot", cmd_screenshot, "save the screen as PNG").add_argument("--out")
    s = add("start", cmd_start, "open an app")
    s.add_argument("package")
    s.add_argument("--restart", action="store_true", help="stop it first")
    add("stop", cmd_stop, "stop an app; its data stays").add_argument("package")
    s = add("install", cmd_install, "install or update an APK, never uninstalls")
    s.add_argument("apk")
    s.add_argument("--accept-prompt", action="store_true", help="press Install in the phone maker's USB question")
    s.add_argument("--test-only", action="store_true", help="allow an APK marked testOnly")
    s.add_argument("--timeout", type=float, default=180)
    s = add("log", cmd_log, "log lines of one app")
    s.add_argument("package", nargs="?")
    s.add_argument("--crash", action="store_true", help="the crash buffer, also after the app died")
    s.add_argument("--level", choices=list("VDIWEF"), default="I")
    s.add_argument("--grep")
    s.add_argument("--lines", type=int, default=100)
    add("net", cmd_net, "can the phone reach this computer, and by which name").add_argument("--host")
    a = p.parse_args()
    if a.command == "log" and not a.package and not a.crash:
        p.error("log needs a package or --crash")
    try:
        choose(a.serial)
        result, code = {"ok": True, **a.fn(a)}, 0
    except Fail as e:
        result, code = {"ok": False, "error": str(e), **{k: v for k, v in e.extra.items() if v}}, e.code
    print(render(result))
    return code


if __name__ == "__main__":
    sys.exit(main())
