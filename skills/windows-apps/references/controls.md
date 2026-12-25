# What can be operated in the background

`actions` in the output of `tree` is the answer for one element. This page explains it and gives the way out when an action is missing.

## Programs with their own automation support

WPF, WinUI and other modern Windows programs, Chromium and Electron programs, newer Qt programs, File Explorer. The program performs the action inside itself, so the mouse, the keyboard and the foreground are not used. Available: everything the element offers as a pattern (`Invoke`, `Value`, `RangeValue`, `Toggle`, `SelectionItem`, `ExpandCollapse`, `Scroll`, `ScrollItem`).

A program may still open a new window or raise itself in answer to an action. The script cannot prevent that; it reports `foregroundChanged`.

## Classic Win32 and Windows Forms controls

For these the UI Automation library acts from outside, and for many controls it takes the foreground, clicks with the real mouse or sends keys. The script does not use those ways. What remains works by plain window messages:

| Control | Works | Refused |
|---|---|---|
| Push button | `invoke` | |
| Check box, radio button | `toggle`, `select` | |
| Text box, rich text box | `set-value`, `get-value`, `scroll` | |
| Combo box with a text field | `set-value`, `get-value` | `expand`, choosing from the list |
| List, list view | `select`, `scroll` | `invoke` (double click), ticking boxes in the list, renaming |
| Tree view | `select`, `expand`, `scroll` | `invoke` |
| Tabs | `select` | |
| Menu bar, context menu, toolbar, link label, slider, spin box | reading | everything else |
| Controls a program drew itself | reading, often incomplete | everything else |

The older accessibility interface (LegacyIAccessible, MSAA) is not a way out: its default action also takes the focus or uses the mouse for many controls.

## When an action is missing

1. Look for another element with the same effect: a button in the window instead of the menu, "OK" instead of a double click.
2. Do it without the window: open the file with the program's command line, change its settings file, use its scripting interface. The same rules about asking apply.
3. Otherwise tell the person the exact words to press, in the language of the program, and `wait` for the result.

## When the tree is empty or poor

- The window is minimized: some Store apps are suspended then. Ask the person to open it; do not restore it yourself.
- Chromium and Electron programs build the tree on the first request: run `tree` again after two seconds. If it stays empty, the program has to be started with `--force-renderer-accessibility`; ask before you restart it.
- Long lists hold only the visible rows: use the program's filter or search field, or scroll the list, then run `tree` again.
- Grids in component suites (DevExpress, Telerik, Infragistics and similar) often show the rows but not the cells of an edit grid: a row can be added with the window's own button, but its cells can be neither read nor filled from here, and screen captures may show them black. Fill the other fields. For the cells use the program's import of a file it exported itself; or the `screen_*` tools, as "Tables" in SKILL.md says; or give the person the exact values.
- While a cell of such a grid is being edited, its editor often does exist: `focused` finds it and names the column, from the program or, when `columnFrom` is `header position`, from the header above it. With `known: false` only the grid as a whole has the focus.
- Some buttons exist twice: a disabled copy in the ribbon and an enabled one in the toolbar of the open tab or pane. Take the enabled one under the pane you work in.
- Games, remote desktops, virtual machines and drawing areas are one picture without elements. Say that they cannot be operated this way.
- `limited` window or exit code 5: the program runs as administrator. The person does that part.
