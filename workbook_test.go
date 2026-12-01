package main

import (
	"bytes"
	"encoding/json"
	"html/template"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestStars(t *testing.T) {
	for in, want := range map[string]string{
		"Plan for *two weeks* & more.":                   "Plan for <b>two weeks</b> &amp; more.",
		"*VT-Alert:* sign up at vtalert.gov and choose.": `<b>VT-Alert:</b> sign up at <a href="https://vtalert.gov">vtalert.gov</a> and choose.`,
		"Read creativecommons.org/licenses/by-sa/4.0":    `Read <a href="https://creativecommons.org/licenses/by-sa/4.0">creativecommons.org/licenses/by-sa/4.0</a>`,
		"Written by us. {edition}.":                      "Written by us. March 2027.",
		"Email info@knowyoursystems.org.":                "Email info@knowyoursystems.org.",
	} {
		if got := string(stars(in, "March 2027")); got != want {
			t.Errorf("stars(%q):\n got %q\nwant %q", in, got, want)
		}
	}
}

// The website's template lays out the shared text as it is in shared/text.toml.
func TestSiteLaysOutSharedText(t *testing.T) {
	const data = `{"intro":{"paragraphs":["Plan for *two weeks*.","Second."]},
	"three-questions":{"title":"Ask","questions":["One?","Two?"],"saying":["“One is none,","two is one.”"]},
	"how-to-use":{"steps":["*Walk.* Together."]},
	"contents":{"entries":[["water","Water"]]},
	"vermont-numbers":{"numbers":[["2-1-1","Vermont 211"]]},
	"vt-alert":{"text":"*VT-Alert:* vtalert.gov"},"credit":{"text":"Made here. {edition}."},"share-alike":{"text":"*Share it.*"}}`
	var shared map[string]any
	if err := json.Unmarshal([]byte(data), &shared); err != nil {
		t.Fatal(err)
	}
	order := []string{"start", "household", "power", "water"}
	tpl, err := template.New("site").Funcs(template.FuncMap{
		"stars":     func(s string) template.HTML { return stars(s, "March 2027") },
		"pageno":    func(name string) (int, error) { return pageNumber(order, name) },
		"kit":       kitCardOf,
		"commitURL": func(string) bool { return false },
	}).ParseGlob(filepath.Join("templates", "*.html"))
	if err != nil {
		t.Fatal(err)
	}
	var buf bytes.Buffer
	if err := tpl.ExecuteTemplate(&buf, "site-index", siteData{Shared: shared, Kit: map[string]download{}}); err != nil {
		t.Fatal(err)
	}
	page := buf.String()
	for _, want := range []string{
		`<p class="lede">Plan for <b>two weeks</b>.</p>`,
		`<p class="lede own">Second.</p>`,
		`<div class="t">Ask</div>`,
		`<ol><li>One?</li><li>Two?</li></ol>`,
		`<div class="say">“One is none,<br>two is one.”</div>`,
		`<li><b>Walk.</b> Together.</li>`,
		`<span><b>4</b>Water</span>`,
		`<b>2-1-1</b><span>Vermont 211</span>`,
		`<b>VT-Alert:</b> <a href="https://vtalert.gov">vtalert.gov</a>`,
		`Made here. March 2027.`,
		`<b>Share it.</b>`,
	} {
		if !strings.Contains(page, want) {
			t.Errorf("the page lacks %s", want)
		}
	}
	shared["contents"] = map[string]any{"entries": []any{[]any{"nowhere", "Nowhere"}}}
	if err := tpl.ExecuteTemplate(&buf, "site-index", siteData{Shared: shared, Kit: map[string]download{}}); err == nil {
		t.Error("a contents entry for a page that is not in pages/order.txt: want an error")
	}
}

// Both pages carry the license notice and invite changes; the source and AGENTS.md are linked from
// the print kit only. The landing page says who the information is from and what Claude did. Both
// pages' footers say the website's own content has the workbook's license.
func TestSiteOffersBookletsAndEditing(t *testing.T) {
	tpl, err := template.New("site").Funcs(template.FuncMap{
		"stars":     func(s string) template.HTML { return stars(s, "March 2027") },
		"pageno":    func(string) (int, error) { return 1, nil },
		"kit":       kitCardOf,
		"commitURL": func(string) bool { return false },
	}).ParseGlob(filepath.Join("templates", "*.html"))
	if err != nil {
		t.Fatal(err)
	}
	shared := map[string]any{}
	for _, k := range []string{"intro", "three-questions", "how-to-use", "contents", "vermont-numbers", "vt-alert", "credit"} {
		shared[k] = map[string]any{"text": "x", "title": "x"}
	}
	shared["share-alike"] = map[string]any{"text": "*Share it.* Share alike."}
	data := siteData{Shared: shared, Kit: map[string]download{"proof": {}, "cover": {}, "interior": {}, "laminated": {}}, KitPath: kitPath, Repo: repoURL, RepoName: "github.com/sadbox/know-your-systems"}
	render := func(name string) string {
		t.Helper()
		var buf bytes.Buffer
		if err := tpl.ExecuteTemplate(&buf, name, data); err != nil {
			t.Fatal(err)
		}
		return buf.String()
	}
	for _, c := range []struct {
		page, html string
		want       []string
	}{
		{"landing page", render("site-index"), []string{
			`href="#make">Print booklets for your town</a>`,
			`<a class="btn" href="print-kit/">Open the print kit</a>`,
			`<a href="print-kit/#edit">Make your own edition</a>`,
			`<b>Share it.</b> Share alike.`,
			`<section class="wrap block" id="who">`,
			`all come from people`,
			`Claude, an AI assistant, helped us with the design of the booklet.`,
			`The words and pictures on this website are shared under <a href="https://creativecommons.org/licenses/by-sa/4.0/">CC BY-SA 4.0</a>`,
		}},
		{"print kit", render("site-kit"), []string{
			`<a href="#edit">Make your own edition</a>`,
			`<section class="block" id="edit">`,
			`<b>Share it.</b> Share alike.`,
			`<a href="` + repoURL + `">github.com/sadbox/know-your-systems</a>`,
			`<a href="` + repoURL + `/blob/main/AGENTS.md">`,
			`<a href="https://creativecommons.org/licenses/by-sa/4.0/">CC BY-SA 4.0</a>`,
			`<a href="` + repoURL + `/blob/main/LICENSE">MIT license</a>`,
			`The words and pictures on this website are shared under <a href="https://creativecommons.org/licenses/by-sa/4.0/">CC BY-SA 4.0</a>`,
			`The workbook, the supply list and this website (their words and pictures, and the PDFs) are under`,
			`Only the code is under the`,
		}},
	} {
		for _, want := range c.want {
			if !strings.Contains(c.html, want) {
				t.Errorf("the %s lacks %s", c.page, want)
			}
		}
	}
	if strings.Contains(render("site-index"), "github.com") {
		t.Error("the landing page links to the source; that belongs on the print kit page")
	}
}

func TestCommitURL(t *testing.T) {
	for c, want := range map[string]bool{
		"8be63a8": true, "8be63a8f0c1d2e3f4a5b6c7d8e9f0a1b2c3d4e5f": true,
		"": false, "unknown": false, "8be63a8-dirty": false, "v1.0-3-g8be63a8": false, "8be63": false,
	} {
		if got := commitURL(c); got != want {
			t.Errorf("commitURL(%q) = %v, want %v", c, got, want)
		}
	}
}

func TestPrintedText(t *testing.T) {
	for _, c := range []struct{ file, line, want string }{
		{"pages/water.typ", `#import "/typst/kit.typ": *`, ""},
		{"pages/water.typ", `// a note to editors`, ""},
		{"pages/heat.typ", `#title[Heat & fuel][Most furnaces quit when the power does.]`, "Heat & fuel Most furnaces quit when the power does."},
		{"pages/heat.typ", `#row[Fuel dealer #blank phone #blank-long]`, "Fuel dealer phone"},
		{"pages/water.typ", `#options[Does it need electricity? #cb[yes] #cb[no, it is gravity-fed]]`, "Does it need electricity? yes no, it is gravity-fed"},
		{"pages/after.typ", `- *Report damage to Vermont 211:* dial 2-1-1 or go to vermont211.org.`, "Report damage to Vermont 211: dial 2-1-1 or go to vermont211.org."},
		{"pages/help.typ", `#contact[Food shelves][800-585-2265][Vermont Foodbank lists them at vtfoodbank.org. Or dial 2-1-1.]`, "Food shelves 800-585-2265 Vermont Foodbank lists them at vtfoodbank.org. Or dial 2-1-1."},
		{"pages/people.typ", `First aid classes are on page #pg("firstaid").`, "First aid classes are on page."},
		{"pages/warm.typ", `#checklist(check-ups.deep-winter)`, ""},
		{"pages/back-cover.typ", `Email info\@knowyoursystems.org.`, "Email info@knowyoursystems.org."},
		{"shared/supply-list.typ", `#let food = [`, ""},
		{"shared/supply-list.typ", `- Cash in small bills, \$200 or more`, "Cash in small bills, $200 or more"},
		{"shared/text.toml", `# A number, then what it is for.`, ""},
		{"shared/text.toml", `  ["800-222-1222", "Poison Center"],`, "800-222-1222 Poison Center"},
		{"shared/text.toml", `text = "*VT-Alert:* sign up at vtalert.gov and choose."`, "VT-Alert: sign up at vtalert.gov and choose."},
	} {
		got, ok := printedText(c.file, c.line)
		if got != c.want || ok != (c.want != "") {
			t.Errorf("%s: %q:\n got %q (%v)\nwant %q", c.file, c.line, got, ok, c.want)
		}
	}
}

// The checks read the real sources: every address and phone number found has to be one that prints.
func TestPrintedAddressesAndFacts(t *testing.T) {
	addrs, err := printedAddresses()
	if err != nil {
		t.Fatal(err)
	}
	have := map[string]bool{}
	for _, a := range addrs {
		have[a] = true
		if strings.Contains(a, "typst") || strings.HasSuffix(a, ".typ") {
			t.Errorf("%q is not a printed address", a)
		}
	}
	for _, want := range []string{"vtalert.gov", "dcf.vermont.gov/benefits/fuel", "knowyoursystems.org", "stopthebleed.org", "DisasterAssistance.gov", "creativecommons.org/licenses/by-sa/4.0"} {
		if !have[want] {
			t.Errorf("printed address %s was not found (got %v)", want, addrs)
		}
	}
	facts, err := factsChecklist("Test 2026")
	if err != nil {
		t.Fatal(err)
	}
	for _, want := range []string{"### Who to call", "### Back cover", "800-621-3362", "### Back cover: Vermont numbers", "- [ ] 800-222-1222 Poison Center", "### After the emergency", "### Website: VT-Alert"} {
		if !strings.Contains(facts, want) {
			t.Errorf("facts checklist lacks %q", want)
		}
	}
	if strings.Contains(strings.ReplaceAll(facts, "###", ""), "#") {
		t.Errorf("facts checklist still carries markup:\n%s", facts)
	}
}

func TestParseInk(t *testing.T) {
	got := parseInk(" 0.00000  0.00000  0.00000 16.56430 CMYK OK\n 1.43982  0.22009  1.07533  4.87244 CMYK OK\nnoise\n")
	if len(got) != 2 || got[0] != [4]float64{0, 0, 0, 16.5643} || got[1][0] != 1.43982 {
		t.Errorf("parseInk = %v", got)
	}
}

func TestSwallowed(t *testing.T) {
	for _, c := range []struct {
		name  string
		spare float64
		marks []float64
		grows bool
		want  bool
	}{
		{"a sound page: the marks are a hundredth of a share apart", 0.32, []float64{7.79984, 7.8}, false, false},
		{"one block took it all: the marks coincide", 0.45, []float64{7.8, 7.8}, false, true},
		{"a full page has nothing to share", 0.01, []float64{7.8, 7.8}, false, false},
		{"a page that uses #grow", 0.28, []float64{7.68, 7.68}, true, false},
		{"a sheet carries no marks", 0.25, nil, false, false},
	} {
		if got := swallowed(c.spare, c.marks, c.grows); got != c.want {
			t.Errorf("%s: swallowed = %v, want %v", c.name, got, c.want)
		}
	}
}

func TestStampSeesASave(t *testing.T) {
	t.Chdir(t.TempDir())
	if err := os.MkdirAll("pages", 0o755); err != nil {
		t.Fatal(err)
	}
	write := func(name, text string, at time.Time) {
		t.Helper()
		p := filepath.Join("pages", name)
		if err := os.WriteFile(p, []byte(text), 0o644); err != nil {
			t.Fatal(err)
		}
		if err := os.Chtimes(p, at, at); err != nil {
			t.Fatal(err)
		}
	}
	t0 := time.Date(2026, 11, 28, 12, 0, 0, 0, time.UTC)
	write("water.typ", "one", t0)
	a := stamp()
	if b := stamp(); b != a {
		t.Errorf("stamp changed with nothing saved: %v then %v", a, b)
	}
	write("water.typ", "two", t0.Add(time.Second))
	b := stamp()
	if b == a {
		t.Error("stamp did not change when a file was saved")
	}
	write("food.typ", "new", t0)
	if c := stamp(); c == b {
		t.Error("stamp did not change when a file was added")
	}
}
