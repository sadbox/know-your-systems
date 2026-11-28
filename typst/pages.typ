// Sets the pages of one set (--input set=cover|interior|supply), each exactly once.
//
//   --input layout=pages   one page each, in reading order. The proof and the home-print workbook
//                          are stitched from these (stitch.typ), and the supply list is these as they are.
//   --input layout=sheets  the same pages as the printer's letter sheets: the interior as spreads
//                          for saddle stitching, the cover as its outside and inside.
//
// The files the team prints from are made with layout=sheets, straight from the page files. They
// are not stitched from page PDFs: Typst wraps a placed PDF page in screen colour (an sRGB group),
// which turns black-only type back into four toners.
#import "page.typ": *
#set document(title: "Emergency Preparedness Workbook")

#let spread(a, b) = page(width: 11in, height: 8.5in, margin: 0pt, grid(columns: 2, render(a), render(b)))
#if layout-name == "pages" {
  for p in page-list {
    page(width: if p.kind == "sheet" { 8.5in } else { 5.5in }, height: if p.kind == "sheet" { 11in } else { 8.5in }, margin: 0pt, render(p))
  }
} else if layout-name == "sheets" and page-set == "interior" {
  // Saddle stitch: sheet i carries pages [N-2i | 2i+1] on its front and [2i+2 | N-2i-1] on its back.
  let n = page-list.len()
  assert(n > 0 and calc.rem(n, 4) == 0, message: "a folded booklet needs a multiple of 4 inside pages; pages/order.txt lists " + str(n))
  for i in range(calc.quo(n, 4)) {
    spread(page-list.at(n - 2 * i - 1), page-list.at(2 * i))
    spread(page-list.at(2 * i + 1), page-list.at(n - 2 * i - 2))
  }
} else if layout-name == "sheets" and page-set == "cover" {
  let (front, inside-front, inside-back, back) = page-list
  spread(back, front)                  // outside
  spread(inside-front, inside-back)    // inside
} else { panic("pages: no layout " + layout-name + " for the " + page-set + " pages") }
