// The kit: everything a page file (pages/*.typ) can use, and the look of all of it.
// Colours, type sizes and spacing live here and nowhere else. Page files hold words.
//
// Everything here is built from what Typst documents: show and set rules, boxes, blocks and
// grids. Nothing reads a page's content apart; a page is laid out as Typst lays out any document.
#import "content.typ": *

// ---------- colour ----------
// One palette, two ways of writing it (--input colour=cmyk|rgb):
//   cmyk  for the files the team prints from, so the file says exactly which toners a page uses.
//         Greys and text are black toner only.
//   rgb   for the files people read on a screen or print at home (the proof and the home-print
//         editions): screen colours look the same in every viewer, and desk printers expect them.
// On the cover everything is black and panels are outlines.
//
// Typst writes a CMYK colour as toner amounts and nothing else. A grey (luma) or a PNG it tags as
// screen colour, which a printer may build from all four toners. So in cmyk every colour here is
// CMYK, and the artwork comes from the CMYK files art/prep_art.py makes (picture(), below).
#let K(p) = if colour-model == "rgb" { luma(100% - p) } else { cmyk(0%, 0%, 0%, p) }
#let black = K(100%)     // black toner alone in cmyk; in rgb, screen black
#let paper = if colour-model == "rgb" { white } else { cmyk(0%, 0%, 0%, 0%) }   // no toner at all
#let c = if cover {
  (ink: black, line: black, green: black, green2: black, orange: black, blue: black,
   gtint: none, otint: none, btint: none, sand: none,
   grey: black, soft: black, rule: black, faint: black, paper: paper)
} else if colour-model == "rgb" {
  (ink: rgb("#1b1b1b"), line: rgb("#3a3a3a"),
   green: rgb("#1f5a3c"), green2: rgb("#4a8457"), orange: rgb("#bf4d16"), blue: rgb("#1f4f7a"),
   gtint: rgb("#e8f1e6"), otint: rgb("#fdeee2"), btint: rgb("#e6eef6"), sand: rgb("#f6f1e4"),
   grey: rgb("#555"), soft: rgb("#2c2c2c"), rule: rgb("#9a9a9a"), faint: rgb("#c9c9c9"), paper: paper)
} else {
  (ink: K(100%), line: K(77%),
   green: cmyk(66%, 0%, 33%, 65%), green2: cmyk(44%, 0%, 34%, 48%),
   orange: cmyk(0%, 60%, 88%, 25%), blue: cmyk(74%, 35%, 0%, 52%),
   gtint: cmyk(4%, 0%, 5%, 5%), otint: cmyk(0%, 6%, 11%, 1%), btint: cmyk(6%, 3%, 0%, 4%), sand: cmyk(0%, 2%, 7%, 4%),
   grey: K(67%), soft: K(83%), rule: K(40%), faint: K(21%), paper: paper)
}
// The artwork assets/<name>: as toner amounts for the print files, as a see-through PNG for the screen.
#let picture(name, ..args) = image("/assets/" + name + if colour-model == "cmyk" { "-cmyk.jpg" } else { ".png" }, ..args)

// ---------- type ----------
// Sizes in em are multiples of the page's body size (page.typ sets it: 11 pt in the booklet), so one
// number scales the booklet. Sizes in pt stay put: page titles, page numbers, the cover.
#let body-font = "Atkinson Hyperlegible"
#let head-font = "Barlow"          // the Barlow Condensed files: Typst files them as Barlow at 75% stretch
// Text of one size and line height (a multiple of the size), like CSS "font: size/line-height".
#let tx(size, lh: 1.28, ..args, body) = {
  set text(size: size, ..args.named())
  set par(leading: (lh - 1) * 1em, spacing: (lh - 1) * 1em + .04in)
  body
}
// A heading face: Barlow Condensed, capitals unless told otherwise.
#let bc(size, weight: 700, tracking: 0pt, fill: none, up: true, lh: 1.1, body) = {
  set text(font: head-font, stretch: 75%, weight: weight, size: size, tracking: tracking)
  set text(fill: fill) if fill != none
  set par(leading: calc.max(lh - 1, 0) * 1em)
  if up { upper(body) } else { body }
}
// The same face set tight, for big display lines: lh is the distance from one baseline to the next.
#let display(size, lh, weight: 800, tracking: 0pt, fill: none, body) = {
  set text(font: head-font, stretch: 75%, weight: weight, size: size, tracking: tracking, top-edge: "cap-height", bottom-edge: "baseline")
  set text(fill: fill) if fill != none
  set par(leading: (lh - .7) * size)
  upper(body)
}
// Phone numbers and a few words never break across lines.
#let unbroken(body) = {
  show regex("\b(\d{3}-\d{3}-\d{4}|\d-\d-\d)\b"): box
  show "hearing-aid": box
  body
}
// On a booklet page the space between two blocks is a share of the page's spare room (page.typ).
// That holds only between a page's own parts: inside a part nothing may float, or it would take
// the whole page's spare room for itself. So every block the kit makes is a blk, which sets the
// space between the blocks inside it back to nothing.
#let blk(..args) = block(..args.named(), ..args.pos().map(body => {
  set block(spacing: 0pt)
  show heading: set block(spacing: 0pt)
  body
}))
// A part of a page: a block with fixed room above and below it.
#let part(above: 0in, below: 0in, body) = blk(width: 100%, inset: (top: above, bottom: below), body)
// Words that must stay on one line. If they are wider than the room they have, the build is told
// (<wide>: how far over, and the words, as near as Typst's own description of them gives).
#let say(body) = if type(body) == str { body } else { repr(body).matches(regex("\[([^\[\]]+)\]")).map(m => m.captures.first()).join(" ") }
#let too-wide(body, room) = {
  let over = measure(body).width - room
  if over > .5pt [#metadata((over: over / 1in, text: say(body)))<wide>]
}
#let one-line(body) = layout(size => { too-wide(body, size.width); box(body) })

// ---------- small marks ----------
#let tick-mark(col) = box(width: .115in, height: .095in, baseline: .5pt, curve(
  stroke: (paint: col, thickness: 1.45pt, cap: "round", join: "round"),
  curve.move((.0115in, .0532in)), curve.line((.0422in, .0817in)), curve.line((.1035in, .0133in))))
#let cross-mark(col) = box(width: .095in, height: .095in, baseline: .5pt, {
  let s = (paint: col, thickness: 1.45pt, cap: "round")
  place(line(start: (.0152in, .0152in), end: (.0798in, .0798in), stroke: s))
  place(line(start: (.0798in, .0152in), end: (.0152in, .0798in), stroke: s))
})
#let square(size, weight: .8pt, radius: 1pt) = box(width: size, height: size, stroke: weight + c.ink, radius: radius, fill: if cover { none } else { paper })

// ---------- lists ----------
// A list is written as "- " lines and set by Typst's own list. What mark each line gets depends
// on where it is: a green tick on a page, a tick box in #checklist and in columns, an orange cross
// in #never, a dot in a box. Each of these is a set of arguments for `set list(..)`.
#let ticked = (marker: tick-mark(c.green2), indent: 0pt, body-indent: .07in, spacing: .06in + .28em)    // advice
#let crossed = (marker: cross-mark(c.orange), indent: 0pt, body-indent: .09in, spacing: .06in + .28em)  // never
#let boxed = (marker: box(baseline: 1pt, square(8.8pt)), indent: 0pt, body-indent: .063in, spacing: .048in + .22em)   // things to do
#let dotted = (marker: [•], indent: 0pt, body-indent: .07in, spacing: .02in + .27em)
#let stepped = (indent: 0pt, body-indent: .07in, spacing: .044in + .28em, number-align: start + top)    // numbered steps
#let checklist(body) = part(above: .02in, below: .02in, { set list(..boxed); set par(leading: .22em); body })

// ---------- headings ----------
#let h2(title, aside: none, colour: none, size: 1.28em) = {
  let colour = if colour == none { c.green } else { colour }
  let rule = if colour == c.green { c.green2 } else { colour }
  grid(columns: (auto, 1fr) + if aside != none { (auto,) }, column-gutter: .08in, align: horizon,
    bc(size, tracking: .045em, fill: colour, title),
    line(length: 100%, stroke: .75pt + rule),
    ..if aside != none { (tx(.92em, lh: 1.1, style: "italic", fill: c.soft, aside),) })
}
#let h3(title) = bc(1.08em, tracking: .05em, fill: c.green, title)
// The page's title: its number (page.typ counts them), the title, and a line under it.
#let page-number = counter("kys-page")
#let title(heading, sub) = part(below: .07in, blk(width: 100%, inset: (bottom: .07in), stroke: (bottom: 2pt + c.green), context {
  let n = page-number.get().first()
  grid(columns: if n == 0 { (1fr,) } else { (auto, 1fr) }, column-gutter: .11in, align: horizon,
    ..if n > 0 { (box(fill: c.green, radius: 2pt, width: .46in, height: .46in, align(center + horizon, bc(25pt, weight: 800, fill: c.paper, lh: 1, str(n)))),) },
    {
      bc(21pt, weight: 800, tracking: .012em, fill: c.green, lh: 1, heading)
      v(.045in, weak: true)
      tx(.98em, lh: 1.2, style: "italic", fill: c.soft, sub)
    })
}))

// ---------- things a page file writes ----------
// A line to write on. #blank stretches to fill the row; the others are fixed widths.
#let rule-box(w) = box(width: w, height: 0pt, baseline: .9pt, stroke: (bottom: .6pt + c.line))
#let blank = rule-box(.22in) + rule-box(1fr)
#let blank-tiny = rule-box(.34in)
#let blank-short = rule-box(.52in)
#let blank-medium = rule-box(.95in)
#let blank-long = rule-box(1.35in)
#let gap = h(.06in)                                   // a little extra room between two parts of a row
#let grow = v(1000fr)                                 // (nearly) all of the page's spare room goes here
#let kit(body) = if home { [] } else { body }         // words for the printed kit only
#let home-only(body) = if home { body } else { [] }   // words for the home-print edition only
#let note(body) = part(below: .025in, tx(.93em, lh: 1.25, fill: c.soft, body))
#let para(body) = part(above: .02in, below: .02in, body)
#let source(body) = tx(.88em, style: "italic", fill: c.grey, body)
// A tick box and the words that go with it: #cb[yes]. They stay together when a row wraps.
#let cb(body) = h(.07in, weak: true) + box({ box(baseline: 1.1pt, square(9.2pt)); if body != [] { h(2.6pt); body } }) + h(.07in, weak: true)

// One row of a form, on one line: words, tick boxes (#cb[…]) and lines to write on (#blank).
#let row(big: false, height: .262in, body) = blk(width: 100%, height: height, layout(size => {
  let words = { set text(weight: 700, size: 11pt) if big; body }
  too-wide(words, size.width)
  align(bottom, pad(bottom: 1.4pt, words))
}))
#let bigrow = row.with(big: true)
// A row of choices, which wraps like a sentence when it is long.
#let options(body) = blk(width: 100%, inset: (bottom: 1.6pt), grid(columns: (0pt, 1fr), align: bottom, box(height: .262in - 1.6pt), {
  set par(leading: .02in + .28em)
  body
}))
// Blank tick-box rows for the household's own items.
#let own-rows(n, height: .27in) = range(n).map(_ => row(height: height)[#box(baseline: 1.6pt, square(10.4pt)) #blank]).join()
// Numbered lines to write steps on.
#let steps(n) = range(n).map(i => row[#box(width: .1in, bc(1em, fill: c.green, lh: 1, str(i + 1))) #blank]).join()
// A heading the household finishes itself: "Every ____".
#let fill-heading(body) = v(.1in, weak: true) + blk(width: 100%, grid(columns: (auto, 1fr), column-gutter: .06in, align: bottom, h3(body), pad(bottom: 1.5pt, line(length: 100%, stroke: .6pt + c.line))))

// ---------- boxes ----------
// On the supply sheets the boxes are set larger.
#let big-boxes = page-set == "supply"
#let panel(colour, tint, heading, body) = part(above: if big-boxes { .16in } else { .06in }, below: if big-boxes { 0in } else { .02in },
  blk(width: 100%, fill: tint, radius: (right: 2pt), stroke: (left: 3pt + colour, rest: if cover { .75pt + c.ink }),
    inset: if big-boxes { (left: .17in + 3pt, right: .17in, top: .11in, bottom: .12in) } else { (left: .1in + 3pt, right: .1in, top: .06in, bottom: .065in) }, {
      let between = .04in + .27em
      set block(spacing: between)
      blk(below: if big-boxes { .04in } else { .02in } + .27em, bc(if big-boxes { 14.5pt } else { 1.1em }, tracking: .05em, fill: colour, heading))
      set text(size: if big-boxes { 11.8pt } else { .94em })
      set par(leading: if big-boxes { .32em } else { .27em }, spacing: between)
      set list(..dotted, spacing: if big-boxes { .07in } else { .02in } + .27em)
      body
    }))
#let tip(heading, body) = panel(c.green, c.gtint, heading, body)           // green: a note
#let warn(heading, body) = panel(c.orange, c.otint, heading, body)         // orange: a danger
#let two-weeks(body) = panel(c.blue, c.btint, [For two weeks], body)       // blue: the recurring two-week note
// A line of worked arithmetic (inside a box), and the answer in it.
#let sum(body) = blk(width: 100%, one-line(bc(1.106em, tracking: .03em, up: false, lh: 1.3, body)))
#let answer(body) = underline(stroke: 1.3pt + c.orange, offset: 2.5pt, evade: false, body)

// ---------- tables with write-in cells ----------
#let unit(body) = align(right + bottom, text(size: .86em, fill: c.grey, body) + h(3pt))     // a small label at the right of a cell
#let fixed(body) = text(fill: c.grey, body)                                                   // a figure printed in the cell
#let pageno(n) = box(inset: (bottom: 1.5pt), bc(1.1em, weight: 800, fill: c.green, lh: 1, str(n)))
#let centred(body) = box(width: 100%, align(center, body))
#let form-table(columns: (), header: (), blank-rows: 0, total: false, ..cells) = {
  let n = columns.len()
  let cells = cells.pos() + ([],) * (blank-rows * n)
  let rows = calc.quo(cells.len(), n)
  let cols = columns.enumerate().map(((i, w)) => if i > 0 and type(w) == length { w + .08in } else { w })
  part(above: .03in, blk(width: 100%, stroke: (top: 1pt + c.green), grid(
    columns: cols,   // a row is .245 in tall, and grows (never overlaps the next) if a cell wraps
    align: (x, y) => if y == 0 { left + horizon } else if x == 0 { left + bottom } else { center + bottom },
    inset: (x, y) => if y == 0 { (top: .03in, bottom: .02in, left: if x == 0 { 0pt } else { .03in }) }
                     else { (bottom: if x == 0 { 1.6pt } else { 1pt }, left: if x == 0 { 0pt } else { .02in }, right: .02in) },
    stroke: (x, y) => (
      bottom: if total and y == rows { 1pt + c.green } else { .5pt + K(53%) },
      left: if x > 0 and y > 0 { .5pt + c.rule }),
    ..header.map(h => bc(.94em, tracking: .05em, fill: c.green, h)),
    ..cells.enumerate().map(((i, x)) => {
      let x = if total and calc.quo(i, n) == rows - 1 { strong(x) } else { x }
      if calc.rem(i, n) == 0 { box(width: 0pt, height: .245in - 1.6pt, baseline: .2em) + x } else { x }
    }))))
}

// ---------- columns ----------
// Two columns side by side. "=== " lines are their headings; "- " lines are tick boxes unless
// lists: says otherwise.
#let cols(first, second, gutter: .17in, lists: boxed) = {
  let column(body) = {
    set block(spacing: 0pt)
    set list(..lists)
    set par(leading: .22em)
    show heading: it => v(.085in, weak: true) + blk(width: 100%, inset: (bottom: .03in), h3(it.body))
    show list: it => pad(y: .01in, it)
    body
  }
  part(grid(columns: (1fr, 1fr), column-gutter: gutter, column(first), column(second)))
}
#let cross-columns = cols.with(lists: crossed, gutter: .12in)       // two columns of things not to do
// A section of things never to do: an orange heading ("== Never"), and an orange cross on every
// line under it. aside: a short note at the right end of the heading's rule.
#let never(aside: none, body) = part({
  set block(spacing: 0pt)
  show heading: it => blk(width: 100%, inset: (top: .09in, bottom: .03in), h2(it.body, aside: aside, colour: c.orange))
  set list(..crossed)
  show list: it => pad(y: .02in, it)
  body
})

// Who to call: a name, a number, and what it is for.
#let contact(name, phone, body) = part(blk(width: 100%, inset: (top: .04in, bottom: .045in), stroke: (bottom: .5pt + c.rule), {
  grid(columns: (1fr, auto), column-gutter: .1in, align: bottom,
    bc(1.16em, tracking: .04em, fill: c.green, name), bc(1.24em, weight: 800, tracking: .02em, up: false, phone))
  v(.03in + .26em, weak: true)
  tx(.93em, lh: 1.26, body)
}))

// ---------- shared text (shared/text.toml), as it prints ----------
#let vt-alert = words(shared.vt-alert.text)
#let credit = words(shared.credit.text)
#let share-alike = words(shared.share-alike.text)
#let intro = shared.intro.paragraphs.enumerate().map(((i, p)) => part(above: if i == 0 { .02in } else { 0in }, below: .05in, tx(1.07em, lh: 1.31, words(p)))).join()
#let three-questions = part(above: .03in, below: .02in, blk(width: 100%, fill: c.sand, stroke: 1pt + c.green, radius: 3pt, inset: (x: .1in, top: .07in, bottom: .075in), {
  blk(below: .025in + .3em, bc(1.14em, tracking: .05em, fill: c.green, words(shared.three-questions.title)))
  grid(columns: (1fr, auto), column-gutter: .12in, align: horizon,
    tx(1.04em, weight: 700, { set enum(..stepped, spacing: .03in + .28em); enum(..shared.three-questions.questions.map(words)) }),
    blk(stroke: (left: .75pt + c.green2), inset: (left: .12in, y: .04in), align(center, tx(1.04em, lh: 1.15, weight: 700, style: "italic", fill: c.orange, shared.three-questions.saying.map(words).join(linebreak())))))
}))
#let how-to-use = enum(..shared.how-to-use.steps.map(words))
#let contents = {
  let entries = shared.contents.entries.map(((page, name)) => grid(columns: (.23in, 1fr), align: bottom,
    bc(1.146em, weight: 800, fill: c.green, lh: 1, pg(page)), one-line(words(name))))
  part(above: .03in, tx(.96em, grid(columns: (1fr, 1fr, 1.3fr), column-gutter: .1in,
    ..entries.chunks(6).map(col => stack(spacing: .012in + .3em, ..col)))))
}
#let vermont-numbers = part(above: .03in, below: .03in, grid(columns: (auto, 1fr), column-gutter: .12in, row-gutter: .02in + .2em, align: bottom,
  ..shared.vermont-numbers.numbers.map(((number, what)) => (box(bc(13pt, weight: 800, tracking: .02em, lh: 1.05, number)), words(what))).flatten()))

// ---------- page 1 ----------
#let first-title(eyebrow, heading, art: "groundhog-spot") = part(below: .07in, blk(width: 100%, stroke: (bottom: 2pt + c.green),
  grid(columns: (1fr, 1.17in), column-gutter: .1in, align: bottom,
    pad(bottom: .07in, {
      blk(below: .04in + .1in, bc(.86em, tracking: .16em, fill: c.orange, lh: 1, eyebrow))
      display(30pt, .92, fill: c.green, heading)
    }),
    pad(top: -.12in, right: -.02in, bottom: .02in, picture(art, width: 100%)))))

// ---------- the cover ----------
#let made-in(body) = blk(width: 100%, stroke: (top: 3pt + c.ink), inset: (top: .09in),
  one-line(box(stroke: 1.5pt + c.ink, inset: (x: .09in, top: .058in, bottom: .052in), bc(10.4pt, weight: 800, tracking: .13em, lh: 1, body))))
#let cover-title(body) = pad(top: .1in, left: -.03in, one-line(display(49pt, .87, tracking: -.005em, body)))
#let band(small, big) = pad(top: .13in, x: -.02in, blk(width: 100%, fill: c.ink, inset: (x: .1in, top: .09in, bottom: .1in), {
  display(12.5pt, 1, weight: 700, tracking: .2em, fill: c.paper, small)
  v(.035in + 6pt, weak: true)
  one-line(display(27.5pt, 1, tracking: .035em, fill: c.paper, big))
}))
#let cover-line(body) = part(above: .08in, text(size: 10.4pt, body))
#let art(name, width: 90%) = align(center, picture(name, width: width))
#let bar(web, body) = pad(x: -.02in, blk(width: 100%, fill: c.ink, inset: (x: .1in, y: .1in), grid(columns: (auto, 1fr), align: (left + bottom, right + bottom),
  bc(12pt, tracking: .05em, fill: c.paper, up: false, lh: 1, web), bc(7.7pt, weight: 600, tracking: .09em, fill: c.paper, lh: 1, body))))
// The back cover's 911 line.
#let nine-one-one(number, body) = blk(width: 100%, stroke: (bottom: 3pt + c.ink), inset: (bottom: .06in), grid(columns: (auto, 1fr), column-gutter: .16in, align: bottom,
  display(76pt, .8, tracking: -.01em, number), pad(bottom: .03in, bc(13pt, tracking: .06em, lh: 1.08, body))))
#let credits(body) = part(above: .06in, blk(width: 100%, stroke: (top: .75pt + c.ink), inset: (top: .06in), {
  set text(size: 8.2pt)
  set par(leading: .3em, spacing: .3em + .04in)
  body
}))
// The dotted grid to sketch the house on, and the key to the letters marked on it ("/ E: …" lines).
#let sketch-grid(across: 29, down: 28) = part(above: .05in, below: .04in, layout(size => {
  let pitch = size.width / across
  blk(width: size.width, height: pitch * down, stroke: 1pt + c.ink,
    fill: tiling(size: (pitch, pitch), place(center + horizon, circle(radius: pitch * .05, fill: c.ink))))
}))
#let legend(body) = part(above: .02in, below: .02in, {
  show terms: it => tx(.92em, grid(columns: (1fr, 1fr), column-gutter: .14in, row-gutter: .018in + .28em,
    ..it.children.map(e => grid(columns: (.2in, 1fr), align: bottom, bc(1.087em, weight: 800, lh: 1, e.term), e.description))))
  body
})

// ---------- the supply list: letter sheets, boxes sized for a wet-erase marker ----------
#let sup = (dw: .98in, dbox: .39in, dgap: .11in, tbox: .22in, tick: .32in, dcol: 1.06in)
// The top of a side. The team punches a grommet through the top-left corner of each laminated
// sheet (seen from the front), so on a front the heading starts to the right of it; on a back,
// where that corner is top right, the woodchuck moves to the left and the heading follows it.
#let supply-top(eyebrow, heading, art: "groundhog-spot", back: false) = {
  let words = {
    blk(below: .05in + 6pt, bc(9pt, tracking: .16em, fill: c.orange, lh: 1, eyebrow))
    pad(bottom: .04in, display(30pt, .95, tracking: .012em, fill: c.green, heading))
  }
  let chuck = pad(top: -.2in, picture(art, width: .92in))
  blk(width: 100%, stroke: (bottom: 2.5pt + c.green), inset: (bottom: .05in),
    if back { grid(columns: (auto, 1fr), column-gutter: .16in, align: bottom, chuck, words) }
    else { grid(columns: (1fr, auto), column-gutter: .1in, align: bottom, pad(left: .44in, words), chuck) })
}
#let supply-note(body) = part(above: .07in, below: .02in, tx(10.2pt, lh: 1.2, style: "italic", fill: c.soft, body))
#let supply-how = supply-note(words(if home { shared.supply-list.home } else { shared.supply-list.kit }))
#let supply-own = supply-note(words(shared.supply-list.own))
#let supply-row(item) = grid(columns: (sup.tick, 1fr, sup.dcol), align: horizon,
  square(sup.tbox, weight: 1.1pt, radius: 2pt),
  blk(width: 100%, inset: (y: .03in + .07em), stroke: (bottom: .4pt + c.faint), {
    set par(leading: .14em)
    show emph: it => text(size: 9.2pt, fill: K(73%), style: "italic", it.body)   // how long it keeps
    item
  }),
  align(right, pad(y: sup.dgap / 2, box(width: sup.dw, height: sup.dbox, stroke: .8pt + K(53%), radius: 2pt, fill: paper))))
#let supply-head(heading) = pad(top: .06in, grid(columns: (sup.tick, 1fr, sup.dcol - sup.dw, sup.dw), align: bottom,
  [], blk(width: 100%, inset: (bottom: .015in + 2pt), stroke: (bottom: .75pt + c.green2), bc(11.6pt, tracking: .05em, fill: c.green, heading)),
  [], align(center, pad(bottom: .015in + 2pt, bc(8.6pt, tracking: .07em, fill: c.grey, [Date])))))
// One section of the supply list: a block from shared/supply-list.typ (supply-list.food), then
// some blank rows. With none: a headed run of blank rows.
#let supply-section(section, blank: 0) = {
  show heading.where(level: 2): it => supply-head(it.body)
  show list: it => it.children.map(item => supply-row(item.body)).join(v(1fr))
  if section == none { supply-head([~]) } else { section }
  for i in range(blank) { if i > 0 or section != none { v(1fr) }; supply-row([~]) }
}
// The two columns of a list side. They run to the foot of the sheet, and the rows of a column
// share whatever room is left over. A stretchy block measures as nothing, so the columns report
// their own natural height (<fit-extra>) for the fit check to count.
#let sheet-width = 8.5in - 2 * .46in
#let supply-columns(first, second) = {
  let column(body) = {
    set block(spacing: 0pt)
    show heading: it => pad(top: .07in, h2(it.body, size: 15pt))   // "== Medical list" above a column's sections
    body
  }
  let both = grid(columns: (1fr, 1fr), column-gutter: .32in, column(first), column(second))
  context [#metadata((extra: measure(width: sheet-width, both).height / 1in))<fit-extra>]
  blk(width: 100%, height: 1fr, both)
}
#let sheet-foot(start, web, end) = part(above: .1in, blk(width: 100%, stroke: (top: .5pt + c.rule), inset: (top: .06in),
  grid(columns: (auto, 1fr, auto), align: (left + horizon, center + horizon, right + horizon),
    bc(7.6pt, weight: 600, tracking: .13em, fill: c.grey, lh: 1, start),
    bc(8.2pt, weight: 600, tracking: .04em, fill: c.grey, up: false, lh: 1, web),
    bc(7.6pt, weight: 600, tracking: .13em, fill: c.grey, lh: 1, end))))
