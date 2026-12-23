# Text

## Styles

```js
var t = doc().textFrames.getByName("title"), a = t.textRange.characterAttributes;
a.textFont = font("Montserrat Bold");
a.size = 64; a.tracking = -10;
a.autoLeading = false; a.leading = 68;
t.textRange.paragraphAttributes.justification = Justification.CENTER;
t.words[1].characterAttributes.fillColor = rgb("#FF8C00");
```

## Languages

- A font without the letters shows boxes or falls back. For Armenian use a font that has them, e.g. `fonts("armen")`, `fonts("noto")`, `fonts("mshtakan")`, `fonts("arial unicode")`; for Cyrillic most families do. Look at the picture before you go on.
- Write the letters themselves in the script, not codes. Quotes of the language: Armenian and Russian use « ».
- Armenian and Russian words are longer than English ones: measure with `box(t).width` and make the size fit.

## Fit into a width

```js
var t = doc().textFrames.getByName("title"), max = 880, w = box(t).width;
if (w > max) { t.textRange.characterAttributes.size *= max / w; }
```

## In a box and on a path

```js
var area = doc().textFrames.areaText(doc().pathItems.rectangle(600, 100, 400, 200));
area.contents = "Longer text that wraps by itself.";

var arc = doc().pathItems.ellipse(800, 300, 400, 400);
var onPath = doc().textFrames.pathText(arc);
onPath.contents = "TEXT ON A CIRCLE";
onPath.textRange.characterAttributes.size = 28;
```

The path becomes part of the text, so use a copy of a shape you still need. For an open arc draw a path with two points and handles. Text on a full circle starts at the path's first point: turn the text frame with `rotate` until it sits right.

Text that does not fit its box is hidden without a warning: compare `area.lines` with what you wrote, or make the box larger and look at the picture.

## Outlines

`t.createOutline()` turns letters into shapes and removes the text. Keep `t.duplicate()` hidden on a layer named `Editable text` when the person may change the words.
