// Command kys builds the Emergency Preparedness Workbook ("Know Your Systems") booklet PDFs.
//
// The pages are written in Typst markup (pages/, shared/) and styled by typst/kit.typ. This
// command drives the build: Typst measures every page (the build fails if any page's content
// does not fit), then sets the same pages into each file (typst/pages.typ, typst/stitch.typ):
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
// The files the team prints from (cover, interior, supply list) are CMYK, and the build reports
// how much of each toner every side takes. The files people read on a screen or print at home
// (the proof and the two home-print editions) are RGB, which looks the same in every viewer.
//
// With -site it also writes the static website.
//
// Only the Go standard library is used. Typst and Ghostscript must be installed.
package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"log"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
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

// builder runs Typst and Ghostscript on the checkout in the current directory.
type builder struct {
	typst, gs string
	outDir    string // where the PDFs go
	work      string // the page PDFs every file is stitched from: <outDir>/.pages
	tplDir    string // the website's templates
	edition   string
	ccBySA    bool // print the CC BY-SA 4.0 notice (-cc-by-sa)
	lenient   bool // -allow-overflow
}

// pageSet is one run of typst/pages.typ: the pages of a set, each exactly once.
type pageSet struct {
	set    string // cover, interior or supply
	home   bool   // worded for the home-print edition: loose letter pages, pencil
	colour string // cmyk for the files the team prints from, rgb for screen and home printing
	layout string // pages: one page each; sheets: imposed on the printer's letter sheets
}

func main() {
	var (
		tplDir  = flag.String("templates", "templates", "directory holding the website's templates")
		outDir  = flag.String("out", "out", "output directory, inside this checkout")
		name    = flag.String("name", "know-your-systems", "base name for the PDF files")
		edition = flag.String("edition", defaultEdition(), "edition line printed in the back-cover credit (default: the EDITION file, else this month)")
		typst   = flag.String("typst", "", "path to typst (default: $TYPST, then PATH)")
		lenient = flag.Bool("allow-overflow", false, "build even if a page's content is too tall (it will be cut off); for use while editing")
		siteDir = flag.String("site", "", "also write the static website to this directory (e.g. -site site)")
		commit  = flag.String("commit", "", "the source's commit, shown on the print-kit page (./build passes it)")
		diffOld = flag.String("diff", "", "check: compare every PDF in this directory with the same one in -out, page by page, instead of building")
		diffOut = flag.String("diff-out", "diff", "with -diff: where the pictures of changed pages go")
		links   = flag.Bool("links", false, "check: fetch every web address in the print instead of building")
		facts   = flag.Bool("facts", false, "check: print the checklist of every phone number and web address in the print instead of building")
		ccBySA  = flag.Bool("cc-by-sa", false, "print the CC BY-SA 4.0 notice on the back cover and the website, and link the website to the source (off until every author and organization agrees)")
		siteURL = flag.String("site-url", "https://knowyoursystems.org/", "the website's public address, e.g. https://example.org/ (for link previews on Facebook and the like)")
	)
	flag.Parse()
	log.SetFlags(0)

	if ran, err := runCheck(*diffOld, *diffOut, *outDir, *edition, *links, *facts); ran {
		if err != nil {
			log.Fatal(err)
		}
		return
	}

	b := &builder{outDir: *outDir, tplDir: *tplDir, edition: *edition, ccBySA: *ccBySA, lenient: *lenient}
	if err := b.findTools(*typst); err != nil {
		log.Fatal(err)
	}
	sides, err := b.build(*name)
	if err != nil {
		log.Fatal(err)
	}
	if *siteDir != "" {
		u := *siteURL
		if u != "" && !strings.HasSuffix(u, "/") {
			u += "/"
		}
		if err := b.writeSite(*siteDir, *name, u, *commit, sides); err != nil {
			log.Fatalf("site: %v", err)
		}
		log.Printf("wrote site to %s", *siteDir)
	}
}

// build makes every PDF and returns each file's page count (or printed sides, for a file laid out
// as spreads), for the website.
func (b *builder) build(name string) (map[string]int, error) {
	// Typst reads only inside its project root (this checkout), and stitch.typ reads the page PDFs.
	if rel, err := filepath.Rel(".", b.outDir); err != nil || filepath.IsAbs(b.outDir) || rel == ".." || strings.HasPrefix(rel, "../") {
		return nil, fmt.Errorf("-out %s: the output directory has to be inside this checkout, where Typst can read the pages it stitches", b.outDir)
	}
	b.work = filepath.Join(b.outDir, ".pages")
	if err := os.MkdirAll(b.work, 0o755); err != nil {
		return nil, err
	}
	out := func(file string) string { return filepath.Join(b.outDir, name+"-"+file+".pdf") }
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

	// The files the team prints from: CMYK, imposed by Typst straight from the page files. The
	// supply list needs no imposing. Then the pages one by one in screen colour, for stitching.
	compiles := []struct {
		pageSet
		file string
	}{
		{pageSet{set: "interior", colour: "cmyk", layout: "sheets"}, out("interior")},
		{pageSet{set: "cover", colour: "cmyk", layout: "sheets"}, work("cover-sheet")},
		{pageSet{set: "supply", colour: "cmyk", layout: "pages"}, out("supply-list")},
		{pageSet{set: "supply", home: true, colour: "rgb", layout: "pages"}, out("supply-list-letter")},
		{pageSet{set: "cover", colour: "rgb", layout: "pages"}, work("cover-kit")},
		{pageSet{set: "interior", colour: "rgb", layout: "pages"}, work("interior-kit")},
		{pageSet{set: "cover", home: true, colour: "rgb", layout: "pages"}, work("cover-home")},
		{pageSet{set: "interior", home: true, colour: "rgb", layout: "pages"}, work("interior-home")},
	}
	for _, c := range compiles {
		if _, err := b.run(b.typst, b.typstArgs("compile", pagesTyp, c.file, b.inputs(c.pageSet)...)...); err != nil {
			return nil, fmt.Errorf("%s: %w", c.file, err)
		}
	}
	// The cover is one ink. Typst tags its black and its artwork as colour-managed grey, which a
	// printer may build from all four toners, so Ghostscript rewrites the sheet in plain grey.
	if err := b.grey(work("cover-sheet"), out("cover")); err != nil {
		return nil, err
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
		name + "-proof.pdf": interior + 4, name + "-cover.pdf": 2, name + "-interior.pdf": interior / 2,
		name + "-supply-list.pdf": 4, name + "-workbook-letter.pdf": interior + 4, name + "-supply-list-letter.pdf": 4,
	}
	for _, f := range []string{"proof", "supply-list", "cover", "interior", "workbook-letter", "supply-list-letter"} {
		file := name + "-" + f + ".pdf"
		unit := "pages"
		if f == "cover" || f == "interior" {
			unit = "sides"
		}
		log.Printf("wrote %s (%d %s)", filepath.Join(b.outDir, file), sides[file], unit)
	}
	if err := b.toner([]printFile{{"cover", out("cover"), true}, {"interior", out("interior"), false}, {"supply list", out("supply-list"), false}}); err != nil {
		return nil, err
	}
	return sides, nil
}

// inputs is a page set as Typst's --input values (typst/content.typ reads them).
func (b *builder) inputs(s pageSet) []string {
	in := []string{"set=" + s.set, "edition=" + b.edition, "cc-by-sa=" + strconv.FormatBool(b.ccBySA)}
	if s.colour != "" {
		in = append(in, "colour="+s.colour)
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
	// and every row too wide for its page (<wide>).
	const query = `(fit: query(<fit>).map(it => it.value), wide: query(<wide>).map(it => (at: it.location().page(), ..it.value)))`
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
	}
	if err := json.Unmarshal(raw, &m); err != nil {
		return 0, nil, fmt.Errorf("%s: fit check: %w", label, err)
	}
	if len(m.Fit) == 0 {
		return 0, nil, fmt.Errorf("%s: fit check: no measurements came back from Typst", label)
	}
	var over []string
	log.Printf("%-16s %8s   (%s)", "page", "spare", label)
	for _, f := range m.Fit {
		log.Printf("%-16s %6.2fin", f.Page, f.Spare)
		if f.Spare < -0.005 {
			over = append(over, fmt.Sprintf("%s (%s): too tall by %.2fin", f.Page, label, -f.Spare))
		}
	}
	for _, w := range m.Wide {
		if w.At >= 1 && w.At <= len(m.Fit) {
			over = append(over, fmt.Sprintf("%s (%s): a row runs %.2fin off the side (%q)", m.Fit[w.At-1].Page, label, w.Over, w.Text))
		}
	}
	return len(m.Fit), over, nil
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

// grey rewrites a PDF with every colour as plain grey (DeviceGray), which prints in black toner alone.
func (b *builder) grey(in, out string) error {
	if _, err := b.run(b.gs, "-q", "-dNOPAUSE", "-dBATCH", "-dSAFER", "-sDEVICE=pdfwrite",
		"-sColorConversionStrategy=Gray", "-dProcessColorModel=/DeviceGray",
		// lossless: the artwork's edges stay as drawn
		"-dAutoFilterGrayImages=false", "-dGrayImageFilter=/FlateEncode", "-dDownsampleGrayImages=false",
		"-sDocumentUUID=know-your-systems", "-sInstanceUUID=know-your-systems",
		"-sOutputFile="+out, in); err != nil {
		return fmt.Errorf("%s: %w", out, err)
	}
	return fixID(out)
}

var idRE = regexp.MustCompile(`/ID ?\[<[0-9A-Fa-f]{32}> ?<[0-9A-Fa-f]{32}>\]`)

// fixID replaces the file identifier Ghostscript makes from the time of day with one made from
// the rest of the file, so the same source gives the same bytes. The new one is the same length,
// so nothing else in the file moves.
func fixID(path string) error {
	data, err := os.ReadFile(path)
	if err != nil {
		return err
	}
	loc := idRE.FindIndex(data)
	if loc == nil {
		return nil
	}
	h := sha256.New()
	h.Write(data[:loc[0]])
	h.Write(data[loc[1]:])
	id := fmt.Sprintf("%X", h.Sum(nil)[:16])
	old := string(data[loc[0]:loc[1]])
	first := strings.Index(old, "<")
	second := strings.LastIndex(old, "<")
	fixed := old[:first+1] + id + old[first+33:second+1] + id + old[second+33:]
	copy(data[loc[0]:loc[1]], fixed)
	return os.WriteFile(path, data, 0o644)
}

// printFile is a PDF the team prints from.
type printFile struct {
	label, path string
	blackOnly   bool // fail the build if any side takes colour
}

// toner reports how much of each toner every printed side takes (Ghostscript's ink_cov: the
// average amount of ink over the sheet, in percent), and fails if a black-only file takes any
// colour. These are the file's numbers: a guide to cost and a check on the cover, not a promise
// of what one printer lays down.
func (b *builder) toner(files []printFile) error {
	log.Printf("%-24s %7s %7s %7s %7s   toner, %% of the sheet", "side", "C", "M", "Y", "K")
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
			log.Printf("%-24s %7.2f %7.2f %7.2f %7.2f", fmt.Sprintf("%s, side %d", f.label, n+1), v[0], v[1], v[2], v[3])
			for i := range v {
				sum[i] += v[i]
			}
			if f.blackOnly && v[0]+v[1]+v[2] > 0 {
				return fmt.Errorf("toner: the %s is meant to be black only, but side %d takes colour (C %.2f M %.2f Y %.2f)", f.label, n+1, v[0], v[1], v[2])
			}
		}
		// A cartridge's page yield is rated at 5% coverage, so this is how many rated pages one copy uses.
		log.Printf("%-24s %7.2f %7.2f %7.2f %7.2f   one copy, in pages at 5%% coverage", fmt.Sprintf("%s, %d sides", f.label, len(sides)), sum[0]/5, sum[1]/5, sum[2]/5, sum[3]/5)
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
