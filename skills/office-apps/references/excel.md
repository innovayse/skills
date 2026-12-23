# Excel

## macOS (AppleScript)

```applescript
tell application "Microsoft Excel"
  set wb to active workbook
  set ws to active sheet
  return {name of wb, full name of wb, saved of wb, name of ws, get address (used range of ws), value of used range of ws}
end tell
```

Values, formulas, format, replace:

```applescript
tell application "Microsoft Excel"
  tell active sheet
    set value of range "A1:B3" to {{"Month", "Sales"}, {"Jan", 120}, {"Feb", 150}}
    set formula of range "B4" to "=SUM(B2:B3)"
    set bold of font object of range "A1:B1" to true
    set number format of range "B2:B4" to "#,##0"
    replace (range "A1:A100") what "Jan" replacement "January"
  end tell
end tell
```

Chart (also `bar clustered`, `line`, `pie`):

```applescript
tell application "Microsoft Excel"
  tell active sheet
    set co to make new chart object at end with properties {left position:300, top:20, width:400, height:250}
    set ch to chart of co
    set chart type of ch to column clustered
    set source data ch source (range "A1:B3")
  end tell
end tell
```

PDF of the active sheet:

```applescript
on run argv
  tell application "Microsoft Excel" to save as active sheet filename (item 1 of argv) file format PDF file format
end run
```

Excel on the Mac is sandboxed: it may ask the person to grant access to a path, or fail with a parameter error (-50) or leave no file. Then export into `~/Library/Containers/com.microsoft.Excel/Data/` and copy the PDF to where it belongs.

## Windows (COM)

```powershell
$xl = [Runtime.InteropServices.Marshal]::GetActiveObject('Excel.Application')  # powershell.exe
$wb = $xl.ActiveWorkbook; $ws = $wb.ActiveSheet
$wb.Name; $wb.FullName; $wb.Saved; $ws.UsedRange.Address()
$ws.Range('B2').Value2; $ws.Range('B2').Formula

# write a block in one call
$data = New-Object 'object[,]' 2,2
$data[0,0] = 'Month'; $data[0,1] = 'Sales'; $data[1,0] = 'Jan'; $data[1,1] = 120
$ws.Range('A1:B2').Value2 = $data
$ws.Range('B3').Formula = '=SUM(B2:B2)'     # English names and commas
$ws.Range('A1:B1').Font.Bold = $true
[void]$ws.Range('A:A').Replace('Jan', 'January', 2)   # 2 = part of a cell

# table with a header row
[void]$ws.ListObjects.Add(1, $ws.Range('A1:B2'), [Type]::Missing, 1)

# chart: 51 clustered column, 4 line, 5 pie
$co = $ws.ChartObjects().Add(300, 20, 400, 250)
$co.Chart.SetSourceData($ws.Range('A1:B2'))
$co.Chart.ChartType = 51
[void]$co.Chart.Export($png)

$wb.ExportAsFixedFormat(0, $pdf)   # 0 = PDF; also on a sheet or a range
$wb.SaveCopyAs($copy)              # the open workbook is not renamed or saved
```

A closed file: work on a copy with `$xl = New-Object -ComObject Excel.Application`, `$xl.AutomationSecurity = 3`, `$xl.Workbooks.Open($copy, 0)` (0 = do not update links), then `Save`, `Close`, `Quit`.

## Notes
- While the person is editing a cell, Excel rejects calls. Say so and wait; do not send keys.
- Changes made by script usually clear the undo history. Keep the copy.
- A value that starts with `=`, `+`, `-` or `@` from untrusted data must be written as text: set the cell's number format to `@` first.
- Read `Value2` for raw values; dates are serial numbers.
