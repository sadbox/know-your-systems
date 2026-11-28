package main

// The text the website shares with the booklet is shared/text.toml: plain words, with *stars*
// around the ones to print bold. Typst reads the file for the print (typst/content.typ) and hands
// the same file to this program as JSON (Go's standard library reads JSON, not TOML).
// templates/site.html lays it out; the two functions here are all the template needs.

import (
	"encoding/json"
	"fmt"
	"html"
	"html/template"
	"os"
	"strings"
)

// sharedText is shared/text.toml as Typst reads it: tables of strings and lists.
func (b *builder) sharedText() (map[string]any, error) {
	raw, err := b.run(b.typst, append(b.typstArgs("eval", "", ""), `toml("/shared/text.toml")`)...)
	if err != nil {
		return nil, fmt.Errorf("shared/text.toml: %w", err)
	}
	var t map[string]any
	if err := json.Unmarshal(raw, &t); err != nil {
		return nil, fmt.Errorf("shared/text.toml: %w", err)
	}
	return t, nil
}

// stars is a line of shared text as HTML: *stars* make words bold, a web address becomes a link,
// and {edition} is the edition.
func stars(s, edition string) template.HTML {
	var sb strings.Builder
	for i, part := range strings.Split(strings.ReplaceAll(s, "{edition}", edition), "*") {
		part = html.EscapeString(part)
		// webRE's match starts with the character before the address, when there is one.
		part = webRE.ReplaceAllStringFunc(part, func(m string) string {
			addr := webRE.FindStringSubmatch(m)[1]
			return strings.TrimSuffix(m, addr) + `<a href="https://` + addr + `">` + addr + "</a>"
		})
		if i%2 == 1 {
			part = "<b>" + part + "</b>"
		}
		sb.WriteString(part)
	}
	return template.HTML(sb.String()) //nolint:gosec // escaped above; the tags are the ones added here
}

// interiorOrder is pages/order.txt: the inside pages' file names, in the order they print.
func interiorOrder() ([]string, error) {
	data, err := os.ReadFile("pages/order.txt")
	if err != nil {
		return nil, fmt.Errorf("%w (run this from the checkout)", err)
	}
	var order []string
	for _, line := range strings.Split(string(data), "\n") {
		if line = strings.TrimSpace(line); line != "" && !strings.HasPrefix(line, "#") {
			order = append(order, line)
		}
	}
	return order, nil
}

// pageNumber is the printed number of the inside page whose file is pages/<name>.typ.
func pageNumber(order []string, name string) (int, error) {
	for i, id := range order {
		if id == name {
			return i + 1, nil
		}
	}
	return 0, fmt.Errorf("pages/order.txt has no page named %q", name)
}
