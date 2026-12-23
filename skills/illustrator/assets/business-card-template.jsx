// Business card for print, front and back, with the bleed drawn. Fill in the settings S. Sizes in points: 90 x 50 mm, 3 mm bleed.
var S = {
  width: 255.12, height: 141.73, bleed: 8.5, safe: 14,
  person: "First Last", role: "Role", lines: ["+000 00 000 000", "name@example.com", "example.com"], company: "Company",
  font: "Helvetica", bold: "Helvetica Bold"
};
var d = newDoc(S.width, S.height, "cmyk"), brand = cmyk(0, 55, 100, 0), ink = cmyk(0, 0, 0, 100), paper = cmyk(0, 0, 0, 0);
d.artboards[0].name = "front";
var f = box(d.artboards[0]), gap = 40, b = d.artboards.add([f.right + gap, f.top, f.right + gap + S.width, f.bottom]);
b.name = "back";
var r = box(b);

layerNamed("Back");
var back = d.pathItems.rectangle(r.top + S.bleed, r.left - S.bleed, S.width + 2 * S.bleed, S.height + 2 * S.bleed);
back.name = "back colour"; stroke(back, null); fill(back, brand);
var company = text(S.company, {size: 26, font: S.bold, color: paper}); company.name = "company"; align(company, b);

layerNamed("Front");
var person = text(S.person, {x: f.left + S.safe, y: f.top - S.safe - 14, size: 15, font: S.bold, color: ink}); person.name = "person";
var role = text(S.role, {x: f.left + S.safe, y: f.top - S.safe - 27, size: 8, font: S.font, color: brand}); role.name = "role";
for (var i = 0; i < S.lines.length; i++) {
  var line = text(S.lines[S.lines.length - 1 - i], {x: f.left + S.safe, y: f.bottom + S.safe + i * 11, size: 7.5, font: S.font, color: ink});
  line.name = "contact " + (S.lines.length - i);
}
var bar = d.pathItems.rectangle(f.top + S.bleed, f.right - 10, 10 + S.bleed, S.height + 2 * S.bleed);
bar.name = "bar"; stroke(bar, null); fill(bar, brand);
d.artboards.setActiveArtboardIndex(0); d.selection = null;
({front: f, back: r, widest: box(person).right})
