// Turns a page file into one finished page: lays its parts out top to bottom, shares the spare
// room between them, and reports how much room was left (<fit>) and any row too wide (<wide>).
#import "kit.typ": *

// The body type size: 11 pt in the booklet, 10 pt on the outside of the cover, 11.3 pt on the sheets.
#let body-size(p) = if p.kind == "sheet" { 11.3pt } else if p.id in ("front-cover", "back-cover") { 10pt } else { 11pt }

#let cover-pages = ("front-cover", "know-your-town", "home-map", "back-cover")
#let supply-pages = ("supply-1-front", "supply-1-back", "supply-2-front", "supply-2-back")
#let page-list = {
  if page-set == "cover" { cover-pages.enumerate().map(((i, id)) => (id: id, kind: "cover", num: none, left: calc.odd(i))) } else if page-set == "supply" { supply-pages.map(id => (id: id, kind: "sheet", num: none, left: false)) } else { order.enumerate().map(((i, id)) => (id: id, kind: "interior", num: i + 1, left: calc.odd(i))) }
}

// space above and below each kind of part
#let margins = (
  hd: (0in, .07in), h2: (.09in, .03in), h3: (.07in, .025in), p: (.04in, .04in), note: (.025in, .025in),
  row: (0in, 0in), box: (.08in, .02in), table: (.03in, 0in), list: (.02in, .02in), cols: (0in, 0in), contact: (0in, 0in),
  lede: (0in, 0in), credits: (.06in, 0in), map: (.05in, .04in), supply-note: (.07in, .02in), sheet-foot: (.1in, 0in),
)
// the same on a supply sheet, where the boxes are set larger
#let sheet-margins = (h2: (.07in, 0in), box: (.16in, 0in))

// The parts of a page, in order: each (k: kind, c: content).
#let units(body, p) = {
  let out = ()
  let run = ()
  let its = ()
  let numbered-list = false
  for x in parts(body) + (parbreak(),) {
    if x.func() in (list.item, enum.item) {
      if trim(run).len() > 0 { out.push((k: "p", c: par(trim(run).join()))); run = () }
      numbered-list = x.func() == enum.item
      its.push(x.body)
    } else if x.func() == space { if its.len() == 0 { run.push(x) } }
    else if is-inline(x) and its.len() == 0 { run.push(x) }
    else {
      if trim(run).len() > 0 { out.push((k: "p", c: par(trim(run).join()))) }
      run = ()
      if its.len() > 0 { out.push((k: "list", c: if numbered-list { numbered(its) } else { ticks(its) })); its = () }
      if x.func() == parbreak { }
      else if is-inline(x) { run.push(x) }
      else if x.func() == heading and x.depth == 1 { out.push((k: "hd", title: x.body, sub: none)) }
      else if x.func() == heading and x.depth == 2 {
        let ps = parts(x.body)
        let a = ps.filter(y => marker(y, "aside"))
        out.push((k: "h2", c: h2(trim(ps.filter(y => not marker(y, "aside"))).join(), aside: if a.len() > 0 { a.first().value.body }, size: if p.kind == "sheet" { 15pt } else { 1.28em })))
      }
      else if x.func() == heading { out.push((k: "h3", c: h3(x.body))) }
      else if marker(x, "subtitle") and out.len() > 0 and out.last().k == "hd" { out.last().sub = x.value.body }
      else if marker(x, "grow") { out.push((k: "grow")) }
      else if marker(x, "stretchy") { out.push((k: "stretchy", render: x.value.render)) }
      else {
        let k = kind-of(x)
        out.push((k: if k != none and k.starts-with("kys-") { k.slice(4) } else { "block" }, c: x))
      }
    }
  }
  out.map(u => if "title" in u { (k: "hd", c: hd(p.num, u.title, u.sub)) } else { u })
}

// Lays the parts out. On a booklet page the spare room is shared between the parts (never between a
// heading and what it heads); #grow takes all of it instead. stretch: false gives the natural height.
#let lay(us, p, stretch: true) = {
  let share = p.kind != "sheet" and not us.any(u => u.k == "grow")
  let prev = none
  for (i, u) in us.enumerate() {
    if u.k == "grow" { v(1fr); prev = "grow"; continue }
    if "render" in u { (u.render)(stretch); prev = u.k; continue }   // it takes the room left on the sheet
    let c = u.c
    let (mt, mb) = if p.kind == "sheet" and u.k in sheet-margins { sheet-margins.at(u.k) } else { margins.at(u.k, default: (0in, 0in)) }
    if u.k == "h2" and prev == "hd" { mt = .03in }
    if u.k == "box" and prev in ("hd", "h2") { mt = .04in }
    if u.k == "note" and prev in ("row", "h2", "h3") { mt = 0in }
    if i > 0 and share and prev not in ("hd", "h2", "h3", "grow") { v(1fr) }
    block(width: 100%, above: 0pt, below: 0pt, inset: (top: mt, bottom: mb), c)
    prev = u.k
  }
}

#let footer(p) = block(width: 100%, above: 0pt, below: 0pt, inset: (top: .06in), stroke: (top: .5pt + c.rule), {
  let label = bc(.72em, weight: 600, tracking: .13em, fill: c.grey, lh: 1)[Emergency preparedness workbook]
  let pn = bc(10.5pt, weight: 800, fill: c.green, lh: 1, str(p.num))
  if p.left { grid(columns: (auto, 1fr), align: (left + horizon, right + horizon), pn, label) }
  else { grid(columns: (1fr, auto), align: (left + horizon, right + horizon), label, pn) }
})

// One finished page.
#let render(p) = {
  let sheet = p.kind == "sheet"
  let inset = if sheet { (top: .38in, bottom: .3in, x: .46in) }
    else if p.id == "front-cover" { (top: .42in, bottom: .4in, x: .45in) }
    else if p.left { (top: .4in, bottom: .3in, left: .42in, right: .5in) }
    else { (top: .4in, bottom: .3in, left: .5in, right: .42in) }
  block(width: if sheet { 8.5in } else { 5.5in }, height: if sheet { 11in } else { 8.5in }, clip: not sheet, breakable: false, spacing: 0pt, inset: inset, {
    set text(font: body-font, size: body-size(p), fill: c.ink, top-edge: .8em, bottom-edge: -.2em, hyphenate: false, fallback: false, lang: "en")
    set par(leading: if sheet { .2em } else { .28em }, spacing: .28em + .08in)
    set block(spacing: 0pt)
    show: unbroken
    let us = units(include "/pages/" + p.id + ".typ", p)
    let foot = if p.kind == "interior" { footer(p) }
    layout(size => {
      let fh = if foot == none { 0pt } else { measure(width: size.width, foot).height + .06in }
      let room = size.height - fh
      // The natural height: the 1fr spacers that share out spare room measure as zero.
      let used = measure(width: size.width, block(width: 100%, lay(us, p, stretch: false))).height
      [#metadata((page: p.id, spare: (room - used) / 1in))<fit>]
      block(width: 100%, height: room, lay(us, p))
      if foot != none { v(.06in); foot }
    })
  })
}
