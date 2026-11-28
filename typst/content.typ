// What is being built, the page order, and the text the pages share.

// ---------- what is being built (the generator sets these with --input) ----------
#let home = sys.inputs.at("for", default: "kit") == "home"        // the home-print edition: loose letter pages, pencil
#let page-set = sys.inputs.at("set", default: "interior")           // which pages: cover, interior or supply
#let cover = page-set == "cover"                                    // cover pages: one ink
#let toner-black = sys.inputs.at("black", default: "toner") == "toner"  // black and grey as black toner amounts (the print files), or as screen colour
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

// ---------- shared text ----------
// shared/text.toml: plain words, shared with the website (shared.go reads the same file).
#let shared = toml("/shared/text.toml")
// A line of it as it prints: *stars* make words bold, and {edition} is the edition.
#let words(s) = s.replace("{edition}", edition).split("*").enumerate().map(((i, part)) => if calc.odd(i) { strong(part) } else { part }).join()
// The lists: one named block each (shared/supply-list.typ, shared/check-ups.typ).
#import "/shared/supply-list.typ" as supply-list
#import "/shared/check-ups.typ" as check-ups
