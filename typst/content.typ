// Reading content: what is being built, the page order, and the walk over a piece of markup that
// both the print (kit.typ) and the website (through `export`, below) are made from.

// ---------- what is being built (the generator sets these with --input) ----------
#let home = sys.inputs.at("for", default: "kit") == "home"        // the home-print edition: loose letter pages, pencil
#let page-set = sys.inputs.at("set", default: "interior")           // which pages: cover, interior or supply
#let cover = page-set == "cover"                                    // cover pages: one ink
#let colour-model = sys.inputs.at("colour", default: "cmyk")        // cmyk for the print files, rgb for screen and home printing
#let layout-name = sys.inputs.at("layout", default: "pages")        // pages: one to a page; sheets: as the printer's sheets
#let edition = sys.inputs.at("edition", default: "DRAFT")
#let cc-by-sa = sys.inputs.at("cc-by-sa", default: "false") == "true"

// ---------- page order and cross references ----------
// pages/order.txt lists the interior pages, one file name per line, in the order they print.
#let order = read("/pages/order.txt").split("\n").map(l => l.trim()).filter(l => l != "" and not l.starts-with("#"))
// The number of the page whose file is pages/<name>.typ, so cross references survive reordering.
#let pg(name) = {
  let i = order.position(x => x == name)
  if i == none { panic("pg: pages/order.txt has no page named " + name) }
  str(i + 1)
}

// ---------- walking content ----------
#let mk(kind, ..f) = metadata((kys: kind, ..f.named()))
#let marker(x, kind) = x.func() == metadata and type(x.value) == dictionary and x.value.at("kys", default: none) == kind
#let seq = ([a] + [b]).func()
#let space = [ ].func()
// The parts of a piece of content, with nested sequences opened up.
#let parts(body) = if body == none { () } else if body.func() == seq { body.children.map(parts).flatten() } else { (body,) }
// The plain words of a piece of content, for messages.
#let plain(x) = {
  if x == none { "" } else if type(x) == str { x } else if x.func() == text { x.text } else if x.func() == space { " " } else if x.has("children") { x.children.map(plain).join("") } else if x.has("body") { plain(x.body) } else { "" }
}
#let kind-of(x) = { let l = x.at("label", default: none); if l == none { none } else { str(l) } }
#let inline-funcs = ("text", "space", "strong", "emph", "link", "smartquote", "linebreak", "symbol", "h", "box", "sub", "super", "underline")
#let is-inline(x) = repr(x.func()) in inline-funcs
#let trim(xs) = {
  let xs = xs
  while xs.len() > 0 and xs.first().func() == space { xs = xs.slice(1) }
  while xs.len() > 0 and xs.last().func() == space { xs = xs.slice(0, -1) }
  xs
}
// The items of the bullet or numbered list written in body.
#let items(body) = parts(body).filter(x => x.func() in (list.item, enum.item)).map(x => x.body)

// ---------- shared text (shared/*.typ): plain markup, read into plain data ----------
// Words in a line: text, *bold*, _italic_, links, line breaks and page references. Anything else
// stops the build, so the print and the website can never show a shared block differently.
#let inl(body, from) = trim(parts(body)).map(x => {
  if x.func() == text or repr(x.func()) == "symbol" { (t: "text", s: x.text) }
  else if x.func() == space { (t: "text", s: " ") }
  else if x.func() == strong { (t: "b", c: inl(x.body, from)) }
  else if x.func() == emph { (t: "i", c: inl(x.body, from)) }
  else if x.func() == link { (t: "a", href: x.dest, c: inl(x.body, from)) }
  else if x.func() == linebreak { (t: "br") }
  else if marker(x, "page") { (t: "page", id: x.value.id, n: x.value.n) }
  else { panic("shared/" + from + ".typ: " + repr(x.func()) + " is not supported in shared text") }
})
// Blocks: paragraphs (p), headings (h), bullet lists (ul), numbered lists (ol), term lists (dl).
#let blocks(body, from) = {
  let out = ()
  let run = ()
  for x in parts(body) + (parbreak(),) {
    let k = if x.func() == list.item { "ul" } else if x.func() == enum.item { "ol" } else if x.func() == terms.item { "dl" } else { none }
    if k != none {
      let item = if k == "dl" { (term: inl(x.term, from), c: inl(x.description, from)) } else { inl(x.body, from) }
      if out.len() > 0 and out.last().t == k and trim(run).len() == 0 { out.last().items.push(item) } else {
        if trim(run).len() > 0 { out.push((t: "p", c: inl(run.join(), from))) }
        out.push((t: k, items: (item,)))
      }
      run = ()
    } else if x.func() == parbreak or x.func() == heading {
      if trim(run).len() > 0 { out.push((t: "p", c: inl(run.join(), from))) }
      run = ()
      if x.func() == heading { out.push((t: "h", level: x.depth, c: inl(x.body, from))) }
    } else { run.push(x) }
  }
  out
}
#let shared-scope = (
  pg: name => mk("page", id: name, n: pg(name)),
  edition: edition,
  kit: body => if home { [] } else { body },
  home-only: body => if home { body } else { [] },
)
#let shared(name) = blocks(eval(read("/shared/" + name + ".typ"), mode: "markup", scope: shared-scope), name)
// A shared list file split at its headings: (title: (blocks under it)).
#let sections(name) = {
  let out = (:)
  let cur = none
  for b in shared(name) {
    if b.t == "h" { cur = b.c.map(n => n.at("s", default: "")).join(); out.insert(cur, ()) }
    else if cur != none { out.at(cur).push(b) }
  }
  out
}
// What the website's Go code reads (typst eval): the shared blocks and the page count.
#let export = (
  pages: order.len(),
  order: order,
  blocks: ("intro", "three-questions", "how-to-use", "contents", "vermont-numbers", "vt-alert", "credit", "share-alike").map(n => (n, shared(n))).to-dict(),
)
