# Colour, print and export

## Colour

- Screen work is RGB, print is CMYK; it is chosen with the document: `newDoc(w, h, "cmyk")`.
- Keep to one main colour, one accent and neutrals. Text needs a contrast of 4.5 to 1 with what is behind it, large headings 3 to 1.
- Brand colours go into swatches, so the person can change them in one place:

```js
var s = doc().swatches.add(); s.name = "Brand orange"; s.color = rgb("#FF8C00");
fill(item, doc().swatches.getByName("Brand orange").color);
```

## Change a colour everywhere

```js
var from = [255, 140, 0], to = rgb("#0066FF"), n = 0, d = doc();
function same(c) { return c.typename === "RGBColor" && Math.abs(c.red - from[0]) < 1 && Math.abs(c.green - from[1]) < 1 && Math.abs(c.blue - from[2]) < 1; }
for (var i = 0; i < d.pathItems.length; i++) {
  if (d.pathItems[i].filled && same(d.pathItems[i].fillColor)) { d.pathItems[i].fillColor = to; n++; }
  if (d.pathItems[i].stroked && same(d.pathItems[i].strokeColor)) { d.pathItems[i].strokeColor = to; n++; }
}
for (var k = 0; k < d.textFrames.length; k++) {
  var a = d.textFrames[k].textRange.characterAttributes;
  if (same(a.fillColor)) { a.fillColor = to; n++; }
}
n + " places changed"
```

## Before print

- CMYK, 3 mm (8.5 pt) bleed on every side, nothing important within 3 mm of the edge.
- Images at 300 dpi or more at their printed size, embedded.
- Small black text is `cmyk(0, 0, 0, 100)`, never a mix of four colours. Total ink under 300 percent.
- Text outlined, or the PDF saved with its fonts.
- Bleed: `doc()` made by a script has none, so make the artwork 8.5 pt larger on every side and tell the printer, or let the person set it in Document Setup.

## Export

| For | How |
|---|---|
| Web, social | `exportPNG(path, 100)`; 200 for sharp screens |
| Photo-heavy poster | `exportJPG(path, 100)` |
| Logo, icon | `exportSVG(path)` and PNG at 1024, 512, 192 and 32 px |
| Print | `savePDF(path)`; the open document is that PDF from then on |

The scale in percent for a wanted width: `100 * width / box(artboard()).width`. Every artboard to its own file:

```js
var d = doc(), out = [];
for (var i = 0; i < d.artboards.length; i++) {
  d.artboards.setActiveArtboardIndex(i);
  out.push(exportPNG("~/Desktop/" + d.artboards[i].name.replace(/[^A-Za-z0-9_-]+/g, "-") + ".png", 200));
}
out
```
