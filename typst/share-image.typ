// The picture shown when someone shares a link to the site: 1200 x 630 px (exported at 72 px per inch).
#import "kit.typ": *
#let stock = rgb("#f9c995")
#set page(width: 1200pt, height: 630pt, margin: (top: 46pt, right: 40pt, bottom: 0pt, left: 64pt), fill: stock)
#set text(font: body-font, fill: luma(0), fallback: false)
#grid(columns: (1fr, 470pt), rows: 100%,
  {
    block(width: 100%, stroke: (top: 6pt + luma(0)), inset: (top: 16pt),
      box(stroke: 3pt + luma(0), inset: (x: 14pt, top: 9pt, bottom: 8pt), bc(21pt, weight: 800, tracking: .13em, lh: 1)[Local woodchuck know-how from central Vermont]))
    pad(top: 22pt, left: -4pt, display(96pt, .87)[Emergency \ preparedness \ workbook])
    pad(top: 24pt, left: -4pt, box(fill: luma(0), inset: (x: 18pt, top: 18pt, bottom: 20pt), {
      display(23pt, 1, weight: 700, tracking: .2em, fill: stock)[Surviving a]
      v(6pt + 10pt, weak: true)
      display(54pt, 1, tracking: .035em, fill: stock)[Two-week power outage]
    }))
  },
  align(bottom, image("/assets/groundhog-cover.png", width: 100%)))
