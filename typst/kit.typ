// The kit: everything a page file (pages/*.typ) can use, and the look of all of it.
// Colours, type sizes and spacing live here and nowhere else. Page files hold words.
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

// Words that must stay on one line. If they are wider than the room they have, the build is told (<wide>).
#let one-line(body) = layout(size => {
  let over = measure(body).width - size.width
  if over > .5pt [#metadata((over: over / 1in, text: plain(body)))<wide>]
  box(body)
})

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
// A tick box in running text or in a row.
#let cb = [#box(baseline: 1.1pt, inset: (right: 2.6pt), square(9.2pt))<kys-cb>]

// ---------- lists ----------
#let marked(mark, indent, gap, xs, lh: 1.28) = {
  set par(leading: (lh - 1) * 1em)
  grid(columns: (indent, 1fr), row-gutter: gap + (lh - 1) * 1em, ..xs.map(i => (mark, i)).flatten())
}
#let ticks(xs) = marked(tick-mark(c.green2), .185in, .06in, xs)                            // advice: a green tick each
#let crosses(xs) = marked(cross-mark(c.orange), .185in, .06in, xs)                         // never: an orange cross each
#let boxes(xs) = marked(box(baseline: 1pt, square(8.8pt)), .185in, .048in, xs, lh: 1.22)   // things to do: a tick box each
#let bullets(xs, gap: .02in) = marked([•], .13in, gap, xs)
#let numbered(xs, gap: .044in) = marked(none, 0pt, gap, xs.enumerate().map(((i, x)) => grid(columns: (.19in, 1fr), align: top + left, [#(i + 1).], x)))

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
// The page's title block: its number, title and the line under it.
#let hd(num, title, sub) = block(width: 100%, inset: (bottom: .07in), stroke: (bottom: 2pt + c.green),
  grid(columns: if num == none { (1fr,) } else { (auto, 1fr) }, column-gutter: .11in, align: horizon,
    ..if num != none { (box(fill: c.green, radius: 2pt, width: .46in, height: .46in, align(center + horizon, bc(25pt, weight: 800, fill: c.paper, lh: 1, str(num)))),) },
    {
      bc(21pt, weight: 800, tracking: .012em, fill: c.green, lh: 1, title)
      if sub != none { v(.045in, weak: true); tx(.98em, lh: 1.2, style: "italic", fill: c.soft, sub) }
    }))

// ---------- things a page file writes ----------
// A line to write on. #blank stretches; the others are fixed widths.
#let blank = mk("blank", w: 1fr)
#let blank-tiny = mk("blank", w: .34in)
#let blank-short = mk("blank", w: .52in)
#let blank-medium = mk("blank", w: .95in)
#let blank-long = mk("blank", w: 1.35in)
#let gap = mk("gap")                    // a little extra room between two parts of a row
#let grow = mk("grow")                  // all of the page's spare room goes here
#let subtitle(body) = mk("subtitle", body: body)
#let aside(body) = mk("aside", body: body)            // a short note at the right end of a heading's rule
#let kit(body) = if home { [] } else { body }         // words for the printed kit only
#let home-only(body) = if home { body } else { [] }   // words for the home-print edition only
#let note(body) = [#block(width: 100%, tx(.93em, lh: 1.25, fill: c.soft, body))<kys-note>]
#let source(body) = tx(.88em, style: "italic", fill: c.grey, body)

// The parts of a row, with the space after each tick box dropped.
#let row-parts(body) = {
  let out = ()
  for x in parts(body) {
    if x.func() == space and out.len() > 0 and kind-of(out.last()) == "kys-cb" { continue }
    out.push(x)
  }
  out
}
// One row of a form: words, tick boxes (#cb) and lines to write on (#blank).
// With a #blank in it the row is one line and the blanks share the room; without, it wraps like a sentence.
#let row(big: false, tight: false, height: .262in, body) = {
  let segs = ()       // each: content (words), or a length or fraction (a blank)
  let cur = ()
  let lead = false
  for x in row-parts(body) + (gap,) {
    if marker(x, "blank") or marker(x, "gap") {
      let words = trim(cur)
      if words.len() > 0 { segs.push(if lead { h(.06in) } + words.join()); lead = false }
      cur = ()
      if marker(x, "blank") { segs.push(x.value.w) } else { lead = true }
    } else { cur.push(x) }
  }
  let isblank(s) = type(s) in (length, fraction)
  let lab(s) = { set text(weight: 700, size: 11pt) if big; s }
  if segs.any(isblank) {
    let gut = .05in
    [#block(width: 100%, height: height, layout(size => {
      let need = segs.map(s => if type(s) == fraction { .22in } else if type(s) == length { s } else { measure(lab(s)).width }).sum() + gut * (segs.len() - 1)
      if need > size.width + .5pt [#metadata((over: (need - size.width) / 1in, text: segs.filter(s => not isblank(s)).map(plain).join(" ")))<wide>]
      grid(columns: segs.map(s => if isblank(s) { s } else { auto }), rows: height, column-gutter: gut, align: bottom,
        ..segs.map(s => if isblank(s) { pad(bottom: 2.3pt, line(length: 100%, stroke: .6pt + c.line)) } else { box(inset: (bottom: 1.4pt), lab(s)) }))
    }))<kys-row>]
  } else {
    // options: each tick box keeps its words; the row wraps between them
    let chunks = ()
    let cur = ()
    for x in row-parts(body) {
      if (kind-of(x) == "kys-cb" or marker(x, "gap")) and trim(cur).len() > 0 { chunks.push(trim(cur).join()); cur = () }
      if not marker(x, "gap") { cur.push(x) }
    }
    if trim(cur).len() > 0 { chunks.push(trim(cur).join()) }
    [#block(width: 100%, inset: (bottom: 1.6pt), grid(columns: (0pt, 1fr), align: bottom, box(height: height - 1.6pt), {
      set par(leading: .02in + .28em)
      chunks.map(ch => box(lab(ch))).join(h(if tight { .07in } else { .12in }, weak: true) + sym.zws)
    }))<kys-row>]
  }
}
#let bigrow = row.with(big: true)
#let options = row
// Blank tick-box rows for the household's own items.
#let own-rows(n, height: .27in) = range(n).map(_ => row(height: height)[#box(baseline: 0pt, inset: (bottom: 1.6pt), square(10.4pt)) #blank]).join()
// Numbered lines to write steps on.
#let steps(n) = range(n).map(i => row[#box(width: .1in, bc(1em, fill: c.green, lh: 1, str(i + 1))) #blank]).join()
// A heading the household finishes itself: "Every ____".
#let fill-heading(body) = [#block(width: 100%, grid(columns: (auto, 1fr), column-gutter: .06in, align: bottom, h3(body), pad(bottom: 1.5pt, line(length: 100%, stroke: .6pt + c.line))))<kys-h3>]

// ---------- boxes ----------
// Inside a box: paragraphs, plain bullets, and whatever else is put there.
#let panel-flow(body, gap: .02in) = {
  let out = ()
  let run = ()
  let its = ()
  for x in parts(body) + (parbreak(),) {
    if x.func() in (list.item, enum.item) { if trim(run).len() > 0 { out.push(par(trim(run).join())); run = () }; its.push(x.body) }
    else if x.func() == parbreak or not is-inline(x) {
      if trim(run).len() > 0 { out.push(par(trim(run).join())) }
      run = ()
      if its.len() > 0 { out.push(bullets(its, gap: gap)); its = () }
      if x.func() != parbreak { out.push(x) }
    } else if its.len() == 0 or x.func() != space { run.push(x) }
  }
  stack(spacing: .04in + .27em, ..out)
}
#let panel(colour, tint, title, body, big: false) = [#block(width: 100%, fill: tint, radius: (right: 2pt),
  stroke: (left: 3pt + colour, rest: if cover { .75pt + c.ink }),
  inset: if big { (left: .17in + 3pt, right: .17in, top: .11in, bottom: .12in) } else { (left: .1in + 3pt, right: .1in, top: .06in, bottom: .065in) }, {
    if title != none { block(below: if big { .04in } else { .02in } + .27em, bc(if big { 14.5pt } else { 1.1em }, tracking: .05em, fill: colour, title)) }
    tx(if big { 11.8pt } else { .94em }, lh: if big { 1.32 } else { 1.27 }, panel-flow(body, gap: if big { .07in } else { .02in }))
  })<kys-box>]
// On the supply sheets the boxes are set larger.
#let big-boxes = page-set == "supply"
#let tip(title, body) = panel(c.green, c.gtint, title, body, big: big-boxes)           // green: a note
#let warn(title, body) = panel(c.orange, c.otint, title, body, big: big-boxes)         // orange: a danger
#let two-weeks(body) = panel(c.blue, c.btint, [For two weeks], body, big: big-boxes)   // blue: the recurring two-week note
// A line of worked arithmetic (inside a box), and the answer in it.
#let sum(body) = block(width: 100%, one-line(bc(1.106em, tracking: .03em, up: false, lh: 1.3, body)))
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
  [#block(width: 100%, stroke: (top: 1pt + c.green), grid(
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
    })))<kys-table>]
}

// ---------- columns ----------
// A column: headings, lists and rows stacked from the top.
#let flow-plain(body, lists: boxes) = {
  let out = ()
  let run = ()
  let its = ()
  for x in parts(body) + (parbreak(),) {
    if x.func() in (list.item, enum.item) { its.push(x.body) }
    else if x.func() == heading or x.func() == parbreak or not is-inline(x) {
      if trim(run).len() > 0 { out.push(pad(y: .03in, par(trim(run).join()))) }
      run = ()
      if its.len() > 0 { out.push(pad(y: .01in, lists(its))); its = () }
      if x.func() == heading { out.push(pad(top: if out.len() == 0 { .03in } else { .085in }, bottom: .03in, h3(x.body))) }
      else if kind-of(x) == "kys-h3" { out.push(pad(top: .1in, x)) }
      else if kind-of(x) == "kys-note" { out.push(pad(y: .025in, x)) }
      else if x.func() != parbreak { out.push(x) }
    } else if its.len() == 0 or x.func() != space { run.push(x) }
  }
  stack(..out)
}
// Two columns side by side. Bullets in them are tick boxes unless lists: says otherwise.
#let cols(first, second, gutter: .17in, lists: boxes) = [#block(width: 100%, grid(columns: (1fr, 1fr), column-gutter: gutter,
  flow-plain(first, lists: lists), flow-plain(second, lists: lists)))<kys-cols>]
#let cross-columns = cols.with(lists: crosses, gutter: .12in)       // two columns of things not to do
#let checklist(body) = [#block(width: 100%, boxes(items(body)))<kys-list>]
// A section of things never to do: an orange heading, and an orange cross on every line under it.
#let never(body) = {
  let hs = parts(body).filter(x => x.func() == heading)
  let title = if hs.len() > 0 { parts(hs.first().body) } else { () }
  let a = title.filter(y => marker(y, "aside"))
  [#block(width: 100%, {
    if hs.len() > 0 { pad(top: .09in, bottom: .03in, h2(trim(title.filter(y => not marker(y, "aside"))).join(), aside: if a.len() > 0 { a.first().value.body }, colour: c.orange)) }
    pad(y: .02in, crosses(items(body)))
  })<kys-section>]
}

// Who to call: a name, a number, and what it is for.
#let contact(name, phone, body) = [#block(width: 100%, inset: (top: .04in, bottom: .045in), stroke: (bottom: .5pt + c.rule), {
  grid(columns: (1fr, auto), column-gutter: .1in, align: bottom,
    bc(1.16em, tracking: .04em, fill: c.green, name), bc(1.24em, weight: 800, tracking: .02em, up: false, phone))
  v(.03in + .26em, weak: true)
  tx(.93em, lh: 1.26, body)
})<kys-contact>]

// ---------- shared text (shared/*.typ), as it prints ----------
// A line of shared text. A link prints as its words: paper has nothing to click.
#let words(nodes) = nodes.map(n => {
  if n.t == "text" { n.s } else if n.t == "b" { strong(words(n.c)) } else if n.t == "i" { emph(words(n.c)) }
  else if n.t == "a" { words(n.c) } else if n.t == "br" { linebreak() } else if n.t == "page" { n.n }
}).join()
#let shared-line(name) = shared(name).filter(b => b.t == "p").map(b => words(b.c)).join(parbreak())
#let vt-alert = shared-line("vt-alert")
#let credit = shared-line("credit")
#let share-alike = shared-line("share-alike")
#let intro = shared("intro").enumerate().map(((i, b)) => [#block(width: 100%, inset: (top: if i == 0 { .02in } else { 0in }, bottom: .05in), tx(1.07em, lh: 1.31, words(b.c)))<kys-lede>]).join()
#let three-questions = {
  let bs = shared("three-questions")
  let title = bs.find(b => b.t == "h")
  let qs = bs.find(b => b.t == "ol")
  let say = bs.find(b => b.t == "p")
  [#block(width: 100%, fill: c.sand, stroke: 1pt + c.green, radius: 3pt, inset: (x: .1in, top: .07in, bottom: .075in), {
    block(below: .025in + .3em, bc(1.14em, tracking: .05em, fill: c.green, words(title.c)))
    grid(columns: (1fr, auto), column-gutter: .12in, align: horizon,
      tx(1.04em, weight: 700, numbered(qs.items.map(words), gap: .03in)),
      block(stroke: (left: .75pt + c.green2), inset: (left: .12in, y: .04in), align(center, tx(1.04em, lh: 1.15, weight: 700, style: "italic", fill: c.orange, words(say.c)))))
  })<kys-box>]
}
#let how-to-use = [#block(width: 100%, numbered(shared("how-to-use").first().items.map(words)))<kys-list>]
#let contents = {
  let entries = shared("contents").first().items.map(e => grid(columns: (.23in, 1fr), align: bottom,
    bc(1.146em, weight: 800, fill: c.green, lh: 1, pg(e.term.map(n => n.s).join())), one-line(words(e.c))))
  [#block(width: 100%, inset: (top: .03in), tx(.96em, grid(columns: (1fr, 1fr, 1.3fr), column-gutter: .1in,
    ..entries.chunks(6).map(col => stack(spacing: .012in + .3em, ..col)))))<kys-list>]
}
#let vermont-numbers = [#block(width: 100%, inset: (y: .03in), grid(columns: (auto, 1fr), column-gutter: .12in, row-gutter: .02in + .2em, align: bottom,
  ..shared("vermont-numbers").first().items.map(e => (box(bc(13pt, weight: 800, tracking: .02em, lh: 1.05, words(e.term))), words(e.c))).flatten()))<kys-list>]
// A check-up list from shared/check-ups.typ, by its heading.
#let checkups(title) = {
  let s = sections("check-ups")
  if title not in s { panic("shared/check-ups.typ has no list headed " + title) }
  boxes(s.at(title).first().items.map(words))
}

// ---------- page 1 ----------
#let first-title(eyebrow, title, art: "groundhog-spot") = [#block(width: 100%, stroke: (bottom: 2pt + c.green),
  grid(columns: (1fr, 1.17in), column-gutter: .1in, align: bottom,
    pad(bottom: .07in, {
      block(below: .04in + .1in, bc(.86em, tracking: .16em, fill: c.orange, lh: 1, eyebrow))
      display(30pt, .92, fill: c.green, title)
    }),
    pad(top: -.12in, right: -.02in, bottom: .02in, picture(art, width: 100%))))<kys-hd>]

// ---------- the cover ----------
#let made-in(body) = block(width: 100%, stroke: (top: 3pt + c.ink), inset: (top: .09in),
  one-line(box(stroke: 1.5pt + c.ink, inset: (x: .09in, top: .058in, bottom: .052in), bc(10.4pt, weight: 800, tracking: .13em, lh: 1, body))))
#let cover-title(body) = pad(top: .1in, left: -.03in, one-line(display(49pt, .87, tracking: -.005em, body)))
#let band(small, big) = pad(top: .13in, x: -.02in, block(width: 100%, fill: c.ink, inset: (x: .1in, top: .09in, bottom: .1in), {
  display(12.5pt, 1, weight: 700, tracking: .2em, fill: c.paper, small)
  v(.035in + 6pt, weak: true)
  one-line(display(27.5pt, 1, tracking: .035em, fill: c.paper, big))
}))
#let cover-line(body) = pad(top: .08in, text(size: 10.4pt, body))
#let art(name, width: 90%) = align(center, picture(name, width: width))
#let bar(web, body) = pad(x: -.02in, block(width: 100%, fill: c.ink, inset: (x: .1in, y: .1in), grid(columns: (auto, 1fr), align: (left + bottom, right + bottom),
  bc(12pt, tracking: .05em, fill: c.paper, up: false, lh: 1, web), bc(7.7pt, weight: 600, tracking: .09em, fill: c.paper, lh: 1, body))))
// The back cover's 911 line.
#let nine-one-one(number, body) = [#block(width: 100%, stroke: (bottom: 3pt + c.ink), inset: (bottom: .06in), grid(columns: (auto, 1fr), column-gutter: .16in, align: bottom,
  display(76pt, .8, tracking: -.01em, number), pad(bottom: .03in, bc(13pt, tracking: .06em, lh: 1.08, body))))<kys-hd>]
#let credits(body) = [#block(width: 100%, stroke: (top: .75pt + c.ink), inset: (top: .06in), {
  set text(size: 8.2pt)
  set par(leading: .3em, spacing: .3em + .04in)
  body
})<kys-credits>]
// The dotted grid to sketch the house on, and the key to the letters marked on it.
#let sketch-grid(across: 29, down: 28) = [#layout(size => {
  let pitch = size.width / across
  block(width: size.width, height: pitch * down, stroke: 1pt + c.ink,
    fill: tiling(size: (pitch, pitch), place(center + horizon, circle(radius: pitch * .05, fill: c.ink))))
})<kys-map>]
#let legend(body) = {
  let es = parts(body).filter(x => x.func() == terms.item)
  [#block(width: 100%, tx(.92em, grid(columns: (1fr, 1fr), column-gutter: .14in, row-gutter: .018in + .28em,
    ..es.map(e => grid(columns: (.2in, 1fr), align: bottom, bc(1.087em, weight: 800, lh: 1, e.term), e.description)))))<kys-list>]
}

// ---------- the supply list: letter sheets, boxes sized for a wet-erase marker ----------
#let sup = (dw: .98in, dbox: .39in, dgap: .11in, tbox: .22in, tick: .32in, dcol: 1.06in)
// The top of a side. The team punches a grommet through the top-left corner of each laminated
// sheet (seen from the front), so on a front the heading starts to the right of it; on a back,
// where that corner is top right, the woodchuck moves to the left and the heading follows it.
#let supply-top(eyebrow, title, art: "groundhog-spot", back: false) = {
  let words = {
    block(below: .05in + 6pt, bc(9pt, tracking: .16em, fill: c.orange, lh: 1, eyebrow))
    pad(bottom: .04in, display(30pt, .95, tracking: .012em, fill: c.green, title))
  }
  let chuck = pad(top: -.2in, picture(art, width: .92in))
  [#block(width: 100%, stroke: (bottom: 2.5pt + c.green), inset: (bottom: .05in),
    if back { grid(columns: (auto, 1fr), column-gutter: .16in, align: bottom, chuck, words) }
    else { grid(columns: (1fr, auto), column-gutter: .1in, align: bottom, pad(left: .44in, words), chuck) })<kys-hd>]
}
#let supply-note(body) = [#block(width: 100%, tx(10.2pt, lh: 1.2, style: "italic", fill: c.soft, body))<kys-supply-note>]
#let supply-how = supply-note(shared-line("supply-how"))
#let supply-own = supply-note(shared-line("supply-own"))
#let supply-row(item, keeps) = grid(columns: (sup.tick, 1fr, sup.dcol), align: horizon,
  square(sup.tbox, weight: 1.1pt, radius: 2pt),
  block(width: 100%, inset: (y: .03in + .07em), stroke: (bottom: .4pt + c.faint), {
    set par(leading: .14em)
    item
    if keeps != none { [ ]; text(size: 9.2pt, style: "italic", fill: K(73%), keeps) }
  }),
  align(right, pad(y: sup.dgap / 2, box(width: sup.dw, height: sup.dbox, stroke: .8pt + K(53%), radius: 2pt, fill: paper))))
#let supply-head(title) = pad(top: .06in, grid(columns: (sup.tick, 1fr, sup.dcol - sup.dw, sup.dw), align: bottom,
  [], block(width: 100%, inset: (bottom: .015in + 2pt), stroke: (bottom: .75pt + c.green2), bc(11.6pt, tracking: .05em, fill: c.green, title)),
  [], align(center, pad(bottom: .015in + 2pt, bc(8.6pt, tracking: .07em, fill: c.grey, [Date])))))
// One section of the supply list, by its heading in shared/supply-list.typ, then some blank rows.
// With no title: a headed run of blank rows.
#let supply-section(title, blank: 0) = {
  let its = if title == none { () } else {
    let s = sections("supply-list")
    if title not in s { panic("shared/supply-list.typ has no section headed " + title) }
    s.at(title).first().items
  }
  mk("supply-section", title: if title == none { [~] } else { title }, blank: blank, rows: its.map(it => {
    // words in italics at the end of the line say how long the item keeps
    let keeps = if it.len() > 1 and it.last().t == "i" { words(it.last().c) }
    let item = if keeps != none { it.slice(0, -1) } else { it }
    while item.len() > 0 and item.last().t == "text" and item.last().s == " " { item = item.slice(0, -1) }
    (words(item), keeps)
  }))
}
// The two columns of a list side. They run to the foot of the sheet: the rows of a column share
// whatever room is left over. (Measured with the sharing switched off, so the spare-room figure is real.)
#let supply-columns(first, second) = {
  let column(body, stretch) = {
    let out = ()
    for x in parts(body) {
      if x.func() == heading { out.push((fixed: true, c: pad(top: .07in, h2(x.body, size: 15pt)))) }
      else if marker(x, "supply-section") {
        out.push((fixed: true, c: supply-head(x.value.title)))
        out += x.value.rows.map(r => (fixed: false, c: supply-row(..r)))
        out += range(x.value.blank).map(_ => (fixed: false, c: supply-row([~], none)))
      }
    }
    for (i, o) in out.enumerate() {
      if stretch and i > 0 and not out.at(i - 1).fixed { v(1fr) }
      block(width: 100%, above: 0pt, below: 0pt, o.c)
    }
  }
  let both(stretch) = grid(columns: (1fr, 1fr), column-gutter: .32in, column(first, stretch), column(second, stretch))
  mk("stretchy", render: stretch => if stretch { block(width: 100%, height: 1fr, above: 0pt, below: 0pt, both(true)) } else { both(false) })
}
#let sheet-foot(start, web, end) = [#block(width: 100%, stroke: (top: .5pt + c.rule), inset: (top: .06in),
  grid(columns: (auto, 1fr, auto), align: (left + horizon, center + horizon, right + horizon),
    bc(7.6pt, weight: 600, tracking: .13em, fill: c.grey, lh: 1, start),
    bc(8.2pt, weight: 600, tracking: .04em, fill: c.grey, up: false, lh: 1, web),
    bc(7.6pt, weight: 600, tracking: .13em, fill: c.grey, lh: 1, end)))<kys-sheet-foot>]
