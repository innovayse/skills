// Logo sheet: takes the finished mark and lays out its versions on artboards. The mark is a group named as S.mark says.
var S = { mark: "mark", name: "Brand", font: "Helvetica Bold", dark: "#111111", light: "#FFFFFF", side: 1000, gap: 100 };
var d = doc(), source = d.pageItems.getByName(S.mark), first = box(artboard()), names = ["mark", "beside", "below", "one-colour-light"], out = [];

for (var i = 0; i < names.length; i++) {
  var left = first.right + S.gap + i * (S.side + S.gap), top = first.top;
  var board = d.artboards.add([left, top, left + S.side, top - S.side]);
  board.name = names[i];
  layerNamed(names[i]);
  if (names[i] === "one-colour-light") {
    var back = d.pathItems.rectangle(top, left, S.side, S.side); stroke(back, null); fill(back, S.dark); back.name = "back";
  }
  var mark = toLayer(source.duplicate(), names[i]), size = names[i] === "mark" ? 0.6 : 0.35, k = 100 * S.side * size / Math.max(box(mark).width, box(mark).height);
  mark.resize(k, k); mark.name = "mark " + names[i];
  var parts = [mark];
  if (names[i] === "beside" || names[i] === "below") {
    var word = text(S.name, {size: 120, font: S.font, color: S.dark});
    word.textRange.characterAttributes.size *= S.side * 0.4 / box(word).width;
    put(word, names[i] === "beside" ? "right" : "below", mark, 40);
    parts.push(word);
  }
  var whole = group(parts, "logo " + names[i]);
  align(whole, board);
  if (names[i] === "one-colour-light") { fill(whole, S.light); }
  out.push({name: names[i], box: box(whole)});
}
d.selection = null;
out
