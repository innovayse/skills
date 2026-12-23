# Menu commands

`run("command", items)` for what has no direct call. Useful ones: `group`, `ungroup`, `makeMask`, `releaseMask`, `compoundPath`, `noCompoundPath`, `expandStyle` (makes effects real shapes), `outline` (text to outlines), `OffsetPath v22` (outlines strokes), `join`, `lock`, `unlockAll`, `hide`, `showAll`, `selectall`, `deselectall`, `Find Fill Color menu item`, `Find Stroke Color menu item`, `Find Text Object menu item`, `Path Blend Make`, `Path Blend Expand`, `Fit Artboard to artwork bounds`, `fitall`, `undo`.

Commands whose name ends with "..." in the menu open a dialog and stop the script: use a helper or a direct call instead.

## When a command does nothing

- It needs a selection: pass the items to `run`.
- A selected item is locked, hidden or on a locked layer: check `item.locked`, `item.hidden`, `item.layer.locked`.
- The name is not known to this version. Look for a direct call in `references/tools.md`, or make the result from paths.
