// Arranges finished pages into the files people read on a screen or print at home. Nothing is
// laid out again here: both files place pages of the PDFs that pages.typ made (layout=pages).
//
//   --input layout=proof     every booklet page in reading order, the cover pages on a tint that stands in for the stock
//   --input layout=letter    every booklet page enlarged onto its own portrait letter page, then the
//                            supply list, which is letter size already (--input supply=…)
//   --input cover=…  --input interior=…   the page PDFs (paths from the project root)
//
// Only for screen colour (RGB): Typst wraps a placed PDF page in an sRGB group, so the files the
// team prints from are imposed by pages.typ itself (layout=sheets).
#let layout = sys.inputs.at("layout", default: "proof")
#let n = int(sys.inputs.at("pages", default: "24"))          // interior pages
#import "kit.typ": stock                                     // the light orange cover stock, on screen
#let cover(i, scale: 1) = image(sys.inputs.cover, page: i, width: 5.5in * scale)
#let inside(i, scale: 1) = image(sys.inputs.interior, page: i, width: 5.5in * scale)
#let half = (width: 5.5in, height: 8.5in, margin: 0pt)
#let letter = (width: 8.5in, height: 11in, margin: 0pt)
#set document(title: "Emergency Preparedness Workbook")

#if layout == "proof" {
  for i in (1, 2) { page(..half, fill: stock, cover(i)) }
  for i in range(1, n + 1) { page(..half, inside(i)) }
  for i in (3, 4) { page(..half, fill: stock, cover(i)) }
} else if layout == "letter" {
  // 1.28 x 8.5 in = 10.88 in tall, 7.04 in wide: centred, it keeps every page's own margins and
  // leaves at least .44 in to the sheet edge, which no desk printer clips. Type comes out at about 14 pt.
  let big(p) = page(..letter, align(center + horizon, p))
  for i in (1, 2) { big(cover(i, scale: 1.28)) }
  for i in range(1, n + 1) { big(inside(i, scale: 1.28)) }
  for i in (3, 4) { big(cover(i, scale: 1.28)) }
  // The booklet is an even number of pages, so each supply sheet's front falls on a front when
  // the file is printed two-sided.
  for i in range(1, int(sys.inputs.at("supply-pages", default: "4")) + 1) { page(..letter, image(sys.inputs.supply, page: i, width: 8.5in)) }
} else { panic("stitch: no layout named " + layout) }
