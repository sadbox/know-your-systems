# AGENTS.md

For AI coding assistants, and for people, working in this repository. The README has the full detail;
this is what to know before changing anything.

## What this is

A printed emergency preparedness workbook (a stapled booklet and a laminated supply list) and the
website that offers it. Typst sets the pages. A small Go program (standard library only) runs Typst and
Ghostscript, checks the result, and writes the website. All of it runs in one container, so the only
things to install are Docker and git.

## Run it

| Command | What it does |
|---|---|
| `./workbook serve` | The website and every PDF at `http://localhost:8080`, rebuilt each time a file is saved |
| `./build` | PDFs into `out/`, the website into `site/`, exactly as CI builds them |
| `./workbook pdf` | Only the PDFs |
| `./workbook diff <other checkout>/out` | Which pages changed against another build, with pictures |
| `./workbook links`, `./workbook facts` | Check every printed web address; list every printed phone number and address |

Tests run in the image's own Go, not the machine's:
`docker build --target test -t workbook-test . && docker run --rm workbook-test go test -race ./...`

Do not install Typst, Go or fonts on the machine to get a build working. If the container cannot build
it, the change is wrong.

## Where things are

| Path | What is in it |
|---|---|
| `pages/*.typ` | One file per page: its words, and named pieces from the kit. `pages/order.txt` is the page order |
| `shared/text.toml` | Text the booklet shares with the website: plain strings, `*stars*` for bold, no markup |
| `shared/*.typ` | Lists used on more than one page (the supply list, the seasonal check-ups) |
| `typst/kit.typ` | Every piece a page can use, and all of the design: colours, sizes, spacing |
| `typst/page.typ`, `typst/pages.typ` | How a page file becomes a page, and how pages are laid on sheets |
| `templates/` | The website's two pages and its stylesheet |
| `*.go` | The generator: `main.go` (build and checks), `site.go`, `serve.go`, `checks.go` |
| `out/`, `site/` | Generated. Never edit or commit them |

## Changing what a page says

This is most changes, and it needs no design work.

- A page file holds words and kit pieces: `#row[Our town #blank]`, `#cb[yes]`, `#note[…]`, `#tip[Title][…]`,
  `== A heading`, `- a line of advice`. The README's Edit section lists every piece.
- Keep styling out of page files: no colours, sizes, lengths, `#block`, `#box` or HTML. If a page needs
  something new, add a named piece to `typst/kit.typ` and use it by name.
- Write the way the workbook does: plain words, short sentences, American spelling. (Comments in the
  code use British spelling, as in "colour". Leave each as it is.)
- Phone numbers, web addresses and safety advice are facts someone checked. Do not add or change one
  unless the person you are working for gives you the new fact.
- The inside of the booklet must be a multiple of four pages.

## The build is the check

Every build fails, naming the page, when:

- a page's content is too tall, or a row, heading or contents entry is too wide for its line;
- one part of a page has taken all of the page's spare room;
- the two columns of a supply list side end more than a row apart;
- the fonts in `assets/fonts` lack a character;
- the cover would take colour toner.

When a page no longer fits, change the content: fewer words, or fewer blank rows (`blank-rows:`,
`#own-rows(n)`, `#steps(n)`, `blank:` on a supply section). Do not shrink type, margins or row heights
to make room, and do not pass `-allow-overflow` except to look at a draft.

After a change to the kit, look at the pages, not only at the build: open `out/know-your-systems-proof.pdf`,
or run `./workbook diff` against a build of `main`. A build that passes can still look wrong.

## Things to leave alone unless asked

- The licenses: the workbook, the supply list and the website's content (its words and pictures) are
  CC BY-SA 4.0 (`LICENSE-CC-BY-SA`) and the code is MIT (`LICENSE`); the README's License section says
  which file is which. Every author and organization agreed to the license notice and the credit
  (`[share-alike]` and `[credit]` in `shared/text.toml`). Do not change either, or the license files.
- Dependencies: the Go program uses the standard library only.
- Fonts and artwork: only the files in `assets/`. A new binary file has to be declared in
  `.gitattributes`.
- The Dockerfile and `.github/`: they follow the shared baseline in `sadbox/ci` (`STANDARDS.md`).
  Workflows are pinned by `.github/workflows/actions.lock`; regenerate it with `gh actions-lock` when
  a workflow changes.

## Pull requests

Short: what changed, why, and how it was tested. CI builds everything and lists the pages a change
moved in the `visual-diff` job's summary.
