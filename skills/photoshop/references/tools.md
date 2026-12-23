# Tasks and their script calls

Nothing here was run against a live Photoshop: the calls follow the scripting reference and widely published script-listener code. After each, check with `layers()` and a preview. `d = doc()`, `l = d.activeLayer`.

`cid = charIDToTypeID`, `sid = stringIDToTypeID` in the snippets: define them first with `var cid = charIDToTypeID, sid = stringIDToTypeID;`.

## Size and geometry
- Crop `crop(l, t, r, b)`; image size `resizeImage(1920, null)`.
- Canvas size: `d.resizeCanvas(UnitValue(1200, "px"), UnitValue(1200, "px"), AnchorPosition.MIDDLECENTER)`.
- Rotate or flip the image: `d.rotateCanvas(90)`, `d.flipCanvas(Direction.HORIZONTAL)`.
- Layer: `l.resize(50, 50, AnchorPosition.MIDDLECENTER)`, `l.rotate(15)`, `l.translate(dx, dy)`.
- Trim empty edges: `d.trim(TrimType.TRANSPARENT)`.

## Layers
- Duplicate `l.duplicate()`; group `var g = d.layerSets.add(); l.move(g, ElementPlacement.INSIDE)` (for a picture or text layer; moving a group this way can fail).
- `l.opacity = 60`, `l.blendMode = BlendMode.MULTIPLY`, `l.visible = false`, `l.name = "sky"`.
- Clipping mask: `l.grouped = true`. Rasterize: `l.rasterize(RasterizeType.ENTIRELAYER)`.

## Tone, colour and filters (these change pixels: duplicate the layer first)
- Levels `l.adjustLevels(10, 245, 1.1, 0, 255)`; curves `l.adjustCurves([[0, 0], [64, 56], [192, 204], [255, 255]])`.
- `l.adjustBrightnessContrast(10, 15)`, `l.autoLevels()`, `l.autoContrast()`, `l.desaturate()`.
- `l.applyGaussianBlur(4)`, `l.applyUnSharpMask(80, 1.2, 2)`.

## Adjustment layers (the pixels stay as they were)
Check first: recorded-script code, not in the scripting reference. If it fails, use a pixel call on a duplicate layer. A levels layer with default values, then its values:

```js
var cid = charIDToTypeID, sid = stringIDToTypeID;
var make = new ActionDescriptor(), ref = new ActionReference(), layer = new ActionDescriptor(), type = new ActionDescriptor();
ref.putClass(cid("AdjL")); make.putReference(cid("null"), ref);
type.putEnumerated(sid("presetKind"), sid("presetKindType"), sid("presetKindDefault"));
layer.putObject(cid("Type"), cid("Lvls"), type);
make.putObject(cid("Usng"), cid("AdjL"), layer);
executeAction(cid("Mk  "), make, DialogModes.NO);

var set = new ActionDescriptor(), at = new ActionReference(), levels = new ActionDescriptor();
var list = new ActionList(), one = new ActionDescriptor(), channel = new ActionReference(), input = new ActionList();
at.putEnumerated(cid("AdjL"), cid("Ordn"), cid("Trgt")); set.putReference(cid("null"), at);
levels.putEnumerated(sid("presetKind"), sid("presetKindType"), sid("presetKindCustom"));
channel.putEnumerated(cid("Chnl"), cid("Chnl"), cid("Cmps")); one.putReference(cid("Chnl"), channel);
input.putInteger(10); input.putInteger(245); one.putList(cid("Inpt"), input); one.putDouble(cid("Gmm "), 1.1);
list.putObject(cid("LvlA"), one); levels.putList(cid("Adjs"), list);
set.putObject(cid("T   "), cid("Lvls"), levels);
executeAction(cid("setd"), set, DialogModes.NO);
```

The same `make` step with `Crvs` (curves) or `HStr` (hue and saturation) in place of `Lvls` adds those layers. Do not guess the value keys of other adjustments; use a pixel call on a duplicate instead.

## Selections and masks
- `d.selection.select([[x1, y1], [x2, y1], [x2, y2], [x1, y2]])`, `selectAll()`, `invert()`, `feather(2)`, `expand(3)`, `contract(3)`, `deselect()`.
- Subject `selectSubject()`; mask from the selection `maskFromSelection()`; cut out `removeBackground()`.
- Delete the mask of the active layer: `var r = new ActionReference(), x = new ActionDescriptor(); r.putEnumerated(cid("Chnl"), cid("Chnl"), cid("Msk ")); x.putReference(cid("null"), r); executeAction(cid("Dlt "), x, DialogModes.NO)`.

## Smart objects
- Convert the active layer: `executeAction(sid("newPlacedLayer"), undefined, DialogModes.NO)`.
- Replace contents:

```js
var x = new ActionDescriptor();
x.putPath(charIDToTypeID("null"), new File("/path/new.png"));
executeAction(stringIDToTypeID("placedLayerReplaceContents"), x, DialogModes.NO);
```

- Open contents: `executeAction(stringIDToTypeID("placedLayerEditContents"), new ActionDescriptor(), DialogModes.NO)`; save and close only that inner document.

## Text, also Armenian and Russian
- `textLayer("...", {x, y, size, font, color, align, width, height})`; change `l.textItem.contents`, `.font`, `.size`, `.tracking`, `.leading` (set `.useAutoLeading = false` first), `.capitalization`.
- `font` takes the PostScript name: find it with `fonts("noto sans arm")`. Use a font that has the letters (Armenian: Noto Sans Armenian, Mshtakan; Russian: most system fonts), or Photoshop substitutes or shows boxes. Look at a preview.
- Check first when the resolution is not 72: Photoshop has reported faults with text size and box. Compare the layer's `box` in `layers()` with what was asked and scale the values if it differs.
- Write the letters directly in the script; `ps-run.py` keeps them as UTF-8. Line breaks are `\r`.

## Actions and batch
- Run a recorded action: `app.doAction("Action name", "Set name")`. Its own steps may open windows.
- A folder: results go to a new folder, sources are closed unsaved.

```js
var files = new Folder(ARGS.from).getFiles(/\.(jpe?g|png|tiff?|psd)$/i), done = [], i;
for (i = 0; i < files.length; i++) {
    app.open(files[i]);
    resizeImage(1600, null);
    done.push(exportJPG(ARGS.to + "/" + files[i].displayName.replace(/\.[^.]*$/, "") + ".jpg", 10));
    app.activeDocument.close(SaveOptions.DONOTSAVECHANGES);
}
done;
```

A file the person already has open must not be closed this way: compare with `info().documents` first. For many files raise `--timeout`.

## Export
- Screen: `exportPNG(path)`, `exportJPG(path, quality 0-12)`.
- Small web file (Save for Web): `var o = new ExportOptionsSaveForWeb(); o.format = SaveDocumentType.JPEG; o.quality = 70; d.exportDocument(new File(path), ExportType.SAVEFORWEB, o);` Check first that the file does not exist.
- Print CMYK: ask which profile the printer wants. On `workCopy()`: `flatten()`, `convertProfile("Coated FOGRA39 (ISO 12647-2:2004)", Intent.RELATIVECOLORIMETRIC, true, true)`, then `saveAs(new File(path), new TiffSaveOptions(), true)` or `new PDFSaveOptions()`. Print size is pixels divided by `resolution` in inches; 300 ppi is usual, and enlarging a small image does not add detail.
