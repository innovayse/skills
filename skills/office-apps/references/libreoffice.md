# LibreOffice (Linux, also Mac and Windows)

The program is `soffice` (or `libreoffice`); on a Mac `/Applications/LibreOffice.app/Contents/MacOS/soffice`; on Windows `program\soffice.exe` in its folder. A separate profile keeps your run apart from the person's open LibreOffice:

```bash
work=$(mktemp -d)
soffice -env:UserInstallation="file://$work/profile" --headless --convert-to pdf --outdir "$work/out" "$file"
```

`--convert-to` also takes `docx`, `xlsx`, `pptx`, `odt`, `csv`. Use an empty `--outdir`, so no file of the same name can be replaced. `csv` takes one sheet of a spreadsheet.

## Editing with Python-UNO

A window the person already has open is normally not reachable (it listens on no pipe): edit a copy, or use the `screen_*` tools during live control.

Start a private instance, then connect. Python needs the `uno` module: Linux package `python3-uno`; Mac and Windows bring their own Python inside LibreOffice.

```bash
soffice -env:UserInstallation="file://$work/profile" --headless --accept="pipe,name=sonik;urp;" &
pid=$!   # stop this process id when done, no other
```

```python
import time, uno
from com.sun.star.beans import PropertyValue

def prop(name, value):
    p = PropertyValue(); p.Name, p.Value = name, value
    return p

local = uno.getComponentContext()
resolver = local.ServiceManager.createInstanceWithContext("com.sun.star.bridge.UnoUrlResolver", local)
for attempt in range(30):
    try:
        ctx = resolver.resolve("uno:pipe,name=sonik;urp;StarOffice.ComponentContext")
        break
    except Exception:
        time.sleep(1)
desktop = ctx.ServiceManager.createInstanceWithContext("com.sun.star.frame.Desktop", ctx)
doc = desktop.loadComponentFromURL(uno.systemPathToFileUrl(path), "_blank", 0,
      (prop("Hidden", True), prop("MacroExecutionMode", 0)))   # 0 = never run macros
```

Writer:

```python
text = doc.Text
cur = text.createTextCursor(); cur.gotoEnd(False)
text.insertControlCharacter(cur, 0, False)          # new paragraph
cur.setPropertyValue("ParaStyleName", "Heading 1")  # internal English name
text.insertString(cur, "Summary", False)

r = doc.createReplaceDescriptor(); r.SearchString, r.ReplaceString = "old", "new"
doc.replaceAll(r)

table = doc.createInstance("com.sun.star.text.TextTable"); table.initialize(3, 2)
cur.gotoEnd(False); text.insertTextContent(cur, table, False)
table.getCellByName("A1").setString("Item")
```

Calc:

```python
sheet = doc.Sheets.getByIndex(0)
sheet.getCellRangeByName("A1:B2").setDataArray((("Month", "Sales"), ("Jan", 120)))
sheet.getCellRangeByName("B3").setFormula("=SUM(B2:B2)")

from com.sun.star.awt import Rectangle
area = sheet.getCellRangeByName("A1:B2").getRangeAddress()
sheet.Charts.addNewByName("sales", Rectangle(8000, 500, 12000, 8000), (area,), True, True)  # 1/100 mm
```

Impress:

```python
pages = doc.DrawPages
page = pages.insertNewByIndex(pages.Count - 1)
page.Layout = 1                      # title and content
page.getByIndex(0).setString("Title")
page.getByIndex(1).setString("First point\nSecond point")
```

Image (Impress or Draw; in Writer use `com.sun.star.text.TextGraphicObject` and insert it as text content):

```python
from com.sun.star.awt import Point, Size
gp = ctx.ServiceManager.createInstanceWithContext("com.sun.star.graphic.GraphicProvider", ctx)
shape = doc.createInstance("com.sun.star.drawing.GraphicObjectShape")
shape.Graphic = gp.queryGraphic((prop("URL", uno.systemPathToFileUrl(image)),))
page.add(shape); shape.Position, shape.Size = Point(2000, 4000), Size(10000, 7000)
```

PDF and save under a new name:

```python
doc.storeToURL(uno.systemPathToFileUrl(pdf), (prop("FilterName", "writer_pdf_Export"),))  # calc_pdf_Export, impress_pdf_Export
doc.storeToURL(uno.systemPathToFileUrl(copy), ())   # same format family as the source
doc.close(True)
```
