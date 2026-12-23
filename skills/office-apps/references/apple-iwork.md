# Pages, Numbers, Keynote (macOS)

All three save by themselves. Copy the file (`cp -R`) before the first change. Open a file behind the person's windows with `open -g -a Pages "<file>"`. `export` writes a new file and leaves the document as it is.

Numbers terms here come from published scripts, not from a dictionary listing: check first (`sdef "/Applications/Numbers.app"`).

Names differ between versions (Keynote slide layouts most of all): `sdef "/Applications/Keynote.app"` shows the ones installed here.

## Common

```applescript
tell application "Pages"   -- or "Numbers", "Keynote"
  set out to {}
  repeat with d in documents
    set end of out to {name of d, modified of d}
  end repeat
  return out
end tell
```

```applescript
on run argv
  set f to POSIX file (item 1 of argv)
  tell application "Pages" to export front document to f as PDF
end run
```

Other export formats: `Microsoft Word`, `Microsoft Excel`, `Microsoft PowerPoint`, `CSV` (Numbers).

## Pages

```applescript
tell application "Pages"
  tell front document
    set t to body text
    set font of paragraph 1 of body text to "Helvetica-Bold"
    set size of paragraph 1 of body text to 24
    make new table with properties {row count:3, column count:2}
    set value of cell "A1" of table 1 to "Item"
    make new image with properties {file:POSIX file "/full/path/image.png"}
  end tell
end tell
```

- No named paragraph styles by script: set font, size and color yourself.
- No find and replace command: change only the paragraphs or words that match (`set word 3 of body text to "new"`). Never rewrite the whole `body text` of a formatted document.
- A page-layout document has no body text: work with its `text item`s.
- No chart command.

## Numbers

```applescript
tell application "Numbers"
  tell table 1 of sheet 1 of front document
    set value of cell "A1" to "Sales"
    set value of cell "A2" to 120
    set value of cell "A3" to "=SUM(A2:A2)"
    return {value of every cell of column 1, formula of cell "A3", row count, column count}
  end tell
end tell
```

- Grow a table first (`set row count to 20`) before writing past its end.
- A sheet can hold several tables; list `name of every table of sheet 1` before writing.
- No chart command and no find and replace command is known: check first.

## Keynote

```applescript
on run argv
  tell application "Keynote"
    tell front document
      set s to make new slide at end of slides
      set object text of default title item of s to item 1 of argv
      set object text of default body item of s to item 2 of argv
      set presenter notes of s to item 3 of argv
      tell s to make new image with properties {file:POSIX file (item 4 of argv)}
    end tell
  end tell
end run
```

Read texts with `object text of every text item of slide 1`. A chart:

```applescript
tell application "Keynote"
  tell slide 1 of front document
    add chart row names {"2025"} column names {"Q1", "Q2"} data {{10, 20}} type vertical_bar_2d group by chart row
  end tell
end tell
```

A layout is chosen at `make` time with `base layout` (older versions: `base slide` with a master slide); layout names are localised.
