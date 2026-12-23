# PowerPoint

## macOS (AppleScript)

The Mac dictionary is much weaker than COM. Text, slides and pictures are scriptable. There is no chart class in the dictionary; a `shape table` class exists, but creating one is unconfirmed (check first).

Read every text:

```applescript
tell application "Microsoft PowerPoint"
  set out to {}
  set p to active presentation
  repeat with i from 1 to count of slides of p
    repeat with j from 1 to count of shapes of slide i of p
      set sh to shape j of slide i of p
      if has text frame of sh then set end of out to {i, j, content of text range of text frame of sh}
    end repeat
  end repeat
  return {name of p, saved of p, out}
end tell
```

New slide, text, picture:

```applescript
on run argv
  tell application "Microsoft PowerPoint"
    set p to active presentation
    set s to make new slide at end of p with properties {layout:slide layout text slide}
    set content of text range of text frame of shape 1 of s to item 1 of argv
    set content of text range of text frame of shape 2 of s to item 2 of argv
    make new picture at s with properties {file name:(item 3 of argv), link to file:false, save with document:true, left position:400, top:120, width:300, height:200}
  end tell
end run
```

PDF (check that the file appeared; the sandbox can block the path. Then try a path inside `~/Library/Containers/com.microsoft.Powerpoint/Data/` (check first), or do File > Export yourself with the `screen_*` tools, and only without them ask the person):

```applescript
on run argv
  tell application "Microsoft PowerPoint" to save active presentation in (POSIX file (item 1 of argv)) as save as PDF
end run
```

Replace on the Mac: rewrite the `content` of the shapes that match. Mixed formatting inside that shape is lost.

When the deck needs a table or a chart on the Mac: use an image of the chart, or the `screen_*` tools during live control.

## Windows (COM)

PowerPoint runs as one instance: `New-Object` gives the running one. Call `Quit()` only if `Presentations.Count` was 0 before your work.

```powershell
$pp = [Runtime.InteropServices.Marshal]::GetActiveObject('PowerPoint.Application')  # powershell.exe
$p = $pp.ActivePresentation
foreach ($s in $p.Slides) { foreach ($sh in $s.Shapes) {
  if ($sh.HasTextFrame) { "$($s.SlideIndex) $($sh.Name): $($sh.TextFrame.TextRange.Text)" } } }

$s = $p.Slides.Add($p.Slides.Count + 1, 2)          # 2 = title and text
$s.Shapes.Placeholders.Item(1).TextFrame.TextRange.Text = $title
$s.Shapes.Placeholders.Item(2).TextFrame.TextRange.Text = ($lines -join "`r")
[void]$s.Shapes.AddPicture($image, 0, -1, 400, 120, 300, 200)   # embed, not link

$t = $s.Shapes.AddTable(3, 2, 40, 300, 320, 100).Table
$t.Cell(1,1).Shape.TextFrame.TextRange.Text = 'Item'

$c = $s.Shapes.AddChart2(-1, 51, 40, 120, 340, 220).Chart    # Office 2013 or later
$c.ChartData.Activate()                                      # needed before .Workbook
$book = $c.ChartData.Workbook                                # fill its first sheet, then $book.Close()

# Replace changes one occurrence per call
$tr = $sh.TextFrame.TextRange
$hit = $tr.Replace($old, $new)
while ($hit) { $hit = $tr.Replace($old, $new, $hit.Start + $hit.Length - 1) }

$p.SaveCopyAs($pdf, 32)     # 32 = PDF; the presentation keeps its name
$p.SaveCopyAs($copy)
```

A closed file: `$pp.AutomationSecurity = 3`, then `$p = $pp.Presentations.Open($copy, 0, 0, 0)` (last 0 = no window). Put `AutomationSecurity` back to its old value afterwards, because the instance is shared with the person.
