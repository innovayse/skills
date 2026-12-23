#!/usr/bin/env bash
# Read and operate macOS programs through the Accessibility API, in the background.
# Never moves the pointer, never sends keys, never raises a window.
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: mac-ui.sh <command> [options]

Commands
  check                                   is Accessibility granted to the calling program (never opens a dialog)
  apps                                    running programs: name, bundle, pid
  windows   --app A                       windows of a program
  tree      --app A [--window T] [--role R] [--name N] [--depth 14] [--limit 200] [--full] [--wake]
  get-value REF                           full value of one element
  press     REF [--action NAME]           AXPress by default; also AXConfirm, AXCancel, AXIncrement, AXDecrement
  set-value REF [--] VALUE                replaces the WHOLE value of a field, slider or stepper
  menu      --app A [--list] "File" "Export"   press a menu item by its path, or list what is under the path
  wait      --app A [--window T] [--role R] [--name N] [--gone] [--timeout 10]

  A         name, bundle id or pid. T, N: text contained in the title or name. R: exact role, e.g. AXButton.
  REF       from tree. It holds the pid, the window, the path and a fingerprint of role and name,
            and is checked again before every action.
  --full    also list unnamed containers; --wake asks an Electron program to publish its tree.

Output: JSON on stdout, "ok" true or false.
Exit codes: 0 done, 1 failed, 2 wrong usage, 3 Accessibility not granted, 4 not found, stale or ambiguous,
            5 refused or no usable action (tell the person what to press), 6 wait timed out.
USAGE
}

for arg in "$@"; do
  case "$arg" in
    --) break ;;
    -h|--help) usage; exit 0 ;;
  esac
done
case "${1:-}" in
  check|apps|windows|tree|get-value|press|set-value|menu|wait) ;;
  "") usage >&2; exit 2 ;;
  *) printf 'error: unknown command: %s (see -h)\n' "$1" >&2; exit 2 ;;
esac
[[ "$(uname -s)" == "Darwin" ]] || { echo "error: mac-ui.sh works on macOS only" >&2; exit 2; }
[[ -x /usr/bin/osascript ]] || { echo "error: /usr/bin/osascript not found" >&2; exit 1; }

# The program text is fixed; the caller's words reach it only as argv.
run_jxa() {
  /usr/bin/osascript -l JavaScript - "$@" <<'JXA'
ObjC.import('Cocoa');
ObjC.import('ApplicationServices');
ObjC.bindFunction('AXIsProcessTrusted', ['bool', []]);
ObjC.bindFunction('AXUIElementCreateApplication', ['id', ['int']]);
ObjC.bindFunction('AXUIElementCreateSystemWide', ['id', []]);
ObjC.bindFunction('AXUIElementSetMessagingTimeout', ['int', ['id', 'float']]);
ObjC.bindFunction('AXUIElementCopyAttributeValue', ['int', ['id', 'id', 'id*']]);
ObjC.bindFunction('AXUIElementCopyActionNames', ['int', ['id', 'id*']]);
ObjC.bindFunction('AXUIElementSetAttributeValue', ['int', ['id', 'id', 'id']]);
ObjC.bindFunction('AXUIElementPerformAction', ['int', ['id', 'id']]);

const ACTIONS = ['AXPress', 'AXConfirm', 'AXCancel', 'AXIncrement', 'AXDecrement'];
// Pressing these opens a menu on the person's screen and takes the keyboard.
const OPENS_MENU = ['AXPopUpButton', 'AXMenuButton', 'AXMenuBarItem', 'AXMenuItem'];
const TEXT_ROLES = ['AXTextField', 'AXTextArea', 'AXComboBox'];
const NUMBER_ROLES = ['AXSlider', 'AXIncrementor', 'AXStepper', 'AXScrollBar', 'AXSplitter'];
const SECRET = /pass(word|code|phrase|wort)|contrase|mot de passe|\bpin\b|\bcv[vc]\b|one-time|парол|գաղտնաբառ/i;
// Permission dialogs, sign-in panels and password stores belong to the person alone.
const BLOCKED = ['com.apple.securityagent', 'com.apple.usernotificationcenter', 'com.apple.loginwindow',
  'com.apple.localauthentication.uiagent', 'com.apple.coreservices.uiagent', 'com.apple.passwords',
  'com.apple.keychainaccess', 'com.apple.accessibility.universalaccessauthwarn', 'com.1password.1password',
  'com.agilebits.onepassword7', 'com.agilebits.onepassword4', 'com.bitwarden.desktop', 'org.keepassxc.keepassxc',
  'com.lastpass.lastpassmacdesktop', 'com.dashlane.dashlanephonefinal', 'in.sinew.enpass-desktop'];
const AX_ERRORS = {
  '-25200': 'the program reported a failure', '-25201': 'illegal argument', '-25202': 'the element is gone',
  '-25204': 'the program did not answer in time', '-25205': 'the element does not have this attribute',
  '-25206': 'the element does not support this action', '-25208': 'the program does not support this',
  '-25211': 'Accessibility is not granted', '-25212': 'no value'
};
const started = Date.now();

function Fail(code, message, extra) { this.code = code; this.message = message; this.extra = extra || {}; }
function axError(e) { return (AX_ERRORS[String(e)] || 'accessibility error') + ' (' + e + ')'; }

function raw(el, name) {
  const out = Ref();
  if ($.AXUIElementCopyAttributeValue(el, $(name), out) !== 0) return null;
  const v = out[0];
  if (!v || (typeof v.isNil === 'function' && v.isNil())) return null;
  return v;
}
function plain(el, name) {
  const v = raw(el, name);
  if (v === null) return null;
  const u = ObjC.unwrap(v);
  return ['string', 'number', 'boolean'].indexOf(typeof u) >= 0 ? u : null;
}
function text(el, name) { const v = plain(el, name); return typeof v === 'string' ? v.trim() : ''; }
function list(el, name) {
  const v = raw(el, name);
  const out = [];
  if (v === null) return out;
  const n = Number(v.count);
  for (let i = 0; i < n; i++) out.push(v.objectAtIndex(i));
  return out;
}
function actionsOf(el) {
  const out = Ref();
  if ($.AXUIElementCopyActionNames(el, out) !== 0) return [];
  const names = ObjC.deepUnwrap(out[0]) || [];
  return names.filter(function (a) { return ACTIONS.indexOf(a) >= 0; });
}
function hash(s) {
  let h = 0x811c9dc5;
  for (let i = 0; i < s.length; i++) h = Math.imul(h ^ s.charCodeAt(i), 0x01000193);
  return ('0000000' + (h >>> 0).toString(16)).slice(-8);
}
function has(hay, needle) { return String(hay).toLowerCase().indexOf(String(needle).toLowerCase()) >= 0; }
function clip(v) { return typeof v === 'string' && v.length > 200 ? v.slice(0, 200) + '…' : v; }

function isSecret(el, role, subrole) {
  if (subrole === 'AXSecureTextField') return true;
  if (TEXT_ROLES.indexOf(role) < 0) return false;
  const t = raw(el, 'AXTitleUIElement');
  const labels = ['AXTitle', 'AXDescription', 'AXPlaceholderValue', 'AXHelp', 'AXIdentifier', 'AXDOMIdentifier']
    .map(function (a) { return text(el, a); });
  if (t) labels.push(text(t, 'AXValue'), text(t, 'AXTitle'));
  return SECRET.test(labels.join(' '));
}
function rowText(el, depth, found) {
  // A row or cell has no name of its own: its first texts tell it from its neighbours.
  if (depth > 4 || found.length >= 3) return found;
  list(el, 'AXChildren').slice(0, 12).forEach(function (c) {
    if (found.length >= 3) return;
    const role = text(c, 'AXRole');
    if (role === 'AXStaticText' || role === 'AXTextField') {
      if (!isSecret(c, role, text(c, 'AXSubrole'))) {
        const v = text(c, 'AXValue');
        if (v) found.push(v.slice(0, 80));
      }
    } else rowText(c, depth + 1, found);
  });
  return found;
}
function nameOf(el, role) {
  let n = text(el, 'AXTitle') || text(el, 'AXDescription');
  if (n) return n;
  const t = raw(el, 'AXTitleUIElement');
  if (t) n = text(t, 'AXValue') || text(t, 'AXTitle');
  if (!n) n = text(el, 'AXPlaceholderValue');
  if (!n && (role === 'AXRow' || role === 'AXCell')) n = rowText(el, 0, []).join(' | ');
  return n;
}
function describe(el, parentChain) {
  const role = text(el, 'AXRole');
  const subrole = text(el, 'AXSubrole');
  const name = nameOf(el, role);
  return { el: el, role: role, subrole: subrole, name: name,
    chain: parentChain + '>' + role + '|' + subrole + '|' + name };
}

function running() {
  const all = $.NSWorkspace.sharedWorkspace.runningApplications;
  const out = [];
  for (let i = 0; i < Number(all.count); i++) {
    const a = all.objectAtIndex(i);
    out.push({ name: ObjC.unwrap(a.localizedName) || '', bundle: ObjC.unwrap(a.bundleIdentifier) || '',
      pid: Number(a.processIdentifier), regular: Number(a.activationPolicy) === 0, hidden: !!a.hidden });
  }
  return out;
}
function allowed(app) {
  if (BLOCKED.indexOf(app.bundle.toLowerCase()) >= 0) {
    throw new Fail(5, app.name + ' shows permission, sign-in or password windows. The person answers these, not Sonik.');
  }
  return app;
}
function findApp(want) {
  if (!want) throw new Fail(2, '--app is required');
  const all = running();
  const w = String(want).toLowerCase();
  let hits = all.filter(function (a) {
    return String(a.pid) === w || a.bundle.toLowerCase() === w || a.name.toLowerCase() === w;
  });
  if (hits.length > 1 && hits.some(function (a) { return a.regular; })) {
    hits = hits.filter(function (a) { return a.regular; });
  }
  if (!hits.length) throw new Fail(4, 'no running program is called ' + want + '; see apps', { missing: true });
  if (hits.length > 1) {
    throw new Fail(4, 'several programs match; use the pid', { pids: hits.map(function (a) { return a.pid; }) });
  }
  return allowed(hits[0]);
}
function needTrust() {
  if (!$.AXIsProcessTrusted()) {
    throw new Fail(3, 'Accessibility is not granted to the program that runs this command',
      { tell: 'System Settings > Privacy & Security > Accessibility: turn on the editor or terminal that runs Sonik, then restart it.' });
  }
  $.AXUIElementSetMessagingTimeout($.AXUIElementCreateSystemWide(), 3);
}
function windowsOf(app) {
  return list($.AXUIElementCreateApplication(app.pid), 'AXWindows').map(function (el) {
    const w = { el: el, title: text(el, 'AXTitle'), role: text(el, 'AXRole'), subrole: text(el, 'AXSubrole') };
    w.hash = hash(w.role + '|' + w.subrole + '|' + w.title);
    return w;
  });
}
function pickWindow(app, want) {
  const all = windowsOf(app);
  if (!all.length) {
    throw new Fail(4, 'no window of ' + app.name + ' can be read: it has none, or it is on another desktop (Space)', { missing: true });
  }
  let hits;
  if (want) {
    hits = all.filter(function (w) { return w.title === want; });
    if (!hits.length) hits = all.filter(function (w) { return has(w.title, want); });
  } else {
    const main = raw($.AXUIElementCreateApplication(app.pid), 'AXMainWindow');
    const title = main ? text(main, 'AXTitle') : null;
    hits = all.filter(function (w) { return w.title === title; }).slice(0, 1);
    if (!hits.length) hits = all.slice(0, 1);
  }
  const titles = all.map(function (w) { return w.title; });
  if (!hits.length) throw new Fail(4, 'no window title contains ' + want, { missing: true, windows: titles });
  if (hits.length > 1) throw new Fail(4, 'several windows match; give more of the title', { windows: titles });
  const win = hits[0];
  win.twin = all.filter(function (w) { return w.hash === win.hash; }).length > 1;
  return win;
}

function walk(app, win, o) {
  const out = [];
  const state = { seen: 0, truncated: false };
  function visit(el, path, depth, chain) {
    if (out.length >= o.limit || state.seen >= 6000 || Date.now() - started > o.deadline) { state.truncated = true; return; }
    state.seen++;
    const d = describe(el, chain);
    const acts = actionsOf(el);
    const secret = isSecret(el, d.role, d.subrole);
    const value = secret ? null : plain(el, 'AXValue');
    const wanted = o.role || o.name
      ? (!o.role || d.role === o.role) && (!o.name || has(d.name, o.name) ||
        (d.role === 'AXStaticText' && typeof value === 'string' && has(value, o.name)))
      : o.full || d.name || acts.length || (value !== null && value !== '') || secret;
    if (wanted) {
      const e = { ref: win.twin ? null : [app.pid, win.hash, path, hash(d.chain)].join('/'),
        depth: depth, role: d.role, name: clip(d.name), value: clip(value) };
      if (d.subrole) e.subrole = d.subrole;
      if (secret) { e.value = null; e.secret = true; }
      const enabled = plain(el, 'AXEnabled');
      e.enabled = enabled === null ? null : !!enabled;
      e.actions = OPENS_MENU.indexOf(d.role) >= 0 ? [] : acts;
      out.push(e);
    }
    const kids = list(el, 'AXChildren');
    if (kids.length && depth >= o.depth) { state.truncated = true; return; }
    kids.forEach(function (c, i) { visit(c, path + '.' + i, depth + 1, d.chain); });
  }
  list(win.el, 'AXChildren').forEach(function (c, i) { visit(c, String(i), 1, ''); });
  return { elements: out, truncated: state.truncated };
}

function resolve(ref) {
  const m = /^(\d+)\/([0-9a-f]{8})\/(\d+(?:\.\d+)*)\/([0-9a-f]{8})$/.exec(ref || '');
  if (!m) throw new Fail(2, 'REF must be a ref printed by tree');
  const app = findApp(m[1]);
  const wins = windowsOf(app).filter(function (w) { return w.hash === m[2]; });
  const again = 'run tree again and use the new ref';
  if (!wins.length) throw new Fail(4, 'the window is closed, renamed or on another desktop (Space); ' + again);
  if (wins.length > 1) throw new Fail(4, 'two windows now have the same title, so the ref is ambiguous');
  let el = wins[0].el;
  let d = { chain: '' };
  m[3].split('.').forEach(function (i) {
    el = list(el, 'AXChildren')[Number(i)];
    if (!el) throw new Fail(4, 'the element is gone; ' + again);
    d = describe(el, d.chain);
  });
  if (hash(d.chain) !== m[4]) {
    throw new Fail(4, 'another element is in this place now (' + d.role + ' "' + clip(d.name) + '"); ' + again);
  }
  d.app = app;
  d.secret = isSecret(el, d.role, d.subrole);
  return d;
}
function noSecret(d) {
  if (d.secret) throw new Fail(5, 'this is a password field: Sonik neither reads nor fills it', { tell: 'Ask the person to type it.' });
}
function perform(el, action) {
  const e = $.AXUIElementPerformAction(el, $(action));
  if (e === -25204) {
    throw new Fail(1, 'no answer in time. The action may have worked and opened a dialog: look with tree before you repeat it.', { uncertain: true });
  }
  if (e !== 0) throw new Fail(e === -25206 ? 5 : 1, action + ': ' + axError(e));
}

function menuItems(node) {
  // A bar item or an item with a submenu holds one AXMenu, which holds the items.
  let kids = list(node, 'AXChildren');
  if (kids.length === 1 && text(kids[0], 'AXRole') === 'AXMenu') kids = list(kids[0], 'AXChildren');
  return kids.map(function (el) {
    const on = plain(el, 'AXEnabled');
    return { el: el, title: text(el, 'AXTitle'), enabled: on === null ? true : !!on };
  }).filter(function (i) { return i.title; });
}
function sameTitle(a, b) {
  function n(s) { return s.replace(/\.\.\./g, '…').replace(/\s+/g, ' ').trim().toLowerCase(); }
  return n(a) === n(b);
}

const VALUED = ['app', 'window', 'role', 'name', 'depth', 'limit', 'timeout', 'action'];
const OPTIONS = {
  check: [], apps: [], windows: ['app'], 'get-value': [], press: ['action'], 'set-value': [],
  tree: ['app', 'window', 'role', 'name', 'depth', 'limit', 'full', 'wake'],
  menu: ['app', 'list'], wait: ['app', 'window', 'role', 'name', 'gone', 'timeout']
};
function parse(cmd, args) {
  const o = { _: [] };
  for (let i = 0; i < args.length; i++) {
    const a = args[i];
    if (a === '--') { o._ = o._.concat(args.slice(i + 1)); break; }
    if (a.indexOf('--') !== 0) { o._.push(a); continue; }
    const k = a.slice(2);
    if (OPTIONS[cmd].indexOf(k) < 0) throw new Fail(2, cmd + ' has no option ' + a);
    if (VALUED.indexOf(k) < 0) { o[k] = true; continue; }
    if (i + 1 >= args.length) throw new Fail(2, a + ' needs a value');
    o[k] = args[++i];
  }
  const max = { 'get-value': 1, press: 1, 'set-value': 2, menu: 20 }[cmd] || 0;
  if (o._.length > max) throw new Fail(2, 'too many arguments for ' + cmd);
  return o;
}
function count(v, dflt, max, label) {
  if (v === undefined) return dflt;
  if (!/^\d+$/.test(v) || Number(v) < 1 || Number(v) > max) throw new Fail(2, '--' + label + ' must be 1 to ' + max);
  return Number(v);
}

const COMMANDS = {
  check: function () { needTrust(); return { accessibility: true }; },
  apps: function () {
    return { apps: running().filter(function (a) { return a.regular && BLOCKED.indexOf(a.bundle.toLowerCase()) < 0; })
      .map(function (a) { return { name: a.name, bundle: a.bundle, pid: a.pid, hidden: a.hidden }; }) };
  },
  windows: function (o) {
    needTrust();
    const app = findApp(o.app);
    return { app: app.name, pid: app.pid, windows: windowsOf(app).map(function (w) {
      return { title: w.title, subrole: w.subrole, minimized: !!plain(w.el, 'AXMinimized'), main: !!plain(w.el, 'AXMain') };
    }) };
  },
  tree: function (o) {
    const opts = { role: o.role, name: o.name, full: o.full, deadline: 25000,
      depth: count(o.depth, 14, 60, 'depth'), limit: count(o.limit, 200, 2000, 'limit') };
    needTrust();
    const app = findApp(o.app);
    if (o.wake) {
      const e = $.AXUIElementSetAttributeValue($.AXUIElementCreateApplication(app.pid), $('AXManualAccessibility'), $.NSNumber.numberWithBool(true));
      // Some versions answer that the attribute is missing although it worked.
      if (e !== 0 && e !== -25205) throw new Fail(5, '--wake works only with Electron programs: ' + axError(e));
      delay(1.5);
    }
    const win = pickWindow(app, o.window);
    const r = walk(app, win, opts);
    const res = { app: app.name, pid: app.pid, window: win.title, truncated: r.truncated };
    if (win.twin) res.note = 'two windows have the same title, so there are no refs: ask the person to close or rename one';
    res.elements = r.elements;
    return res;
  },
  'get-value': function (o) {
    needTrust();
    const d = resolve(o._[0]);
    noSecret(d);
    return { role: d.role, name: d.name, value: plain(d.el, 'AXValue') };
  },
  press: function (o) {
    const action = o.action || 'AXPress';
    if (ACTIONS.indexOf(action) < 0) throw new Fail(2, '--action must be one of ' + ACTIONS.join(', '));
    needTrust();
    const d = resolve(o._[0]);
    const tell = 'Ask the person to press "' + (clip(d.name) || d.role) + '" in ' + d.app.name + '.';
    if (OPENS_MENU.indexOf(d.role) >= 0) {
      throw new Fail(5, d.role + ' would open a menu on the screen; try the menu command or the scripting dictionary', { tell: tell });
    }
    if (plain(d.el, 'AXEnabled') === false || plain(d.el, 'AXEnabled') === 0) throw new Fail(5, 'the element is disabled');
    if (actionsOf(d.el).indexOf(action) < 0) throw new Fail(5, 'the element offers no ' + action, { tell: tell });
    perform(d.el, action);
    return { action: action, role: d.role, name: d.name };
  },
  'set-value': function (o) {
    if (o._.length !== 2) throw new Fail(2, 'set-value needs REF and VALUE');
    needTrust();
    const d = resolve(o._[0]);
    noSecret(d);
    const tell = 'Ask the person to fill "' + (clip(d.name) || d.role) + '" in ' + d.app.name + '.';
    const isNumber = NUMBER_ROLES.indexOf(d.role) >= 0;
    if (!isNumber && TEXT_ROLES.indexOf(d.role) < 0) throw new Fail(5, d.role + ' takes no typed value; try press', { tell: tell });
    if (isNumber && (o._[1].trim() === '' || !isFinite(Number(o._[1])))) throw new Fail(2, d.role + ' needs a number');
    if (plain(d.el, 'AXEnabled') === false || plain(d.el, 'AXEnabled') === 0) throw new Fail(5, 'the element is disabled');
    const v = isNumber ? $.NSNumber.numberWithDouble(Number(o._[1])) : $(o._[1]);
    const e = $.AXUIElementSetAttributeValue(d.el, $('AXValue'), v);
    if (e === -25204) throw new Fail(1, 'no answer in time: read the value before you repeat it', { uncertain: true });
    if (e !== 0) throw new Fail(5, 'the value cannot be set: ' + axError(e), { tell: tell });
    const now = plain(d.el, 'AXValue');
    const same = isNumber ? Math.abs(Number(now) - Number(o._[1])) < 1e-6 : now === o._[1];
    return { role: d.role, name: d.name, value: clip(now), exact: same };
  },
  menu: function (o) {
    if (!o.list && o._.length < 2) throw new Fail(2, 'menu needs a path of at least two titles, or --list');
    needTrust();
    const app = findApp(o.app);
    const bar = raw($.AXUIElementCreateApplication(app.pid), 'AXMenuBar');
    if (!bar) throw new Fail(4, app.name + ' has no menu bar that can be read');
    // The first menu is the Apple menu: shut down, log out, force quit.
    let items = menuItems(bar).slice(1);
    let item = null;
    o._.forEach(function (title, i) {
      const hits = items.filter(function (x) { return sameTitle(x.title, title); });
      if (hits.length !== 1) {
        throw new Fail(4, (hits.length ? 'several items are called ' : 'no menu item is called ') + title,
          { available: items.map(function (x) { return x.title; }) });
      }
      item = hits[0];
      items = menuItems(item.el);
      if (!item.enabled && i === o._.length - 1 && !o.list) throw new Fail(5, 'the menu item is disabled now: ' + item.title);
    });
    if (o.list) {
      return { app: app.name, path: o._, items: items.map(function (x) {
        return { title: x.title, enabled: x.enabled, submenu: list(x.el, 'AXChildren').length > 0 };
      }) };
    }
    if (items.length) {
      throw new Fail(2, item.title + ' is a submenu; add one of its items', { available: items.map(function (x) { return x.title; }) });
    }
    if (actionsOf(item.el).indexOf('AXPress') < 0) throw new Fail(5, 'the menu item offers no AXPress', { tell: 'Ask the person to choose ' + o._.join(' > ') + '.' });
    perform(item.el, 'AXPress');
    return { app: app.name, pressed: o._ };
  },
  wait: function (o) {
    const seconds = count(o.timeout, 10, 110, 'timeout');
    if (!o.window && !o.role && !o.name) throw new Fail(2, 'wait needs --window, --role or --name');
    if (!o.app) throw new Fail(2, '--app is required');
    needTrust();
    const end = started + seconds * 1000;
    for (;;) {
      let found = null;
      let unsure = false;
      let why = 'no such element';
      try {
        const app = findApp(o.app);
        const win = pickWindow(app, o.window);
        if (!o.role && !o.name) found = { window: win.title };
        else {
          const r = walk(app, win, { role: o.role, name: o.name, depth: 60, limit: 1, deadline: end - started });
          found = r.elements[0] || null;
          unsure = !found && r.truncated;
        }
      } catch (e) {
        if (!(e instanceof Fail) || !e.extra.missing) throw e;
        why = e.message;
      }
      if (o.gone ? !found && !unsure : found) return o.gone ? { gone: true, reason: why } : { found: found };
      if (Date.now() >= end) throw new Fail(6, 'still ' + (o.gone ? 'there' : 'not there') + ' after ' + seconds + ' s');
      delay(0.5);
    }
  }
};

function print(code, o) {
  // One list entry per line, so that long trees stay readable.
  const parts = Object.keys(o).map(function (k) {
    const v = o[k];
    const s = Array.isArray(v) && v.length && typeof v[0] === 'object'
      ? '[\n' + v.map(function (x) { return JSON.stringify(x); }).join(',\n') + '\n]' : JSON.stringify(v);
    return JSON.stringify(k) + ':' + s;
  });
  return code + '\n{' + parts.join(',') + '}';
}
function run(argv) {
  try {
    const cmd = argv[0];
    return print(0, Object.assign({ ok: true }, COMMANDS[cmd](parse(cmd, argv.slice(1)))));
  } catch (e) {
    if (!(e instanceof Fail)) return print(1, { ok: false, error: String(e) });
    delete e.extra.missing;
    return print(e.code, Object.assign({ ok: false, error: e.message }, e.extra));
  }
}
JXA
}

out="$(run_jxa "$@")" || { echo "error: osascript failed" >&2; exit 1; }
code="${out%%$'\n'*}"
[[ "$code" =~ ^[0-6]$ ]] || { printf 'error: unexpected answer: %s\n' "$out" >&2; exit 1; }
printf '%s\n' "${out#*$'\n'}"
exit "$code"
