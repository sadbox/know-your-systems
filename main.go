// Command kys builds the Emergency Preparedness Workbook ("Know Your Systems"): the booklet PDFs
// and the website that offers them.
//
//	kys pdf      the PDFs, into ./out
//	kys site     the PDFs and the website, into ./site
//	kys serve    the same, served on this computer and rebuilt whenever a source file is saved
//	kys diff     compare the PDFs in another directory with ./out, page by page
//	kys links    fetch every web address the print shows
//	kys facts    list every printed phone number and web address, to re-verify
//
// The pages are written in Typst markup (pages/, shared/) and styled by typst/kit.typ. Typst
// measures every page (the build fails if any page's content does not fit), then sets the same
// pages into each file (typst/pages.typ, typst/stitch.typ):
//
//	out/know-your-systems-cover.pdf     1 letter sheet, 2 sides (black toner only, for light coloured stock)
//	out/know-your-systems-interior.pdf  N/4 letter sheets, 2 sides each (duplex, flip on short edge)
//	out/know-your-systems-proof.pdf     every page in reading order, for review on screen
//	out/know-your-systems-supply-list.pdf   the letter-size two-week supply list: two sheets, 4 sides
//	                                        (duplex, flip on long edge), for laminating
//
// and the home-print editions for the website, which anyone can print on a desk printer:
//
//	out/know-your-systems-workbook-letter.pdf     every booklet page in reading order, enlarged to fill a
//	                                              portrait letter page; no folding, no stapling
//	out/know-your-systems-supply-list-letter.pdf  the supply list worded for pencil on plain paper
//
// In the files the team prints from (cover, interior, supply list) black is black toner alone;
// the colours are screen colours, which the printer mixes. The build reports how much of
// each toner every side takes. The files people read on a screen or print at home (the proof and
// the two home-print editions) are screen colour throughout, which looks the same in every viewer.
//
// Only the Go standard library is used. Typst and Ghostscript must be installed; ./kys runs this
// in the container that has them.
package main

import (
	"bytes"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"log"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"time"
)

const (
	fontDir   = "assets/fonts"
	pagesTyp  = "typst/pages.typ"
	stitchTyp = "typst/stitch.typ"
	shareTyp  = "typst/share-image.typ"
)

const usage = `kys builds the Emergency Preparedness Workbook from this checkout.

  kys pdf      build the PDFs into ./out
  kys site     build the PDFs and the website (./site)
  kys serve    build the website, serve it on this computer, and rebuild when a source file is saved
  kys diff OLD compare every PDF in the directory OLD with the same one in ./out, page by page
  kys links    fetch every web address in the print
  kys facts    print the checklist of every phone number and web address in the print

"kys <command> -h" lists a command's options.
`

// builder runs Typst and Ghostscript on the checkout in the current directory.
type builder struct {
	typst, gs string
	name      string // base name of the PDF files
	outDir    string // where the PDFs go
	work      string // the page PDFs the screen files are stitched from: <outDir>/.pages
	tplDir    string // the website's templates
	edition   string
	ccBySA    bool // print the CC BY-SA 4.0 notice (-cc-by-sa)
	lenient   bool // -allow-overflow
	quiet     bool // leave the spare-room and toner tables out of the log (a rebuild in kys serve)
}

// pageSet is one run of typst/pages.typ: the pages of a set, each exactly once.
type pageSet struct {
	set    string // cover, interior or supply
	home   bool   // worded for the home-print edition: loose letter pages, pencil
	black  string // toner: black as black toner alone, for the files the team prints from; screen: screen colour throughout
	layout string // pages: one page each; sheets: imposed on the printer's letter sheets
}

func main() {
	log.SetFlags(0)
	if len(os.Args) < 2 {
		fmt.Fprint(os.Stderr, usage)
		os.Exit(2)
	}
	cmd, args := os.Args[1], os.Args[2:]
	var err error
	switch cmd {
	case "pdf", "site", "serve":
		err = runBuild(cmd, args)
	case "diff":
		err = runDiff(args)
	case "links":
		err = checkLinks()
	case "facts":
		err = runFacts(args)
	case "help", "-h", "-help", "--help":
		fmt.Print(usage)
	default:
		fmt.Fprintf(os.Stderr, "kys: no command %q\n\n%s", cmd, usage)
		os.Exit(2)
	}
	if err != nil {
		log.Fatal(err)
	}
}

// runBuild is kys pdf, kys site and kys serve: each builds the PDFs, the last two the website too.
func runBuild(cmd string, args []string) error {
	fs := flag.NewFlagSet("kys "+cmd, flag.ExitOnError)
	b := &builder{}
	fs.StringVar(&b.outDir, "out", "out", "directory the PDFs go to, inside this checkout")
	fs.StringVar(&b.name, "name", "know-your-systems", "base name for the PDF files")
	fs.StringVar(&b.edition, "edition", defaultEdition(), "edition line printed in the back-cover credit (default: the EDITION file, else this month)")
	fs.BoolVar(&b.lenient, "allow-overflow", false, "build even if a page's content is too tall (it will be cut off); for use while editing")
	fs.BoolVar(&b.ccBySA, "cc-by-sa", false, "print the CC BY-SA 4.0 notice on the back cover and the website, and link the website to the source (off until every author and organization agrees)")
	typst := fs.String("typst", "", "path to typst (default: $TYPST, then PATH)")
	var siteDir, commit, siteURL, addr *string
	if cmd != "pdf" {
		fs.StringVar(&b.tplDir, "templates", "templates", "directory holding the website's templates")
		siteDir = fs.String("to", "site", "directory the website goes to")
		commit = fs.String("commit", "", "the source's commit, shown on the print-kit page (./build passes it)")
		siteURL = fs.String("site-url", "https://knowyoursystems.org/", "the website's public address, e.g. https://example.org/ (for link previews on Facebook and the like)")
	}
	if cmd == "serve" {
		addr = fs.String("addr", "127.0.0.1:8080", "address to serve on; this computer only, unless you say otherwise")
	}
	if err := fs.Parse(args); err != nil {
		return err
	}
	if fs.NArg() > 0 {
		return fmt.Errorf("kys %s: unexpected %q", cmd, fs.Arg(0))
	}
	if err := b.findTools(*typst); err != nil {
		return err
	}
	if cmd == "pdf" {
		_, err := b.build()
		return err
	}
	u := *siteURL
	if u != "" && !strings.HasSuffix(u, "/") {
		u += "/"
	}
	site := func() error {
		sides, err := b.build()
		if err != nil {
			return err
		}
		if err := b.writeSite(*siteDir, u, *commit, sides); err != nil {
			return fmt.Errorf("site: %w", err)
		}
		return nil
	}
	if cmd == "serve" {
		return b.serve(*addr, *siteDir, site)
	}
	if err := site(); err != nil {
		return err
	}
	log.Printf("wrote site to %s", *siteDir)
	return nil
}

func runDiff(args []string) error {
	fs := flag.NewFlagSet("kys diff", flag.ExitOnError)
	outDir := fs.String("out", "out", "directory holding the new PDFs")
	to := fs.String("to", "diff", "where the pictures of changed pages go")
	if err := fs.Parse(args); err != nil {
		return err
	}
	if fs.NArg() != 1 {
		return errors.New("kys diff: name the directory holding the old PDFs, e.g. kys diff ../other-checkout/out")
	}
	summary, err := visualDiff(fs.Arg(0), *outDir, *to)
	if err == nil {
		fmt.Print(summary)
	}
	return err
}

func runFacts(args []string) error {
	fs := flag.NewFlagSet("kys facts", flag.ExitOnError)
	edition := fs.String("edition", defaultEdition(), "the edition the checklist is for (default: the EDITION file, else this month)")
	if err := fs.Parse(args); err != nil {
		return err
	}
	s, err := factsChecklist(*edition)
	if err == nil {
		fmt.Print(s)
	}
	return err
}

// logf logs a line of the spare-room and toner tables, which a quiet build leaves out.
func (b *builder) logf(format string, args ...any) {
	if !b.quiet {
		log.Printf(format, args...)
	}
}

// build makes every PDF and returns each file's page count (or printed sides, for a file laid out
// as spreads), for the website.
func (b *builder) build() (map[string]int, error) {
	// Typst reads only inside its project root (this checkout), and stitch.typ reads the page PDFs.
	if rel, err := filepath.Rel(".", b.outDir); err != nil || filepath.IsAbs(b.outDir) || rel == ".." || strings.HasPrefix(rel, "../") {
		return nil, fmt.Errorf("-out %s: the output directory has to be inside this checkout, where Typst can read the pages it stitches", b.outDir)
	}
	b.work = filepath.Join(b.outDir, ".pages")
	if err := os.MkdirAll(b.work, 0o755); err != nil {
		return nil, err
	}
	out := func(file string) string { return filepath.Join(b.outDir, b.name+"-"+file+".pdf") }
	work := func(file string) string { return filepath.Join(b.work, file+".pdf") }

	// The fit check: every page of both wordings, measured once. Colour and layout do not move type.
	var over []string
	interior := 0
	for _, home := range []bool{false, true} {
		for _, set := range []string{"cover", "interior", "supply"} {
			n, o, err := b.fit(pageSet{set: set, home: home})
			if err != nil {
				return nil, err
			}
			over = append(over, o...)
			if set == "interior" {
				interior = n
			}
		}
	}
	if len(over) > 0 {
		err := fmt.Errorf("content does not fit:\n  %s", strings.Join(over, "\n  "))
		if !b.lenient {
			return nil, err
		}
		log.Printf("warning: %v", err)
	}
	if interior == 0 || interior%4 != 0 {
		return nil, fmt.Errorf("interior has %d pages; a folded booklet needs a multiple of 4 (pages/order.txt)", interior)
	}

	// The files the team prints from: black as toner amounts, imposed by Typst straight from the
	// page files (a placed PDF page would come out in screen colour). The supply list needs no
	// imposing. Then the pages one by one in screen colour, for stitching.
	//
	// strict: Typst is told to write PDF/A, which makes it refuse any character the fonts cannot
	// draw (naming the file, the line and the character) where it would otherwise print an empty
	// box. PDF/A does not take CMYK, so the check rides on the screen-colour run of the same
	// words: every page in both wordings. The supply sheets get a run of their own for it.
	compiles := []struct {
		pageSet
		file   string
		strict bool
	}{
		{pageSet{set: "interior", black: "toner", layout: "sheets"}, out("interior"), false},
		{pageSet{set: "cover", black: "toner", layout: "sheets"}, out("cover"), false},
		{pageSet{set: "supply", black: "toner", layout: "pages"}, out("supply-list"), false},
		{pageSet{set: "supply", home: true, black: "screen", layout: "pages"}, out("supply-list-letter"), false},
		{pageSet{set: "cover", black: "screen", layout: "pages"}, work("cover-kit"), true},
		{pageSet{set: "interior", black: "screen", layout: "pages"}, work("interior-kit"), true},
		{pageSet{set: "cover", home: true, black: "screen", layout: "pages"}, work("cover-home"), true},
		{pageSet{set: "interior", home: true, black: "screen", layout: "pages"}, work("interior-home"), true},
		{pageSet{set: "supply", black: "screen", layout: "pages"}, work("supply-kit-check"), true},
		{pageSet{set: "supply", home: true, black: "screen", layout: "pages"}, work("supply-home-check"), true},
	}
	for _, c := range compiles {
		args := b.typstArgs("compile", pagesTyp, c.file, b.inputs(c.pageSet)...)
		if c.strict {
			args = append(args, "--pdf-standard", "a-2b")
		}
		if _, err := b.run(b.typst, args...); err != nil {
			return nil, fmt.Errorf("%s: %w", c.file, err)
		}
	}
	// The files for the screen and the desk printer: the same pages, placed.
	stitched := []struct{ layout, edition, file string }{
		{"proof", "kit", out("proof")},
		{"letter", "home", out("workbook-letter")},
	}
	for _, s := range stitched {
		if _, err := b.run(b.typst, b.typstArgs("compile", stitchTyp, s.file,
			"layout="+s.layout, "pages="+strconv.Itoa(interior), "cover=/"+filepath.ToSlash(work("cover-"+s.edition)), "interior=/"+filepath.ToSlash(work("interior-"+s.edition)))...); err != nil {
			return nil, fmt.Errorf("%s: %w", s.file, err)
		}
	}

	sides := map[string]int{
		b.name + "-proof.pdf": interior + 4, b.name + "-cover.pdf": 2, b.name + "-interior.pdf": interior / 2,
		b.name + "-supply-list.pdf": 4, b.name + "-workbook-letter.pdf": interior + 4, b.name + "-supply-list-letter.pdf": 4,
	}
	for _, f := range []string{"proof", "supply-list", "cover", "interior", "workbook-letter", "supply-list-letter"} {
		file := b.name + "-" + f + ".pdf"
		unit := "pages"
		if f == "cover" || f == "interior" {
			unit = "sides"
		}
		b.logf("wrote %s (%d %s)", filepath.Join(b.outDir, file), sides[file], unit)
	}
	if err := b.toner([]printFile{{"cover", out("cover"), true}, {"interior", out("interior"), false}, {"supply list", out("supply-list"), false}}); err != nil {
		return nil, err
	}
	return sides, nil
}

// inputs is a page set as Typst's --input values (typst/content.typ reads them).
func (b *builder) inputs(s pageSet) []string {
	in := []string{"set=" + s.set, "edition=" + b.edition, "cc-by-sa=" + strconv.FormatBool(b.ccBySA)}
	if s.black != "" {
		in = append(in, "black="+s.black)
	}
	if s.layout != "" {
		in = append(in, "layout="+s.layout)
	}
	if s.home {
		in = append(in, "for=home")
	}
	return in
}

// fit measures one page set and reports every page whose content does not fit. It returns the
// number of pages.
func (b *builder) fit(s pageSet) (int, []string, error) {
	label := s.set
	if s.home {
		label += ", home edition"
	}
	// How much room each page has to spare (<fit>, measured with the stretching switched off),
	// and everything too wide for its place (<wide>).
	// And the guard on the sharing of spare room: the two marks at the end of each booklet page
	// (<share>, typst/page.typ), and the pages that give all their spare room to one place (<grows>).
	// And a supply sheet whose two columns end a row or more apart (<uneven>).
	const query = `(fit: query(<fit>).map(it => it.value), wide: query(<wide>).map(it => (at: it.location().page(), ..it.value)), share: query(<share>).map(it => (at: it.location().page(), ..it.value)), grows: query(<grows>).map(it => it.location().page()), uneven: query(<uneven>).map(it => (at: it.location().page(), ..it.value)))`
	raw, err := b.run(b.typst, append(b.typstArgs("eval", "", "", b.inputs(s)...), "--in", pagesTyp, query)...)
	if err != nil {
		return 0, nil, fmt.Errorf("%s: %w", label, err)
	}
	var m struct {
		Fit []struct {
			Page  string
			Spare float64
		}
		Wide []struct {
			At   int
			Over float64
			Text string
		}
		Share []struct {
			At int
			Y  float64
		}
		Grows  []int
		Uneven []struct {
			At    int
			Short string
			By    float64
		}
	}
	if err := json.Unmarshal(raw, &m); err != nil {
		return 0, nil, fmt.Errorf("%s: fit check: %w", label, err)
	}
	if len(m.Fit) == 0 {
		return 0, nil, fmt.Errorf("%s: fit check: no measurements came back from Typst", label)
	}
	var over []string
	b.logf("%-16s %8s   (%s)", "page", "spare", label)
	for _, f := range m.Fit {
		b.logf("%-16s %6.2fin", f.Page, f.Spare)
		if f.Spare < -0.005 {
			over = append(over, fmt.Sprintf("%s (%s): too tall by %.2fin", f.Page, label, -f.Spare))
		}
	}
	for _, w := range m.Wide {
		if w.At >= 1 && w.At <= len(m.Fit) {
			over = append(over, fmt.Sprintf("%s (%s): a row runs %.2fin off the side (%q)", m.Fit[w.At-1].Page, label, w.Over, w.Text))
		}
	}
	for _, u := range m.Uneven {
		if u.At >= 1 && u.At <= len(m.Fit) {
			page := m.Fit[u.At-1].Page
			over = append(over, fmt.Sprintf("%s (%s): the %s column ends %.2fin above the other, which is room for another row. Give one of its sections another blank row (blank: in pages/%s.typ), or take one from the other column.", page, label, u.Short, u.By, page))
		}
	}
	marks := map[int][]float64{}
	for _, sh := range m.Share {
		marks[sh.At] = append(marks[sh.At], sh.Y)
	}
	grows := map[int]bool{}
	for _, at := range m.Grows {
		grows[at] = true
	}
	for i, f := range m.Fit {
		if swallowed(f.Spare, marks[i+1], grows[i+1]) {
			over = append(over, fmt.Sprintf("%s (%s): the page has %.2fin to spare, but one part of it has taken all of that and pushed what follows off the page. A block in typst/kit.typ has to be built from blk or part; a page file should not use #block.", f.Page, label, f.Spare))
		}
	}
	return len(m.Fit), over, nil
}

// swallowed reports whether a page's spare room went to one block instead of being shared between
// its parts. marks are where the two marks at the end of the page landed: a hundredth of a share
// of the spare room apart on a sound page (a page has a few dozen parts at most, so that is more
// than a five-thousandth of the spare room), on the same spot when something took it all. A page
// that uses #grow shares nothing, and a full page has nothing to share.
func swallowed(spare float64, marks []float64, grows bool) bool {
	if len(marks) != 2 || grows || spare < 0.03 {
		return false
	}
	return (marks[1]-marks[0])*20000 < spare
}

// typstArgs is a typst command on this checkout: only the bundled fonts, never the machine's, so
// every machine sets the same page.
func (b *builder) typstArgs(cmd, in, out string, inputs ...string) []string {
	args := []string{cmd, "--root", ".", "--font-path", fontDir, "--ignore-system-fonts"}
	for _, i := range inputs {
		args = append(args, "--input", i)
	}
	if in != "" {
		args = append(args, in, out)
	}
	return args
}

// printFile is a PDF the team prints from.
type printFile struct {
	label, path string
	blackOnly   bool // fail the build if any side takes colour
}

// toner reports how much of each toner every printed side takes (Ghostscript's ink_cov: the
// average amount of ink over the sheet, in percent), and fails if a black-only file takes any
// colour. Black is the file's own amount. The colours are screen colours, which Ghostscript turns
// into toner with a general-purpose profile and every printer turns its own way, so C, M and Y
// are an estimate: a guide to cost, not a promise of what one printer lays down.
func (b *builder) toner(files []printFile) error {
	b.logf("%-24s %7s %7s %7s %7s   toner, %% of the sheet", "side", "C", "M", "Y", "K")
	for _, f := range files {
		raw, err := b.run(b.gs, "-q", "-dNOPAUSE", "-dBATCH", "-dSAFER", "-r72", "-sDEVICE=ink_cov", "-sOutputFile=-", f.path)
		if err != nil {
			return fmt.Errorf("toner: %s: %w", f.path, err)
		}
		sides := parseInk(string(raw))
		if len(sides) == 0 {
			return fmt.Errorf("toner: no measurements came back from Ghostscript for %s", f.path)
		}
		var sum [4]float64
		for n, v := range sides {
			b.logf("%-24s %7.2f %7.2f %7.2f %7.2f", fmt.Sprintf("%s, side %d", f.label, n+1), v[0], v[1], v[2], v[3])
			for i := range v {
				sum[i] += v[i]
			}
			if f.blackOnly && v[0]+v[1]+v[2] > 0 {
				return fmt.Errorf("toner: the %s is meant to be black only, but side %d takes colour (C %.2f M %.2f Y %.2f)", f.label, n+1, v[0], v[1], v[2])
			}
		}
		// A cartridge's page yield is rated at 5% coverage, so this is how many rated pages one copy uses.
		b.logf("%-24s %7.2f %7.2f %7.2f %7.2f   one copy, in pages at 5%% coverage", fmt.Sprintf("%s, %d sides", f.label, len(sides)), sum[0]/5, sum[1]/5, sum[2]/5, sum[3]/5)
	}
	return nil
}

// parseInk reads ink_cov's output: one line per page, "C M Y K CMYK OK", each a percentage.
func parseInk(out string) [][4]float64 {
	var sides [][4]float64
	for _, line := range strings.Split(out, "\n") {
		f := strings.Fields(line)
		if len(f) < 5 || f[4] != "CMYK" {
			continue
		}
		var v [4]float64
		ok := true
		for i := range v {
			var err error
			if v[i], err = strconv.ParseFloat(f[i], 64); err != nil {
				ok = false
			}
		}
		if ok {
			sides = append(sides, v)
		}
	}
	return sides
}

func (b *builder) run(bin string, args ...string) ([]byte, error) {
	cmd := exec.Command(bin, args...)
	var stdout, stderr bytes.Buffer
	cmd.Stdout, cmd.Stderr = &stdout, &stderr
	if err := cmd.Run(); err != nil {
		return nil, fmt.Errorf("%s: %w\n%s", filepath.Base(bin), err, stderr.String())
	}
	return stdout.Bytes(), nil
}

func (b *builder) findTools(typst string) error {
	var err error
	if b.typst, err = lookFor("Typst (https://typst.app), or pass -typst /path/to/typst", typst, os.Getenv("TYPST"), "typst"); err != nil {
		return err
	}
	b.gs, err = lookFor("Ghostscript", "gs")
	return err
}

func lookFor(what string, candidates ...string) (string, error) {
	for _, c := range candidates {
		if c == "" {
			continue
		}
		if p, err := exec.LookPath(c); err == nil {
			return p, nil
		}
	}
	return "", errors.New("could not find " + candidates[len(candidates)-1] + "; install " + what)
}

// defaultEdition is the EDITION file's line, so local builds and the website's build print the same
// credit; without the file, this month.
func defaultEdition() string {
	if b, err := os.ReadFile("EDITION"); err == nil {
		if e := strings.TrimSpace(string(b)); e != "" {
			return e
		}
	}
	return time.Now().Format("January 2006")
}
