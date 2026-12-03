# Emergency Preparedness Workbook

"Know your systems": a household workbook for getting through a two-week power outage. Made in Tunbridge,
Vermont. A half-letter booklet, folded and stapled, that replaces the "Be Prepared" tri-fold pamphlet.
Twenty-four inside pages on six letter sheets, set in 11 pt type, a cover sheet printed in one ink on light
orange stock, and a two-week supply list on two letter-size sheets to laminate.

A collaboration of the town of Tunbridge and the Two Rivers-Ottauquechee Regional Commission (TRORC).
Written by James McGuire, Brenda Field and Ari Lattanzi.

## Build

    ./build                           # the PDFs to ./out and the website to ./site
    ./workbook serve                  # the same, at http://localhost:8080, rebuilt whenever you save a file

Needs Docker and git, and nothing else. Both run one image, `ghcr.io/sadbox/know-your-systems` (the `Dockerfile`:
the generator, Typst and Ghostscript), on this checkout, exactly as CI and the website's deploy do.
Arguments pass through, e.g. `./build -edition "March 2027"`.

`./workbook` runs any of the generator's commands in that image:

| Command | What it does |
|---|---|
| `./workbook pdf` | The six PDFs, into `./out`. |
| `./workbook site` | The PDFs and the website, into `./site`. `./build` is this, with the commit and its date filled in. |
| `./workbook serve` | Builds the website and serves it on this computer only, at http://localhost:8080 (`WORKBOOK_PORT=9000 ./workbook serve` for another port). Save a page file and it rebuilds in a few seconds; refresh the browser to see it. The proof is at `/print-kit/`. A mistake, or a page that no longer fits, is reported in the terminal and the last good build stays up. For looking at a change, not for hosting the site. |
| `./workbook diff OLD` | Compares every PDF in the directory `OLD` with the same one in `./out`, page by page. |
| `./workbook links` | Fetches every web address the print shows. |
| `./workbook facts` | Lists every printed phone number and web address, to re-verify. |

`./workbook pdf -h` and the like list a command's options: `-edition "March 2027"` (the back-cover credit;
default: the `EDITION` file), `-allow-overflow` (while editing: build even if a page does not fit),
and for the website `-site-url https://example.org/` (another address, for the link-preview tags).

The pages are written in [Typst](https://typst.app) markup. Typst sets them from the fonts in
`assets/fonts` and nothing else on the machine, so a page that fits here fits everywhere. The PDFs carry
the commit's date, not the build's, so building a commit twice gives the same files.

The image is tagged from what goes into it (`./image-tag`: the Typst version and a hash of the
`Dockerfile` and the generator's source), so `./workbook` always runs the generator that matches the checkout.
It pulls that tag from GHCR, which needs no login: the package is public. If the tag is not there,
because the `Dockerfile` or the Go code has changed here, it builds the image from the checkout instead,
which takes a minute the first time. `.github/workflows/image.yaml` publishes it on merge.

To update Typst: move the `typst` image's version and digest in the `Dockerfile`. Dependabot proposes it in a
pull request of its own, which a person merges after reading its visual diff.
CI builds the workbook with the new image and the visual diff shows what it changed. Ghostscript comes
from Debian at whatever version it has when the image is built: it measures and draws pages, and never
moves type on one.

Without Docker, `go run . pdf` does the same with Go (the version in `go.mod`), Typst (the version in
the `Dockerfile`) and Ghostscript installed (`brew install typst ghostscript`). No Go dependencies outside
the standard library.

| File | What it is |
|---|---|
| `out/know-your-systems-cover.pdf` | Cover. One letter sheet, two sides: outside (back, front) and inside (Know your town, Home map). Black toner only: the build measures it and fails if any side takes colour. |
| `out/know-your-systems-interior.pdf` | Inside pages laid out as printer spreads. Six letter sheets, twelve sides. Full color. |
| `out/know-your-systems-supply-list.pdf` | The laminated two-week supply list: two sheets, four sides. Sheet 1: food and water, with the outage bucket and the two-week note, then the Medical and Household lists. Sheet 2: Hardware list, then the safety notes, fuel and "Anything else". A date box for each item, and blank rows at the end of every section. |
| `out/know-your-systems-proof.pdf` | Every booklet page in reading order at 5.5 x 8.5 in, for review on screen, in screen colours (RGB). Cover pages are tinted light orange here to suggest the stock; the cover PDF itself has no tint. |

### Colour

In the three files the team prints from (cover, interior, supply list), text and rules are written as
black toner and nothing else, so they print solid and take no colour toner. The cover is black toner
alone. Nothing is grey: a printer makes grey by breaking black into dots, which roughens small type and
thin lines. So all type is the one black, set apart by size and italics, and a line that should read as
light is a thin solid one (`lines` in `typst/kit.typ`, in whole dots of a 600 dpi printer).

The green, orange and blue headings, the tinted boxes and the woodchuck are screen colours, as in every
other file, and the printer mixes its own toners for them. The files people read on a screen or print
at home (the proof and the home-print edition) are screen colour throughout, which every viewer
shows the same way.

That split comes from test prints on the team's laser printer over AirPrint (November 2026). With the
colours written as fixed toner amounts too, they came out dark and the orange brown: the amounts were a
formula's, not that printer's, and the print path gives no say in how the printer converts them. Left as
screen colours, the printer converts them as it is built to. Black written as toner printed blacker than
the dark grey the screen files then used, so it stayed, and every edition's type is now full black.

The palette is one table at the top of `typst/kit.typ`.

Typst writes a CMYK colour as toner amounts and nothing else, but tags a grey or a PNG as screen
colour, which a printer may build from all four toners. So in the print files black is a
CMYK colour, and the cover's drawing is the black-only copy `art/prep_art.py` makes
(`assets/groundhog-cover-cmyk.jpg`). For the same reason the cover and interior are imposed by Typst
straight from the page files, not stitched from page PDFs: Typst wraps a placed PDF page in screen colour.

## Checks

- **Every page fits:** every build fails if a page's content is too tall, or if something that has to
  stay on one line is too wide for its place (a form row, a contents entry, a line of arithmetic, a
  cover line), naming the page. It also prints how much spare room each page has. A table cell with
  too many words wraps and makes its row taller, which counts toward the page's height.
- **Spare room is shared, not swallowed:** every build fails if one part of a page has taken all of
  the page's spare room for itself (see Edit, below).
- **The supply list's columns end level:** every build fails if one column of a side ends a whole row
  or more above the other, naming the side and the short column.
- **Every character prints:** the build fails on a character the fonts cannot draw, instead of printing
  an empty box. Typst checks this when asked for a PDF/A file, which it can only write in screen
  colour, so the check rides on the screen-colour run of every page (the same words as the print).
- **Toner:** every build prints how much of each toner (C, M, Y, K) every printed side takes, as a
  percentage of the sheet, and what one copy comes to in "pages at 5% coverage", the unit a cartridge's
  yield is rated in. It fails if the cover takes any colour. Black is the file's own amount. C, M and Y
  are an estimate: the colours are screen colours, which Ghostscript (`ink_cov`) turns into toner with a
  general-purpose profile and every printer turns its own way. Good for comparing editions and
  estimating cost, not a promise of what one printer lays down.
- **What a change does to the pages:** on every pull request, ci.yaml's `visual-diff` job builds the base
  branch and the PR, compares every PDF page by page, and lists the changed pages in the job summary,
  with pictures (old, new, changes in red) in the run's `page-diff` artifact. Locally:
  `./workbook diff <other checkout>/out` after `./build`.
- **The printed web addresses:** `.github/workflows/checks.yaml` fetches every one on the 1st of the month
  (`./workbook links`); a site that turns automated checks away, or answers only over http, is a warning.
- **The facts, yearly:** on September 1st the same workflow opens an issue listing every printed phone
  number and web address as a checklist for a person to re-verify before the fall reprint (`./workbook facts`).
- **The site:** knowyoursystems.org is a Synthetic Monitoring website check in homelab-configs
  (`tofu/monitoring/synthetics.tf`), with the other sites' "website down" alert.


## The home-print edition and the website

    ./workbook site                                # the PDFs and the website, to ./site, for https://knowyoursystems.org/
    ./workbook site -site-url https://example.org/ # the same, for another address (used in the link-preview tags)

One more PDF is built for anyone to print on a desk printer. The website offers only this one:

| File | What it is |
|---|---|
| `out/know-your-systems-workbook-letter.pdf` | Every booklet page in reading order, enlarged 1.28x onto its own portrait letter page (about 14 pt type), then the supply list worded for pencil on plain paper instead of a wet-erase marker on a laminated sheet. Print single- or double-sided; nothing to fold or staple. |

The wording differences are marked in the page files: `#kit[…]` prints in the printed kit only and
`#home-only[…]` in the home-print edition only. They cover pencil instead of a wet-erase marker on the
supply list, the supply list's name on the Food page, and page names ("the Know your town page") where
the booklet says "inside the front cover". The build fit-checks both home editions too.

`./workbook site` writes a static website to `./site` (`-to` names another directory): `index.html` (the landing page and downloads), `downloads/`
and `assets/`. The site is only a place to get the PDFs. Nothing is filled in online: the workbook has to work when the
power and the internet are out.
`.github/workflows/pages.yaml` builds it on GitHub's runner and publishes it to https://knowyoursystems.org/
on every push to `main`; `site/` and `out/` are not committed. For a new edition, change `EDITION`. The text it shares with the booklet (the
intro, the three questions, how to use it, the contents, the Vermont numbers, VT-Alert, the credit) is the
booklet's own, in `shared/text.toml`: Typst reads the file for the print and hands the same file to the
site writer, and `templates/site.html` lays it out (`{{stars …}}` turns a line of it into HTML). Only
the surrounding web wording is in `templates/site.html`. Styles are `templates/site.css`.
Every print file (the cover, interior, laminated list, proof and the two letter-size files) is on the print
kit, https://knowyoursystems.org/print-kit/ (`kitPath` in site.go), linked from the landing page's "Make
copies for your town". It has the paper and tools we use, how to print and bind the booklet, and the
commit the files were built from. Its old unlisted address, `/kit-8db13109/`, forwards there.

## Print

The print kit page (`site-kit` in `templates/site.html`) is the full how-to; keep the two in step.

1. Cover: black ink on 67 lb vellum bristol in any light color (we usually use light orange), landscape,
   actual size (no "fit to page"). Most printers can't duplex cover stock, so print it from the manual
   tray one side at a time: page 1 (outside), then turn the sheet over **on its short edge** and print
   page 2 (inside). Test one sheet: "Know your town" should back the front cover, right way up.
2. Interior: full color on 28 lb bright white with a little tooth for pencil, acid-free (we use Staples
   Premium Bright White 28 lb), landscape, two-sided, **flip on short edge**, actual size. This weight
   normally goes through automatic duplex.
3. Score the cover down the middle with a creaser and fold it on the score.
4. Stack the six interior sheets in the order they print (page 24 | 1 on the outside, 12 | 13 in the middle),
   fold them and nest them in the cover. Drape the folded booklet over the saddle of a saddle stapler
   ([Bostitch B440SB](https://bostitchoffice.com/booklet-stapler-black.html)) and put two staples through the fold, about 2 in from the top and bottom.
5. Trim the open edge square on a guillotine cutter, fold against the back fence, taking off 1/8 to 3/16
   in: the inside sheets creep out past the cover there. Pages keep 0.54 in of margin on that edge, 0.16
   in more than at the fold (`trim-allowance` in `typst/page.typ`, the middle of that cut), so the trim
   cuts nothing printed and what is left of the page looks centered.

All content sits at least 0.3 in from the sheet edges, so an ordinary office printer will not clip it.

## The laminated supply list

Two letter sheets travel with the booklet. The supply list is on these sheets only; the booklet does not
repeat it. The check-up lists are in the booklet only (pages 12, 20 and 21).

1. Print `know-your-systems-supply-list.pdf` in full color on the same 28 lb paper, portrait, two-sided, **flip on long edge**,
   actual size. Pages 1 and 2 make sheet 1; pages 3 and 4 make sheet 2.
2. Laminate each in a matte letter pouch (9 x 11 1/2 in), not glossy: matte takes a wet-erase marker
   better. Nothing needs trimming.
3. Set a 3/8 in self-piercing grommet on the target printed in the top-left corner of each sheet's
   front, and put the two sheets on a metal ring. The corner is kept clear on both sides for a flange
   up to 0.8 in across (`grommet` in `typst/kit.typ`).
4. Hand them out with a wet-erase marker. People tick a box and write the date they bought or replaced
   the item; a damp cloth clears it.

Each list side is three columns: tick boxes, words, date boxes. The rules run under the words only, so no
rule comes near a box. The `sup` line in `typst/kit.typ` sets the sizes:

| Value | What it sets | Now |
|---|---|---|
| `dw`, `dbox` | outside width and height of a date box | 0.98 x 0.39 in |
| `dgap` | clear space between one date box and the next; a one-line row is `dbox` + `dgap` tall | 0.11 in |
| `tbox` | outside size of a tick box | 0.22 in |
| `tick`, `dcol` | width kept for the tick box and for the date box | 0.32 in, 1.06 in |

Every section ends with blank rows for the household's own items: the `blank:` number on its
`#supply-section(supply-list.food, blank: 2)` line in `pages/supply-*.typ`.

Every row is the same height on every side, so the date boxes line up across the sheets. The blank rows
at the end of each section are what bring a side's two columns out even and close to the foot. The
build prints the spare room for each side: when a side shows 0.5 in or more, one more blank row will fit
in each column; when the build says a side is too tall, take a blank row out. The build also fails if
one column of a side ends a whole row or more above the other, and says which, so adding or dropping an
item cannot leave the two uneven unnoticed.

Sections are placed so the columns come out even, and so the list opens and closes sensibly: the outage
bucket heads the second column of sheet 1's front, with the two-week note at its foot; fuel sits on the
last side under the safety notes (flame, stoves, chainsaws), beside the rows for anything else; and the
vehicle kit sits under tools on sheet 2.

## The lists and the shared text

`shared/` holds what more than one page uses:

- `shared/supply-list.typ`: the supply lists, which print on the laminated supply list. Each block
  (`#let food = [` … `]`) is a section: its heading (`== Food`), then one `- ` line per item. Words in
  `_italics_` at the end of a line say how long it keeps.
- `shared/check-ups.typ`: the check-up lists, which print in the booklet (pages 12, 20 and 21). One block
  per list, one `- ` line per thing to tick off.
- `shared/text.toml`: the text the booklet shares with the website (the intro, the three questions, how
  to use it, the contents, the Vermont numbers, VT-Alert, the credit) and the lines under the supply
  list's title. Plain words between quotes; `*stars*` around words make them bold, and that is the only
  markup. On the website a web address in it becomes a link by itself.

To add an item, add a line. The sheets are laid out in `pages/supply-*.typ`, which name the blocks.

## Edit

Every page is its own file in `pages/`, written in Typst markup: plain text, with `*bold*`, `_italics_`,
`== A heading` and `- a list line`, plus a short named piece for each thing a form needs. No HTML or CSS.
Colours, type sizes and spacing live in `typst/kit.typ` and nowhere else.

    #title[Water][Most Vermont wells need electricity. No power, no water.]

    #row[The main water shutoff is #blank]
    #row[Well and pump service #blank phone #blank-long]
    #options[Does it need electricity? #cb[yes] #cb[no, it is gravity-fed]]

    == How much to store for two weeks
    #note[*One gallon a person a day is the bare minimum.* Plan on 2 if you can.]

    #tip[The bathtub math][Say the tub holds 50 gallons and four people live here.]

- Page order is `pages/order.txt`, one file name per line. The count must be a multiple of 4.
- `#title[Title][The line under it]` makes the page's title block, with its number.
- `#row[…]` is one row of a form, on one line. `#blank` is a line to write on that stretches to fill
  the row; `#blank-tiny`, `#blank-short`, `#blank-medium` and `#blank-long` are fixed widths.
  `#cb[yes]` is a tick box and the words that go with it (`#cb[]` for a box alone). `#gap` adds a little
  room between two parts. `#bigrow[…]` is the bold row for arithmetic.
  `#stretch` is empty room that takes whatever the row has left, so what follows it ends at the right.
  `#leader` draws a thin line at mid-height from a name to what follows it (`Fire department #leader phone
  #blank-long`): it ties the two together without looking like a place to write.
- `#options[…]` is a row of choices, which wraps like a sentence when it is long; each tick box keeps its
  words with it.
- `#pg("water")` prints that page's number, so cross references survive reordering.
- Boxes all share one build, a tinted panel with a bar down the left, and differ only in colour:
  `#tip[Title][…]` (green, a note), `#warn[Title][…]` (orange, a danger) and `#two-weeks[…]` (blue, the
  recurring two-week note). Inside a box, `#sum[… #answer[56 gallons]]` sets a line of worked arithmetic.
  Use a box for a note that sits beside something the reader fills in.
- Advice that stands on its own is a heading and a list: `== Always`, then `- ` lines. Each line gets a
  green tick. For a list of things never to do, wrap the heading and its lines in `#never[…]`: orange
  heading, an orange cross on every line. Orange always means "never". `#never(aside: [a short note])[…]`
  sets the note at the right end of the heading's rule.
- `#section[…]` around a heading and the lines under it keeps them together: the page's spare room goes
  around the section, not between the heading and its list.
- `#checklist[…]` turns `- ` lines into tick boxes; `#checklist(check-ups.every-fall)` prints a list from
  `shared/check-ups.typ`. `#own-rows(3)` adds blank tick-box rows for the household's own items, and
  `#fill-heading[Every]` is a heading the household finishes itself.
- `#form-table(columns: …, header: …, …)` is a table with write-in cells; `blank-rows: 4` adds empty rows.
  A cell written `tick` is a tick box in the middle of the cell.
  The first column's heading sits at its left, the last one's at its right, and any between are centred;
  `centred[Page]` centres a heading wherever its column is.
- `#cols[…][…]` sets two columns (`=== ` lines head them; `- ` lines are tick boxes). `#steps(6)` is
  numbered lines to write on. `#note[…]` is a line of smaller text. `#contact[Name][Number][…]` is an
  entry on the Who to call page.
- `#kit[…]` and `#home-only[…]` are words for the printed kit or the home-print edition only.
- Spare room on a page is shared out between its parts automatically. To send it all to one place
  instead, put `#grow` there.
- Phone numbers never break across two lines; nothing needs marking.
- Two characters need a backslash in front of them to print as themselves: `\@` and `\$` (as in
  `info\@knowyoursystems.org` and `\$200`). A line that starts with `//` is a note to editors and does
  not print.
- The fonts hold Latin letters, figures and common signs (½ × ÷ ° ·). The build fails on a character
  they lack, naming the character and, in a page file, its line.
- Type size for the booklet is one number: `body-size` in `typst/page.typ` (11 pt now). Every text size
  written in `em` in `typst/kit.typ` scales with it; write-in rows, page numbers and page titles do not.
  Raise it and the build tells you which pages no longer fit.
- The trim is one number too: `trim-allowance` in `typst/page.typ`, an estimate of how much your cutter
  takes off the booklet's open edge (ours takes 2/16 to 3/16 in, so it is the middle of the two). Each
  page keeps that much more margin at the open edge than at the fold, so the type sits centered on the
  page the cut leaves. Measure a few trimmed copies and change it for another cutter, another paper or
  a thicker booklet. Nothing reflows; the build stops if it would leave under 0.3 in at the fold. The
  cut is also written out in two places, which do not read the setting: step 5 under Print above, and
  the trim step on the print kit page (`templates/site.html`). Change them to match.

A mistake in a page file stops the build with the file, the line and what is wrong. The build measures
every page and **fails if anything is too tall for its page or a row runs off the side**, naming the page.

The kit is built from what Typst documents: show and set rules, boxes, blocks and grids. Nothing reads a
page's content apart, so a page is laid out as Typst lays out any document. One rule holds it together:
between a page's own parts the space is a share of the page's spare room, and every block the kit makes
(`blk`) sets that back to nothing inside itself. A new piece in the kit should be built from `blk` or
`part`, never a bare `block`, or it will take the page's spare room for itself and push what follows off
the page. The build checks for that: two marks at the end of each page are a share of its spare room
apart, and if they land on the same spot the build fails, naming the page. (The front cover gives all
its spare room to one place with `#grow`, so it has no shares to check.)

## Pieces

    pages/             every page, one file each, and order.txt
    shared/            text the website shares with the booklet (text.toml), and every list
    typst/kit.typ      everything a page can use, and the look of all of it
    typst/page.typ     turns a page file into a finished page, and measures it
    typst/pages.typ    sets the pages: one by one, or imposed on the printer's sheets
    typst/stitch.typ   places finished pages into the proof and the home-print workbook
    typst/content.typ  what is being built, the page order and the shared text
    main.go            the generator: runs Typst and Ghostscript, checks fit and toner
    serve.go           workbook serve: the site on this computer, rebuilt on save
    shared.go          reads the shared text for the website
    site.go            the website writer
    checks.go          the visual diff, the link check and the facts checklist
    templates/         the website's pages and stylesheet
    assets/fonts/      Atkinson Hyperlegible (text) and Barlow Condensed (headings), both SIL Open Font License:
                       one set of .ttf files (the Latin subsets), for the print and the website alike
    assets/*.png       the illustrations
    assets/groundhog-cover-cmyk.jpg  the cover drawing as black toner alone, for the cover the team prints from
    art/               the source illustration and prep_art.py, which makes the pictures in assets/
    Dockerfile         the one image everything is built with; ./workbook runs it, ./image-tag names it
    AGENTS.md          what an AI coding assistant, or a new contributor, should know before changing anything

The cover illustration is from a photograph by James McGuire. To swap it, replace
`art/groundhog-source.png` (black ink on a transparent or white background) and run
`uv run art/prep_art.py`, then rebuild. It also makes the website icons in `assets/site/`.

## License

There are two kinds of thing in this repository, what people read and the code that produces it, and
each has its own license.

**The workbook, the supply list and the website's content: CC BY-SA 4.0.** Their wording (`pages/`,
`shared/` and the words of the website's two pages in `templates/site.html`), the cover illustration
and its source photograph (`assets/`, `art/`) and the PDFs built from them are licensed by their
authors under
[Creative Commons Attribution-ShareAlike 4.0 International](https://creativecommons.org/licenses/by-sa/4.0/)
(`LICENSE-CC-BY-SA`). You may copy, print, hand out and change them, for any purpose, as long as you:

- credit the authors, as the back cover's credit does;
- name the license and link to it, and say so if you changed anything;
- put the same license on your version if you hand it on, so the next town can do what you did.
  (A version you keep to yourself owes nobody anything.)

**The code: MIT.** The Go code, the Typst code in `typst/`, the scripts, the Dockerfiles, the
workflows, and the website's stylesheet and the markup of its template (the tags and the template
logic, not the words between them) are MIT-licensed (`LICENSE`). Use them for anything, including a
document that has nothing to do with this one. Keep the `LICENSE` file (the
copyright notice and the permission notice) with every copy, of all of it or a substantial part.

Why two: Creative Commons licenses are written for words and pictures and are not meant for software,
and MIT is a software license that says nothing about sharing a booklet alike. In practice:

- An edition for your town, with your wording, built with this code: the booklet stays CC BY-SA 4.0.
  Keep our credit, add yours, and keep the license line on the back cover and the supply list. A
  website for it that keeps our pages' words stays CC BY-SA 4.0 too: keep the license line in its footer.
- The code alone, for a different document with none of our wording or artwork: only MIT applies,
  and your document is yours to license.

This is a summary. The two license files are what count. The fonts in `assets/fonts/` carry their own
SIL Open Font License.
