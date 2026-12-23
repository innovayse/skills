# Every tool of the panel, as a script

`d` is `doc()`; new items go to the active layer.

| In Illustrator | In a script |
|---|---|
| Rectangle, rounded rectangle | `d.pathItems.rectangle(top, left, w, h)`, `d.pathItems.roundedRectangle(top, left, w, h, rx, ry)` |
| Ellipse, polygon, star | `d.pathItems.ellipse(top, left, w, h)`, `.polygon(cx, cy, r, sides)`, `.star(cx, cy, r, innerR, points)` |
| Line, pencil, simple path | `var p = d.pathItems.add(); p.setEntirePath([[x, y], [x, y]]); p.closed = false;` |
| Pen with curves | `var q = p.pathPoints.add(); q.anchor = [x, y]; q.leftDirection = [x, y]; q.rightDirection = [x, y]; q.pointType = PointType.SMOOTH;` |
| Selection | `d.selection = [a, b]`, `d.selection = null` |
| Direct selection | change `p.pathPoints[i].anchor`, `.leftDirection`, `.rightDirection` (move the handles with the anchor) |
| Move, scale, rotate | `item.translate(dx, dy)`, `item.resize(xPercent, yPercent)`, `item.rotate(degrees)`; about the centre |
| Exact size | `item.width = w; item.height = h;` or `item.resize(100 * w / box(item).width, 100 * w / box(item).width)` to keep the shape |
| Reflect | `item.resize(-100, 100)` across, `item.resize(100, -100)` upside down |
| Shear, free transform | `item.transform(app.concatenateMatrix(app.getIdentityMatrix(), m))` with `m.mValueC` set for the slant |
| Type | `text(...)`; in a box: `d.textFrames.areaText(rectanglePath)`; on a path: `d.textFrames.pathText(path)` |
| Character, paragraph | `t.textRange.characterAttributes`: `size, textFont, tracking, leading` (with `autoLeading = false`), `baselineShift, horizontalScale`; `t.textRange.paragraphAttributes.justification`; one part of a text: `t.characters[i]`, `t.words[i]`, `t.paragraphs[i]` |
| Eyedropper | `fill(b, a.fillColor)`; read `strokeColor`, `strokeWidth`, `opacity` too |
| Stroke panel | `strokeWidth, strokeCap = StrokeCap.ROUNDENDCAP, strokeJoin = StrokeJoin.ROUNDENDJOIN, strokeDashes = [8, 4]` |
| Transparency | `item.opacity = 60; item.blendingMode = BlendModes.MULTIPLY` |
| Gradient | `fill(item, gradient(...))`; turn it with `item.rotate(90, false, false, true, false, Transformation.CENTER)` |
| Swatches | `var s = d.swatches.add(); s.name = "Brand"; s.color = rgb("#FF8C00")`; `d.swatches.getByName("Brand").color` |
| Graphic styles, brushes, symbols | `d.graphicStyles.getByName(n).applyTo(item)`, `d.brushes.getByName(n).applyTo(item)`, `d.symbolItems.add(d.symbols.getByName(n))` |
| Layers | `d.layers.add()`, `layer.name`, `layer.locked`, `layer.visible`, `item.move(layer, ElementPlacement.PLACEATBEGINNING)` |
| Arrange | `item.zOrder(ZOrderMethod.BRINGTOFRONT)` (SENDTOBACK, BRINGFORWARD, SENDBACKWARD) |
| Group, ungroup | `group([a, b])`, `run("ungroup", g)` |
| Pathfinder, shape builder, eraser | `pathfinder(...)`; an eraser is a shape subtracted from another |
| Clipping mask | `mask(shape, [art])`; take it off with `run("releaseMask", g)` |
| Compound path | `run("compoundPath", [a, b])`, `run("noCompoundPath", item)` |
| Artboards | `d.artboards.add([left, top, right, bottom])`, `d.artboards.setActiveArtboardIndex(i)`, `d.artboards[i].name`, `d.fitArtboardToSelectedArt(i)` |
| Guides | `path.guides = true` |
| Place an image | `var im = d.placedItems.add(); im.file = new File("/full/path.png"); im.embed();` set position and size before `embed()` |
| Image trace | `var tr = im.trace(); app.redraw(); tr.tracing.expandTracing()` |
| Text to outlines | `t.createOutline()`; keep an editable copy, hidden, when the person may change the text |
| Repeat, blend | `item.duplicate()` in a loop with `translate` or `rotate`; for a circle, turn about a point: move, rotate, move back |

## Points of a path

```js
var p = doc().pathItems.getByName("wave");
for (var i = 0; i < p.pathPoints.length; i++) {
  var q = p.pathPoints[i];
  q.anchor = [q.anchor[0], q.anchor[1] + 10];
  q.leftDirection = [q.leftDirection[0], q.leftDirection[1] + 10];
  q.rightDirection = [q.rightDirection[0], q.rightDirection[1] + 10];
}
```

A smooth point has its handles on one line through the anchor. A handle a third of the distance to the next anchor gives an even curve; a quarter circle needs 0.5523 of the radius.

## Copies around a circle

```js
var one = doc().pageItems.getByName("petal"), n = 8, cx = 500, cy = 500, r = 200, all = [], c, a, b;
for (var i = 0; i < n; i++) {
  c = one.duplicate(); a = i * 2 * Math.PI / n;
  c.rotate(-i * 360 / n);
  b = box(c);
  c.translate(cx + r * Math.sin(a) - b.cx, cy + r * Math.cos(a) - b.cy);
  all.push(c);
}
group(all, "flower");
```
