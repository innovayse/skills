// Helpers for Photoshop scripts. ES3 only. Sizes and positions are pixels, y grows downward.

function toJSON(v) {
    var i, k, out = [];
    if (v === null || v === undefined) return "null";
    if (typeof v === "number") return isFinite(v) ? String(v) : "null";
    if (typeof v === "boolean") return String(v);
    if (typeof v === "string") {
        return '"' + v.replace(/[\\"\u0000-\u001f]/g, function (c) {
            var h = "000" + c.charCodeAt(0).toString(16);
            return "\\u" + h.slice(h.length - 4);
        }) + '"';
    }
    if (v instanceof Array) {
        for (i = 0; i < v.length; i++) out.push(toJSON(v[i]));
        return "[" + out.join(",") + "]";
    }
    if (v.constructor === Object) {
        for (k in v) if (v.hasOwnProperty(k)) out.push(toJSON(k) + ":" + toJSON(v[k]));
        return "{" + out.join(",") + "}";
    }
    return toJSON(String(v));
}

function doc() {
    if (!app.documents.length) throw new Error("No document is open");
    return app.activeDocument;
}

function px(value) { return Math.round(value.as("px") * 100) / 100; }

function describe(layer, path) {
    var b = layer.bounds;
    var item = {
        path: path, name: layer.name, type: layer.typename, visible: layer.visible,
        box: [px(b[0]), px(b[1]), px(b[2]), px(b[3])]
    };
    if (layer.typename === "ArtLayer") {
        item.kind = String(layer.kind).replace("LayerKind.", "");
        if (layer.isBackgroundLayer) item.background = true;
        if (layer.kind === LayerKind.TEXT) {
            item.text = layer.textItem.contents;
            item.font = layer.textItem.font;
        }
    }
    return item;
}

// Every layer, top first, groups included. path is what layerByPath() takes.
function layers(parent, prefix, list) {
    var i, l, path;
    parent = parent || doc();
    list = list || [];
    for (i = 0; i < parent.layers.length; i++) {
        l = parent.layers[i];
        path = (prefix || "") + i;
        list.push(describe(l, path));
        if (l.typename === "LayerSet") layers(l, path + "/", list);
    }
    return list;
}

function layerByPath(path) {
    var parts = String(path).split("/"), node = doc(), i;
    for (i = 0; i < parts.length; i++) node = node.layers[Number(parts[i])];
    return node;
}

function info() {
    var i, d, open = [];
    for (i = 0; i < app.documents.length; i++) open.push(app.documents[i].name);
    if (!open.length) return {version: app.version, documents: []};
    d = app.activeDocument;
    return {
        version: app.version, documents: open, active: d.name,
        width: px(d.width), height: px(d.height), resolution: d.resolution,
        mode: String(d.mode), bits: String(d.bitsPerChannel), activeLayer: d.activeLayer.name
    };
}

// opts: {name, resolution, mode: "rgb" or "cmyk", transparent: true}
function newDoc(width, height, opts) {
    opts = opts || {};
    return app.documents.add(
        new UnitValue(width, "px"), new UnitValue(height, "px"), opts.resolution || 72, opts.name || "Untitled",
        opts.mode === "cmyk" ? NewDocumentMode.CMYK : NewDocumentMode.RGB,
        opts.transparent ? DocumentFill.TRANSPARENT : DocumentFill.WHITE);
}

function openFile(path) {
    var f = new File(path);
    if (!f.exists) throw new Error("No such file: " + path);
    return app.open(f);
}

// A copy to work on, so that the person's document stays as it is.
function workCopy(name) { return doc().duplicate(name || doc().name.replace(/\.[^.]*$/, "") + " (Sonik)"); }

function rgb(hex) {
    var n = parseInt(String(hex).replace("#", ""), 16), c = new SolidColor();
    c.rgb.red = (n >> 16) & 255;
    c.rgb.green = (n >> 8) & 255;
    c.rgb.blue = n & 255;
    return c;
}

// Installed fonts whose name holds the given text.
function fonts(part) {
    var i, f, out = [], want = String(part || "").toLowerCase();
    for (i = 0; i < app.fonts.length && out.length < 60; i++) {
        f = app.fonts[i];
        if ((f.name + " " + f.postScriptName).toLowerCase().indexOf(want) >= 0) {
            out.push({name: f.name, style: f.style, postScriptName: f.postScriptName});
        }
    }
    return out;
}

// opts: {x, y, size (px), font (PostScript name), color "#RRGGBB", align, width, height, name}
function textLayer(contents, opts) {
    var d = doc(), layer, t;
    opts = opts || {};
    layer = d.artLayers.add();
    layer.kind = LayerKind.TEXT;
    t = layer.textItem;
    if (opts.width) {
        t.kind = TextType.PARAGRAPHTEXT;
        t.width = new UnitValue(opts.width * 72 / d.resolution, "pt");
        t.height = new UnitValue((opts.height || opts.width) * 72 / d.resolution, "pt");
    }
    if (opts.font) t.font = opts.font;
    t.size = new UnitValue((opts.size || 48) * 72 / d.resolution, "pt");
    t.contents = String(contents).replace(/\r?\n/g, "\r");
    t.color = rgb(opts.color || "#000000");
    if (opts.align === "center") t.justification = Justification.CENTER;
    if (opts.align === "right") t.justification = Justification.RIGHT;
    t.position = [new UnitValue(opts.x || 0, "px"), new UnitValue(opts.y || 0, "px")];
    if (opts.name) layer.name = opts.name;
    return layer;
}

// A new pixel layer of one colour; a selection, when there is one, limits it.
function fillLayer(color, name) {
    var d = doc(), layer = d.artLayers.add(), selected = hasSelection();
    if (name) layer.name = name;
    if (!selected) d.selection.selectAll();
    d.selection.fill(rgb(color));
    if (!selected) d.selection.deselect();
    return layer;
}

function hasSelection() {
    try { return doc().selection.bounds.length === 4; } catch (e) { return false; }
}

// Places a file into the active document as a smart object, centred.
function placeImage(path) {
    var f = new File(path), d = new ActionDescriptor();
    if (!f.exists) throw new Error("No such file: " + path);
    doc();
    d.putPath(charIDToTypeID("null"), f);
    d.putEnumerated(charIDToTypeID("FTcs"), charIDToTypeID("QCSt"), charIDToTypeID("Qcsa"));
    executeAction(charIDToTypeID("Plc "), d, DialogModes.NO);
    return doc().activeLayer;
}

// Image size; give one side as null to keep the proportions.
function resizeImage(width, height) {
    var d = doc(), w = d.width.as("px"), h = d.height.as("px");
    if (!width && !height) throw new Error("Give a width or a height");
    if (!width) width = Math.round(w * height / h);
    if (!height) height = Math.round(h * width / w);
    d.resizeImage(new UnitValue(width, "px"), new UnitValue(height, "px"), d.resolution, ResampleMethod.BICUBIC);
}

function crop(left, top, right, bottom) { doc().crop([left, top, right, bottom]); }

function target(path, overwrite) {
    var f = new File(path);
    if (f.exists && !overwrite) throw new Error("File exists, ask before replacing it: " + path);
    if (!f.parent.exists) throw new Error("No such folder: " + f.parent.fsName);
    return f;
}

// Writes a flat 8-bit sRGB picture through a temporary copy; the document is not touched.
function exportFlat(path, options, overwrite, flatten) {
    var f = target(path, overwrite), source = doc(), copy = source.duplicate("sonik-export", false);
    try {
        if (flatten) copy.flatten();
        if (copy.mode !== DocumentMode.RGB) copy.changeMode(ChangeMode.RGB);
        copy.convertProfile("sRGB IEC61966-2.1", Intent.RELATIVECOLORIMETRIC, true, true);
        copy.bitsPerChannel = BitsPerChannelType.EIGHT;
        copy.saveAs(f, options, true, Extension.LOWERCASE);
    } finally {
        copy.close(SaveOptions.DONOTSAVECHANGES);
        app.activeDocument = source;
    }
    return f.fsName;
}

function exportPNG(path, overwrite) { return exportFlat(path, new PNGSaveOptions(), overwrite, false); }

function exportJPG(path, quality, overwrite) {
    var o = new JPEGSaveOptions();
    o.quality = quality || 10;
    o.embedColorProfile = true;
    return exportFlat(path, o, overwrite, true);
}

// Saves a layered copy; the open document keeps its name and file.
function savePSD(path, overwrite) {
    var f = target(path, overwrite), o = new PhotoshopSaveOptions();
    o.layers = true;
    o.embedColorProfile = true;
    doc().saveAs(f, o, true, Extension.LOWERCASE);
    return f.fsName;
}

function selectSubject() {
    var d = new ActionDescriptor();
    d.putBoolean(stringIDToTypeID("sampleAllLayers"), false);
    executeAction(stringIDToTypeID("autoCutout"), d, DialogModes.NO);
    if (!hasSelection()) throw new Error("No subject was found");
}

// A mask on the active layer that shows the selection.
function maskFromSelection() {
    var d = new ActionDescriptor(), r = new ActionReference();
    d.putClass(charIDToTypeID("Nw  "), charIDToTypeID("Chnl"));
    r.putEnumerated(charIDToTypeID("Chnl"), charIDToTypeID("Chnl"), charIDToTypeID("Msk "));
    d.putReference(charIDToTypeID("At  "), r);
    d.putEnumerated(charIDToTypeID("Usng"), charIDToTypeID("UsrM"), charIDToTypeID("RvlS"));
    executeAction(charIDToTypeID("Mk  "), d, DialogModes.NO);
}

// Keeps the subject of the active layer: a masked duplicate, with the original hidden.
function removeBackground() {
    var original = doc().activeLayer, copy = original.duplicate();
    doc().activeLayer = copy;
    copy.name = original.name + " cut out";
    if (copy.isBackgroundLayer) copy.isBackgroundLayer = false;
    selectSubject();
    maskFromSelection();
    original.visible = false;
    return copy;
}

// Runs fn as one history step of the active document, so that one undo takes all of it back.
// fn must not create, open, close or switch documents.
function oneStep(name, fn) {
    var job = {fn: fn, value: null, failed: null};
    $.global.__step = job;
    doc().suspendHistory(name,
        "try { $.global.__step.value = $.global.__step.fn(); } catch (e) { $.global.__step.failed = e; }");
    $.global.__step = null;
    if (job.failed) throw job.failed;
    return job.value;
}
