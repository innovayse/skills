# Word

## macOS (AppleScript)

Read what is open:

```applescript
tell application "Microsoft Word"
  set d to active document
  return {name of d, posix full name of d, saved of d, content of text object of d}
end tell
```

`full name` is an HFS path (`Disk:folder:file`); use `posix full name`.

Append a paragraph and give it a built-in style (`style heading1`, `style heading2`, `style normal`):

```applescript
on run argv
  tell application "Microsoft Word"
    set d to active document
    insert text return & (item 1 of argv) at end of text object of d
    set style of (text object of paragraph (count of paragraphs of d) of d) to style heading1
  end tell
end run
```

Find and replace in the body (headers, footers and text boxes are separate ranges):

```applescript
on run argv
  tell application "Microsoft Word"
    set f to find object of text object of active document
    execute find f find text (item 1 of argv) replace with (item 2 of argv) replace replace all
  end tell
end run
```

Table and picture:

```applescript
tell application "Microsoft Word"
  set d to active document
  insert text return at end of text object of d
  set r to text object of paragraph (count of paragraphs of d) of d
  set t to make new table at d with properties {text object:r, number of rows:3, number of columns:2}
  set content of text object of (get cell from table t row 1 column 1) to "Item"
  make new inline picture at end of text object of d with properties {file name:"/full/path/image.png", link to file:false, save with document:true}
end tell
```

PDF (the document keeps its name):

```applescript
on run argv
  tell application "Microsoft Word" to save as active document file name (item 1 of argv) file format format PDF
end run
```

Word on the Mac is sandboxed: it may show a "grant access" window for a path it has not seen. The person answers it. Some versions want an HFS path (`(POSIX file p) as text`) instead of a POSIX one.

## Windows (COM)

```powershell
$word = [Runtime.InteropServices.Marshal]::GetActiveObject('Word.Application')  # powershell.exe
$doc  = $word.ActiveDocument
$doc.Name; $doc.FullName; $doc.Saved
$doc.Content.Text

# append with a built-in style: -1 Normal, -2 Heading 1, -3 Heading 2 (any language)
$doc.Content.InsertParagraphAfter()
$p = $doc.Paragraphs.Last.Range
$p.InsertBefore($text)
$p.Style = -2

# find and replace all (Wrap 0 = stop, Replace 2 = all; find text at most 255 characters)
[void]$doc.Content.Find.Execute($old, $false, $false, $false, $false, $false, $true, 0, $false, $new, 2)

# table and picture, each in a new last paragraph
$doc.Content.InsertParagraphAfter()
$t = $doc.Tables.Add($doc.Paragraphs.Last.Range, 3, 2)
$t.Borders.Enable = 1
$t.Cell(1,1).Range.Text = 'Item'
$doc.Content.InsertParagraphAfter()
[void]$doc.InlineShapes.AddPicture($image, $false, $true, $doc.Paragraphs.Last.Range)

$doc.ExportAsFixedFormat($pdf, 17)   # 17 = PDF
```

A closed file, on a copy:

```powershell
$word = New-Object -ComObject Word.Application   # a new hidden instance
$word.AutomationSecurity = 3                     # macros disabled
$doc = $word.Documents.Open($copy)
# ... changes ...
$doc.Save(); $doc.Close(); $word.Quit()          # only because this script started it
```

## Differences
- There is no `SaveCopyAs` in Word. `save as` / `SaveAs2` to a .docx turns the open document into the new file, so copy the file on disk instead.
- Mac uses named constants and `text object`; Windows uses numbers and `Range`.
