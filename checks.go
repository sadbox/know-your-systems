package main

// Checks that run beside the build (.github/workflows):
//
//	workbook diff OLD   what a change did to the printed pages: every PDF in OLD against the same one
//	               in ./out, page by page, as pictures (ci.yaml, on every pull request)
//	workbook links      every web address the print shows still answers (checks.yaml, monthly)
//	workbook facts      the checklist of every phone number and web address in the print, for a person
//	               to re-verify before the fall reprint (checks.yaml, each September)

import (
	"fmt"
	"image"
	"image/color"
	"image/draw"
	"image/png"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"time"
)

// ---------- diff ----------

// visualDiff rasterizes every PDF that both oldDir and newDir hold (Ghostscript, 50 dpi), compares
// them page by page, and writes a picture of each page that changed into outDir: the old page,
// the new one, and the new one again with the changed pixels in red. It returns a Markdown
// summary for the pull request's job summary.
func visualDiff(oldDir, newDir, outDir string) (string, error) {
	pdfs, err := filepath.Glob(filepath.Join(newDir, "*.pdf"))
	if err != nil {
		return "", err
	}
	if err := os.MkdirAll(outDir, 0o755); err != nil {
		return "", err
	}
	tmp, err := os.MkdirTemp("", "workbook-diff-")
	if err != nil {
		return "", err
	}
	defer os.RemoveAll(tmp)

	var rows []string
	total, changed := 0, 0
	for _, newPDF := range pdfs {
		name := strings.TrimSuffix(filepath.Base(newPDF), ".pdf")
		oldPDF := filepath.Join(oldDir, name+".pdf")
		if _, err := os.Stat(oldPDF); err != nil {
			rows = append(rows, fmt.Sprintf("| %s | new file |", name))
			continue
		}
		oldPages, err := rasterize(oldPDF, filepath.Join(tmp, "old", name))
		if err != nil {
			return "", err
		}
		newPages, err := rasterize(newPDF, filepath.Join(tmp, "new", name))
		if err != nil {
			return "", err
		}
		var pages []string
		for i := 0; i < max(len(oldPages), len(newPages)); i++ {
			total++
			switch {
			case i >= len(oldPages):
				pages = append(pages, fmt.Sprintf("%d (added)", i+1))
				changed++
			case i >= len(newPages):
				pages = append(pages, fmt.Sprintf("%d (removed)", i+1))
				changed++
			default:
				differs, err := comparePages(oldPages[i], newPages[i], filepath.Join(outDir, fmt.Sprintf("%s-p%02d.png", name, i+1)))
				if err != nil {
					return "", err
				}
				if differs {
					pages = append(pages, fmt.Sprint(i+1))
					changed++
				}
			}
		}
		if len(pages) > 0 {
			rows = append(rows, fmt.Sprintf("| %s | %s |", name, strings.Join(pages, ", ")))
		}
	}

	var b strings.Builder
	b.WriteString("### Printed pages\n\n")
	if len(rows) == 0 {
		fmt.Fprintf(&b, "No printed page changed (%d pages compared).\n", total)
		return b.String(), nil
	}
	fmt.Fprintf(&b, "%d of %d pages changed. Each changed page is in the run's `page-diff` artifact: the old page, the new one, and the new one with the changes in red.\n\n", changed, total)
	b.WriteString("| File | Pages |\n|---|---|\n")
	for _, r := range rows {
		b.WriteString(r + "\n")
	}
	return b.String(), nil
}

// rasterize renders every page of a PDF to PNG (Ghostscript, 50 dpi) in its own directory (so one
// PDF's pages never match another's whose name it starts) and returns the files in page order.
func rasterize(pdf, dir string) ([]string, error) {
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return nil, err
	}
	prefix := filepath.Join(dir, "p")
	out, err := exec.Command("gs", "-q", "-dNOPAUSE", "-dBATCH", "-dSAFER", "-sDEVICE=png16m", "-r50",
		"-dTextAlphaBits=4", "-dGraphicsAlphaBits=4", "-sOutputFile="+prefix+"-%03d.png", pdf).CombinedOutput()
	if err != nil {
		return nil, fmt.Errorf("gs %s: %w\n%s", pdf, err, out)
	}
	pages, err := filepath.Glob(prefix + "-*.png")
	sort.Strings(pages) // the page numbers are padded, so names sort in page order
	return pages, err
}

// comparePages reports whether two page pictures differ, and if they do writes the side-by-side
// picture to out.
func comparePages(oldPNG, newPNG, out string) (bool, error) {
	a, err := readPNG(oldPNG)
	if err != nil {
		return false, err
	}
	b, err := readPNG(newPNG)
	if err != nil {
		return false, err
	}
	ab, bb := a.Bounds(), b.Bounds()
	w, h := max(ab.Dx(), bb.Dx()), max(ab.Dy(), bb.Dy())
	mark := image.NewRGBA(image.Rect(0, 0, w, h))
	draw.Draw(mark, bb, b, bb.Min, draw.Src)
	differs := ab.Size() != bb.Size()
	red := color.RGBA{R: 230, A: 255}
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			p := image.Pt(x, y)
			if !p.In(ab) || !p.In(bb) || !sameColor(a.At(x, y), b.At(x, y)) {
				differs = true
				mark.Set(x, y, red)
			}
		}
	}
	if !differs {
		return false, nil
	}
	const gap = 12
	sheet := image.NewRGBA(image.Rect(0, 0, 3*w+2*gap, h))
	draw.Draw(sheet, sheet.Bounds(), image.NewUniform(color.Gray{Y: 160}), image.Point{}, draw.Src)
	draw.Draw(sheet, ab.Sub(ab.Min), a, ab.Min, draw.Src)
	draw.Draw(sheet, bb.Sub(bb.Min).Add(image.Pt(w+gap, 0)), b, bb.Min, draw.Src)
	draw.Draw(sheet, mark.Bounds().Add(image.Pt(2*(w+gap), 0)), mark, image.Point{}, draw.Src)
	f, err := os.Create(out)
	if err != nil {
		return true, err
	}
	if err := png.Encode(f, sheet); err != nil {
		f.Close()
		return true, err
	}
	return true, f.Close()
}

func readPNG(path string) (image.Image, error) {
	f, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer f.Close()
	return png.Decode(f)
}

func sameColor(a, b color.Color) bool {
	ar, ag, ab, aa := a.RGBA()
	br, bg, bb, ba := b.RGBA()
	return ar == br && ag == bg && ab == bb && aa == ba
}

// ---------- links ----------

// webRE finds a web address written in the print: a host under .gov, .org or .com, with or
// without a path, as the workbook prints them (vtalert.gov, dcf.vermont.gov/benefits/fuel). An
// address after "@" is an email address and is left out.
var webRE = regexp.MustCompile(`(?i)(?:^|[^@\w.-])((?:[a-z0-9-]+\.)+(?:gov|org|com)(?:/[a-z0-9/_.-]*[a-z0-9/])?)`)

// printedAddresses returns every web address in the print's sources, each once, in order.
func printedAddresses() ([]string, error) {
	files, err := printSources()
	if err != nil {
		return nil, err
	}
	seen := map[string]bool{}
	var out []string
	for _, f := range files {
		b, err := os.ReadFile(f)
		if err != nil {
			return nil, err
		}
		for _, line := range strings.Split(string(b), "\n") {
			text, ok := printedText(f, line)
			if !ok {
				continue
			}
			for _, m := range webRE.FindAllStringSubmatch(text, -1) {
				if u := strings.ToLower(m[1]); !seen[u] {
					seen[u] = true
					out = append(out, m[1])
				}
			}
		}
	}
	return out, nil
}

// printSources is every file whose words print, in the order they print: the booklet's pages
// (pages/order.txt lists the inside ones), the supply sheets, then the text and lists they share.
func printSources() ([]string, error) {
	order, err := interiorOrder()
	if err != nil {
		return nil, err
	}
	pages := append([]string{"front-cover", "know-your-town"}, order...)
	pages = append(pages, "home-map", "back-cover", "supply-1-front", "supply-1-back", "supply-2-front", "supply-2-back")
	var out []string
	for _, p := range pages {
		out = append(out, filepath.Join("pages", p+".typ"))
	}
	return append(out, "shared/text.toml", "shared/supply-list.typ", "shared/check-ups.typ"), nil
}

var (
	callRE   = regexp.MustCompile(`#[a-z][a-z0-9-]*(\.[a-z][a-z0-9-]*)*(\("[^"]*"\)|\([^)]*\))?`) // #row, #blank-short, #pg("water"), #checklist(check-ups.every-fall)
	markRE   = regexp.MustCompile(`[\[\]*_~]|\\ `)
	leadRE   = regexp.MustCompile(`^(=+|[-+/])\s+`)
	spaceRE  = regexp.MustCompile(`\s+([.,;:!?)])`)
	quotedRE = regexp.MustCompile(`"((?:[^"\\]|\\.)*)"`)
)

// printedText is one source line as it prints: its words, with the markup taken out. It reports
// false for a line that prints nothing (a comment, the import, a blank line). A page or list file
// is Typst markup; shared/text.toml is words between quotes.
func printedText(file, line string) (string, bool) {
	line = strings.TrimSpace(line)
	if strings.HasSuffix(file, ".toml") {
		if strings.HasPrefix(line, "#") {
			return "", false
		}
		var words []string
		for _, m := range quotedRE.FindAllStringSubmatch(line, -1) {
			words = append(words, strings.ReplaceAll(m[1], `\"`, `"`))
		}
		line = strings.ReplaceAll(strings.Join(words, " "), "*", "")
		return line, line != ""
	}
	if line == "" || strings.HasPrefix(line, "//") || strings.HasPrefix(line, "#import") || strings.HasPrefix(line, "#let") {
		return "", false
	}
	line = callRE.ReplaceAllString(line, " ")
	line = leadRE.ReplaceAllString(line, "")
	line = strings.ReplaceAll(line, `\@`, "@")
	line = strings.ReplaceAll(line, `\$`, "$")
	line = markRE.ReplaceAllString(line, " ")
	text := spaceRE.ReplaceAllString(strings.Join(strings.Fields(line), " "), "$1")
	text = strings.ReplaceAll(text, "( ", "(")
	return text, text != "" && text != "(" && text != ")"
}

// checkLinks fetches every printed web address over https, as a browser would first. A site that
// answers 401, 403 or 429 is up but turns automated checks away, and one that answers only over
// http is still reached by a browser that falls back to it: both are warnings. Anything else at
// 400 or above, or no answer after a retry, fails.
func checkLinks() error {
	addrs, err := printedAddresses()
	if err != nil {
		return err
	}
	client := &http.Client{Timeout: 20 * time.Second}
	var failed []string
	for _, a := range addrs {
		url := "https://" + a
		status, err := fetch(client, url)
		if err != nil || status >= 500 {
			time.Sleep(5 * time.Second)
			status, err = fetch(client, url)
		}
		if err != nil {
			if hs, herr := fetch(client, "http://"+a); herr == nil && hs < 400 {
				fmt.Printf("warn  %s: no https (%v); http://%s answers %d\n", url, err, a, hs)
				continue
			}
		}
		switch {
		case err != nil:
			fmt.Printf("FAIL  %s: %v\n", url, err)
			failed = append(failed, url)
		case status == 401 || status == 403 || status == 429:
			fmt.Printf("warn  %s: %d (turns automated checks away; check it by hand)\n", url, status)
		case status >= 400:
			fmt.Printf("FAIL  %s: %d\n", url, status)
			failed = append(failed, url)
		default:
			fmt.Printf("ok    %s: %d\n", url, status)
		}
	}
	if len(failed) > 0 {
		return fmt.Errorf("%d of %d printed web addresses failed: %s", len(failed), len(addrs), strings.Join(failed, ", "))
	}
	fmt.Printf("all %d printed web addresses answer\n", len(addrs))
	return nil
}

func fetch(c *http.Client, url string) (int, error) {
	req, err := http.NewRequest(http.MethodGet, url, nil)
	if err != nil {
		return 0, err
	}
	req.Header.Set("User-Agent", "Mozilla/5.0 (compatible; knowyoursystems.org link check)")
	resp, err := c.Do(req)
	if err != nil {
		return 0, err
	}
	resp.Body.Close()
	return resp.StatusCode, nil
}

// ---------- facts ----------

var (
	phoneRE = regexp.MustCompile(`\b(?:\d{3}-\d{3}-\d{4}|\d-\d-\d)\b`)
	titleRE = regexp.MustCompile(`^#title\[`)
	tableRE = regexp.MustCompile(`^\[([a-z-]+)\]$`)

	// sourceTitles names what has no #title of its own, by where it prints: a page or list file,
	// or a table of shared/text.toml.
	sourceTitles = map[string]string{
		"pages/start.typ":          "Page 1",
		"pages/front-cover.typ":    "Front cover",
		"pages/back-cover.typ":     "Back cover",
		"pages/supply-1-front.typ": "Supply list: sheet 1, front",
		"pages/supply-1-back.typ":  "Supply list: sheet 1, back",
		"pages/supply-2-front.typ": "Supply list: sheet 2, front",
		"pages/supply-2-back.typ":  "Supply list: sheet 2, back",
		"shared/check-ups.typ":     "Check-up lists",
		"shared/supply-list.typ":   "Supply list: the items",
		"credit":                   "Back cover: the credit",
		"share-alike":              "Back cover: the share-alike notice",
		"vermont-numbers":          "Back cover: Vermont numbers",
		"vt-alert":                 "Website: VT-Alert",
	}
)

// factsChecklist returns, as Markdown for a GitHub issue, every printed line that carries a phone
// number or a web address, under the page it is on.
func factsChecklist(edition string) (string, error) {
	files, err := printSources()
	if err != nil {
		return "", err
	}
	type section struct {
		title string
		items []string
	}
	var sections []*section
	for _, f := range files {
		data, err := os.ReadFile(f)
		if err != nil {
			return "", err
		}
		cur := &section{title: f}
		if t, ok := sourceTitles[filepath.ToSlash(f)]; ok {
			cur.title = t
		}
		sections = append(sections, cur)
		for _, line := range strings.Split(string(data), "\n") {
			if m := tableRE.FindStringSubmatch(strings.TrimSpace(line)); m != nil && strings.HasSuffix(f, ".toml") {
				cur = &section{title: "Shared text: " + m[1]}
				if t, ok := sourceTitles[m[1]]; ok {
					cur.title = t
				}
				sections = append(sections, cur)
				continue
			}
			text, ok := printedText(f, line)
			if !ok {
				continue
			}
			if titleRE.MatchString(strings.TrimSpace(line)) {
				// #title[Title][The line under it]: the title is the first pair of brackets
				cur.title, _, _ = strings.Cut(strings.TrimPrefix(strings.TrimSpace(line), "#title["), "]")
			}
			if phoneRE.MatchString(text) || webRE.MatchString(text) {
				cur.items = append(cur.items, text)
			}
		}
	}

	var b strings.Builder
	fmt.Fprintf(&b, "Before the fall reprint, check every phone number and web address in the workbook and the supply list (%s edition). Call or open each one, and check that the words around it still hold: names, hours, rules, deadlines. Fix what changed in `pages/` and `shared/`, and tick each box as you go.\n\n", edition)
	b.WriteString("- [ ] `EDITION`: the new edition's month and year\n")
	b.WriteString("- [ ] The monthly link check has been passing (Actions → checks)\n")
	b.WriteString("- [ ] Typst in the `Dockerfile`: move it to a recent release, and check the visual diff on that pull request\n\n")
	for _, s := range sections {
		if len(s.items) == 0 {
			continue
		}
		fmt.Fprintf(&b, "### %s\n\n", s.title)
		for _, it := range s.items {
			if len(it) > 400 {
				it = it[:400] + "…"
			}
			fmt.Fprintf(&b, "- [ ] %s\n", it)
		}
		b.WriteString("\n")
	}
	return b.String(), nil
}
