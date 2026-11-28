package main

import (
	"encoding/json"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func sharedFixture(t *testing.T) *sharedText {
	t.Helper()
	const data = `{"pages":4,"order":["start","household","power","water"],"blocks":{
	"intro":[{"t":"p","c":[{"t":"text","s":"Plan for "},{"t":"b","c":[{"t":"text","s":"two weeks"}]},{"t":"text","s":" & more."}]},{"t":"p","c":[{"t":"text","s":"Second."}]}],
	"three-questions":[{"t":"h","level":1,"c":[{"t":"text","s":"Ask"}]},{"t":"ol","items":[[{"t":"text","s":"One?"}],[{"t":"text","s":"Two?"}]]},{"t":"p","c":[{"t":"text","s":"“One is none,"},{"t":"text","s":" "},{"t":"br"},{"t":"text","s":" "},{"t":"text","s":"two is one.”"}]}],
	"how-to-use":[{"t":"ol","items":[[{"t":"b","c":[{"t":"text","s":"Walk."}]},{"t":"text","s":" Together."}]]}],
	"contents":[{"t":"dl","items":[{"term":[{"t":"text","s":"water"}],"c":[{"t":"text","s":"Water"}]}]}],
	"vermont-numbers":[{"t":"dl","items":[{"term":[{"t":"text","s":"2-1-1"}],"c":[{"t":"text","s":"Vermont 211"}]}]}],
	"vt-alert":[{"t":"p","c":[{"t":"text","s":"Sign up at "},{"t":"a","href":"https://vtalert.gov","c":[{"t":"text","s":"vtalert.gov"}]},{"t":"text","s":", page "},{"t":"page","id":"water","n":"4"},{"t":"text","s":"."}]}]}}`
	var st sharedText
	if err := json.Unmarshal([]byte(data), &st); err != nil {
		t.Fatal(err)
	}
	return &st
}

func TestSharedHTML(t *testing.T) {
	st := sharedFixture(t)
	for name, want := range map[string]string{
		"intro":           "<p class=\"lede\">Plan for <b>two weeks</b> &amp; more.</p>\n<p class=\"lede own\">Second.</p>",
		"three-questions": "<div class=\"q3\">\n  <div class=\"t\">Ask</div>\n  <ol><li>One?</li><li>Two?</li></ol>\n  <div class=\"say\">“One is none,<br>two is one.”</div>\n</div>",
		"how-to-use":      "<ol class=\"how\">\n  <li><b>Walk.</b> Together.</li>\n</ol>",
		"contents":        "<div class=\"toc\">\n  <span><b>4</b>Water</span>\n</div>",
		"vermont-numbers": "<div class=\"nums\">\n  <b>2-1-1</b><span>Vermont 211</span>\n</div>",
		"vt-alert":        `Sign up at <a href="https://vtalert.gov">vtalert.gov</a>, page 4.`,
	} {
		got, err := st.html(name)
		if err != nil {
			t.Errorf("%s: %v", name, err)
		} else if string(got) != want {
			t.Errorf("%s:\n got %q\nwant %q", name, got, want)
		}
	}
}

func TestSharedHTMLRefusesWhatItCannotShow(t *testing.T) {
	st := sharedFixture(t)
	st.Blocks["how-to-use"] = []block{{T: "p"}}
	st.Blocks["contents"][0].Items[0] = json.RawMessage(`{"term":[{"t":"text","s":"nowhere"}],"c":[]}`)
	for _, name := range []string{"how-to-use", "contents", "no-such-block"} {
		if _, err := st.html(name); err == nil {
			t.Errorf("%s: want an error", name)
		}
	}
}

func TestPrintedText(t *testing.T) {
	for line, want := range map[string]string{
		`#import "/typst/kit.typ": *`:                "",
		`// a note to editors`:                       "",
		`= Heat & fuel`:                              "Heat & fuel",
		`#row[Fuel dealer #blank phone #blank-long]`: "Fuel dealer phone",
		`- *Report damage to Vermont 211:* dial 2-1-1 or go to vermont211.org.`:                               "Report damage to Vermont 211: dial 2-1-1 or go to vermont211.org.",
		`#contact[Food shelves][800-585-2265][Vermont Foodbank lists them at vtfoodbank.org. Or dial 2-1-1.]`: "Food shelves 800-585-2265 Vermont Foodbank lists them at vtfoodbank.org. Or dial 2-1-1.",
		`*VT-Alert:* sign up at #link("https://vtalert.gov")[vtalert.gov] and choose.`:                        "VT-Alert: sign up at vtalert.gov and choose.",
		`First aid classes are on page #pg("firstaid").`:                                                      "First aid classes are on page.",
		`/ 800-222-1222: Poison Center`:                                                                       "800-222-1222: Poison Center",
		`Email info\@knowyoursystems.org.`:                                                                    "Email info@knowyoursystems.org.",
	} {
		got, ok := printedText(line)
		if got != want || ok != (want != "") {
			t.Errorf("%q:\n got %q (%v)\nwant %q", line, got, ok, want)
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
	for _, want := range []string{"vtalert.gov", "dcf.vermont.gov/benefits/fuel", "knowyoursystems.org", "stopthebleed.org", "DisasterAssistance.gov"} {
		if !have[want] {
			t.Errorf("printed address %s was not found (got %v)", want, addrs)
		}
	}
	facts, err := factsChecklist("Test 2026")
	if err != nil {
		t.Fatal(err)
	}
	for _, want := range []string{"### Who to call", "### Back cover", "800-621-3362", "- [ ] 800-222-1222: Poison Center", "### After the emergency"} {
		if !strings.Contains(facts, want) {
			t.Errorf("facts checklist lacks %q", want)
		}
	}
	if strings.Contains(facts, "#") && strings.Contains(strings.ReplaceAll(facts, "###", ""), "#") {
		t.Errorf("facts checklist still carries markup:\n%s", facts)
	}
}

func TestParseInk(t *testing.T) {
	got := parseInk(" 0.00000  0.00000  0.00000 16.56430 CMYK OK\n 1.43982  0.22009  1.07533  4.87244 CMYK OK\nnoise\n")
	if len(got) != 2 || got[0] != [4]float64{0, 0, 0, 16.5643} || got[1][0] != 1.43982 {
		t.Errorf("parseInk = %v", got)
	}
}

func TestFixID(t *testing.T) {
	dir := t.TempDir()
	write := func(name, id string) string {
		p := filepath.Join(dir, name)
		if err := os.WriteFile(p, []byte("%PDF-1.7\nbody\ntrailer << /ID [<"+id+"><"+id+">] >>\n%%EOF\n"), 0o644); err != nil {
			t.Fatal(err)
		}
		return p
	}
	a, b := write("a.pdf", "6ABF7ABD116E522DDBCDC8097AEF6784"), write("b.pdf", "93482019DE0FCA0EFA2C6D1022489703")
	for _, p := range []string{a, b} {
		if err := fixID(p); err != nil {
			t.Fatal(err)
		}
	}
	da, _ := os.ReadFile(a)
	db, _ := os.ReadFile(b)
	if string(da) != string(db) {
		t.Errorf("two files that differ only in /ID still differ:\n%s\n%s", da, db)
	}
	if strings.Contains(string(da), "6ABF7ABD") || len(da) != len("%PDF-1.7\nbody\ntrailer << /ID [<6ABF7ABD116E522DDBCDC8097AEF6784><6ABF7ABD116E522DDBCDC8097AEF6784>] >>\n%%EOF\n") {
		t.Errorf("fixID left %s", da)
	}
}
