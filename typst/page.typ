// Turns a page file into one finished page: a fixed box that the page's parts fill from the top,
// with the spare room shared out between them. It reports how much room was left (<fit>);
// anything too wide for its place reports itself (<wide>, kit.typ).
#import "kit.typ": *

#let cover-pages = ("front-cover", "know-your-town", "home-map", "back-cover")
#let supply-pages = ("supply-1-front", "supply-1-back", "supply-2-front", "supply-2-back")
#let page-list = {
  if page-set == "cover" { cover-pages.enumerate().map(((i, id)) => (id: id, kind: "cover", num: 0, left: calc.odd(i))) } else if page-set == "supply" { supply-pages.map(id => (id: id, kind: "sheet", num: 0, left: false)) } else { order.enumerate().map(((i, id)) => (id: id, kind: "interior", num: i + 1, left: calc.odd(i))) }
}
// The body type size: 11 pt in the booklet, 10 pt on the outside of the cover, 11.3 pt on the sheets.
#let body-size(p) = if p.kind == "sheet" { 11.3pt } else if p.id in ("front-cover", "back-cover") { 10pt } else { 11pt }

#let footer(p) = block(width: 100%, inset: (top: .06in), stroke: (top: lines.rule), {
  let label = bc(.72em, weight: 600, tracking: .13em, lh: 1)[Emergency preparedness workbook]
  let pn = bc(10.5pt, weight: 800, fill: c.green, lh: 1, str(p.num))
  if p.left { grid(columns: (auto, 1fr), align: (left + horizon, right + horizon), pn, label) }
  else { grid(columns: (1fr, auto), align: (left + horizon, right + horizon), label, pn) }
})

// How a page file's own markup looks. Everything else it uses is a piece from the kit.
#let dress(p, body) = {
  let sheet = p.kind == "sheet"
  // A heading starts from the page's own type and spacing, not Typst's defaults for headings.
  show heading: set text(size: body-size(p), weight: "regular")
  show heading: set block(above: if sheet { 0pt } else { 1fr }, below: 0pt)
  // "== A heading" and "=== A smaller one"
  show heading.where(level: 2): it => if sheet { part(above: .07in, h2(it.body, size: 15pt)) } else { part(above: .09in, below: .03in, h2(it.body)) }
  show heading.where(level: 3): it => part(above: .07in, below: .025in, h3(it.body))
  show heading.where(level: 1): it => panic("pages/" + p.id + ".typ: a page's title is written #title[Title][The line under it], not = Title")
  // "- a line of advice" gets a green tick; "+ a step" gets its number
  set list(..ticked)
  set enum(..stepped)
  show list: it => part(above: .02in, below: .02in, it)
  show enum: it => part(above: .02in, below: .02in, it)
  // A piece written without its brackets (#cb instead of #cb[yes]) would print as code.
  show raw: it => panic("pages/" + p.id + ".typ: a piece is missing its [ ], or its name is misspelt, near: " + it.text)
  show: unbroken
  body
}

// How much the cutter takes off a booklet's open edge. It is an estimate, and the one number to
// change for another cutter, another paper or a thicker booklet: measure a few trimmed copies and
// put the middle here. Ours lose 2/16 to 3/16 in. The margins are worked out from it (render).
#let trim-allowance = 2.5in / 16

// One finished page.
#let render(p) = {
  let sheet = p.kind == "sheet"
  // A booklet page keeps more margin at its open edge than at the fold, by what the trim takes
  // (trim-allowance), so what is printed sits in the middle of the page that is left: of the room
  // beside the type (both margins together), the fold gets half of what the trim leaves. The
  // home-print pages are never trimmed, so theirs is shared evenly.
  let beside = if p.id == "front-cover" { .9in } else { .92in }
  let trim = if home { 0in } else { trim-allowance }
  let fold = (beside - trim) / 2
  assert(sheet or (trim-allowance >= 0in and fold >= .3in), message: "typst/page.typ: trim-allowance is " + str(calc.round(trim-allowance / 1in, digits: 3)) + " in, which leaves " + str(calc.round(fold / 1in, digits: 3)) + " in of margin at the fold of " + p.id + "; it has to leave 0.3 in or more, and cannot be less than nothing")
  let sides = if p.left { (left: fold + trim, right: fold) } else { (left: fold, right: fold + trim) }
  let inset = if sheet { sheet-inset }
    else if p.id == "front-cover" { (top: .42in, bottom: .4in, ..sides) }
    else { (top: .35in, bottom: .35in, ..sides) }
  page-number.update(p.num)     // #title prints it
  block(width: if sheet { 8.5in } else { 5.5in }, height: if sheet { 11in } else { 8.5in }, clip: not sheet, breakable: false, spacing: 0pt, inset: inset, {
    set text(font: body-font, size: body-size(p), fill: c.ink, top-edge: .8em, bottom-edge: -.2em, hyphenate: false, fallback: false, lang: "en")
    set par(leading: if sheet { .2em } else { .28em }, spacing: .28em + .08in)
    // In the booklet the parts of a page share its spare room: the space between two parts is a
    // share of what is left over (1fr), on top of the fixed room each part keeps for itself. On a
    // supply sheet nothing floats; the list's rows take the room instead. The share is the space
    // above a part and never below one, so the last part ends at the foot of the page.
    set block(above: if sheet { 0pt } else { 1fr }, below: 0pt)
    let body = dress(p, include "/pages/" + p.id + ".typ")
    let foot = if p.kind == "interior" { footer(p) }
    layout(size => {
      let fh = if foot == none { 0pt } else { measure(width: size.width, foot).height + .06in }
      let room = size.height - fh
      // The natural height: measured with no height to fill, shares of spare room come to nothing.
      let used = measure(width: size.width, block(width: 100%, body)).height
      [#metadata((page: p.id, spare: (room - used) / 1in))<fit>]
      // The guard on that sharing. After the last part come two marks, each a block of no height,
      // with a hundredth of a share of the spare room before each: too little to see, enough to
      // measure. If a block somewhere took the page's spare room for itself (it was not built from
      // blk, kit.typ), nothing is left to share and the two marks land on the same spot, which the
      // generator reports. A sheet shares nothing, so it carries no marks.
      let mark = block(width: 100%, height: 0pt, spacing: 0pt, context [#metadata((y: here().position().y / 1in))<share>])
      block(width: 100%, height: room, spacing: 0pt, body + if not sheet { mark + v(.01fr) + mark })
      if foot != none { v(.06in); block(spacing: 0pt, foot) }
    })
  })
}
