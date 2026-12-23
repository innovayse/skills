// Poster or social post: background, picture place, heading, text, call to action, each on its layer. Fill in the settings S.
var S = {
  width: 1080, height: 1350, mode: "rgb",
  from: "#1E1B4B", to: "#7C3AED", accent: "#FBBF24", ink: "#FFFFFF",
  heading: "Heading", body: "One or two short lines", action: "Call to action",
  headingFont: "Helvetica Bold", bodyFont: "Helvetica"
};
var d = newDoc(S.width, S.height, S.mode), a = box(artboard()), m = Math.round(S.width * 0.07);

layerNamed("Background");
var bg = d.pathItems.rectangle(a.top, a.left, a.width, a.height);
bg.name = "background"; stroke(bg, null); fill(bg, gradient([[0, S.from], [100, S.to]], "linear"));

layerNamed("Picture");
var place = d.pathItems.roundedRectangle(a.top - m, a.left + m, a.width - 2 * m, a.height * 0.5, 32, 32);
place.name = "picture place"; stroke(place, null); fill(place, S.accent); place.opacity = 25;

layerNamed("Text");
var head = text(S.heading, {size: 120, font: S.headingFont, color: S.ink}); head.name = "heading";
if (box(head).width > a.width - 2 * m) { head.textRange.characterAttributes.size *= (a.width - 2 * m) / box(head).width; }
put(head, "below", place, 70); align(head, place, "left");
var body = text(S.body, {size: 40, font: S.bodyFont, color: S.ink}); body.name = "body";
put(body, "below", head, 36); align(body, place, "left");

layerNamed("Action");
var label = text(S.action, {size: 36, font: S.headingFont, color: S.from}); label.name = "action label";
var l = box(label), button = d.pathItems.roundedRectangle(a.bottom + m + l.height + 48, a.left + m, l.width + 96, l.height + 48, 40, 40);
button.name = "action button"; stroke(button, null); fill(button, S.accent);
align(label, button); button.zOrder(ZOrderMethod.SENDTOBACK);
d.selection = null;
({heading: box(head), body: box(body), button: box(button)})
