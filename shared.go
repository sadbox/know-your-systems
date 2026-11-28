package main

// The text the website shares with the booklet. It is written once, as Typst markup in
// shared/*.typ. Typst parses it (typst/content.typ, `export`) and hands it over as plain data:
// blocks made of words, bold, italics, links, line breaks and page references. This file turns
// that data into the website's HTML. Typst is the only parser, so the print and the website
// cannot read a line differently, and a construct this file has no HTML for stops the build.

import (
	"encoding/json"
	"fmt"
	"html"
	"html/template"
	"strings"
)

// span is a run of words in a line of shared text.
type span struct {
	T    string // text, b (bold), i (italic), a (link), br (line break), page (a page's number)
	S    string // text: the words
	C    []span // b, i, a: what is inside
	Href string // a
	N    string // page: the number
}

// block is a paragraph, heading or list of shared text.
type block struct {
	T     string // p, h, ul, ol, dl
	C     []span // p, h
	Items []json.RawMessage
}

// term is one entry of a dl block: a term and what it means.
type term struct {
	Term []span
	C    []span
}

// sharedText is every shared block, by its file name in shared/ without ".typ".
type sharedText struct {
	Pages  int
	Order  []string // the interior pages' file names, in print order
	Blocks map[string][]block
}

// sharedText asks Typst for the shared blocks.
func (b *builder) sharedText() (*sharedText, error) {
	raw, err := b.run(b.typst, append(b.typstArgs("eval", "", "", "edition="+b.edition), `{ import "/typst/content.typ": export; export }`)...)
	if err != nil {
		return nil, fmt.Errorf("shared text: %w", err)
	}
	var t sharedText
	if err := json.Unmarshal(raw, &t); err != nil {
		return nil, fmt.Errorf("shared text: %w", err)
	}
	return &t, nil
}

// html is the website's markup for one shared block: {{shared "intro"}} in templates/site.html.
// Each block has the markup site.css styles; a one-paragraph block is that paragraph's words,
// for the template to wrap.
func (t *sharedText) html(name string) (template.HTML, error) {
	blocks, ok := t.Blocks[name]
	if !ok {
		return "", fmt.Errorf("shared %q: typst/content.typ exports no block of that name", name)
	}
	var sb strings.Builder
	fail := func(format string, args ...any) (template.HTML, error) {
		return "", fmt.Errorf("shared/%s.typ: %s", name, fmt.Sprintf(format, args...))
	}
	switch name {
	case "intro": // opening paragraphs; the ones after the first sit closer
		for i, bl := range blocks {
			if bl.T != "p" {
				return fail("only paragraphs go here, found %s", bl.T)
			}
			class := "lede"
			if i > 0 {
				class = "lede own"
			}
			fmt.Fprintf(&sb, "<p class=%q>%s</p>\n", class, spans(bl.C))
		}
	case "three-questions": // a heading, the numbered questions, and the saying
		var title, say []span
		var questions [][]span
		for _, bl := range blocks {
			switch bl.T {
			case "h":
				title = bl.C
			case "ol":
				var err error
				if questions, err = lines(bl); err != nil {
					return fail("%v", err)
				}
			case "p":
				say = bl.C
			default:
				return fail("a heading, a numbered list and a last line go here, found %s", bl.T)
			}
		}
		fmt.Fprintf(&sb, "<div class=\"q3\">\n  <div class=\"t\">%s</div>\n  <ol>", spans(title))
		for _, q := range questions {
			fmt.Fprintf(&sb, "<li>%s</li>", spans(q))
		}
		fmt.Fprintf(&sb, "</ol>\n  <div class=\"say\">%s</div>\n</div>\n", spans(say))
	case "how-to-use": // a numbered list
		if len(blocks) != 1 || blocks[0].T != "ol" {
			return fail("one numbered list goes here")
		}
		items, err := lines(blocks[0])
		if err != nil {
			return fail("%v", err)
		}
		sb.WriteString("<ol class=\"how\">\n")
		for _, it := range items {
			fmt.Fprintf(&sb, "  <li>%s</li>\n", spans(it))
		}
		sb.WriteString("</ol>\n")
	case "contents": // "/ page-file: Title" lines; the page's number is printed, as in the booklet
		entries, err := terms(blocks)
		if err != nil {
			return fail("%v", err)
		}
		sb.WriteString("<div class=\"toc\">\n")
		for _, e := range entries {
			n := t.pageNumber(plain(e.Term))
			if n == 0 {
				return fail("pages/order.txt has no page named %q", plain(e.Term))
			}
			fmt.Fprintf(&sb, "  <span><b>%d</b>%s</span>\n", n, spans(e.C))
		}
		sb.WriteString("</div>\n")
	case "vermont-numbers": // "/ number: what it is for" lines
		entries, err := terms(blocks)
		if err != nil {
			return fail("%v", err)
		}
		sb.WriteString("<div class=\"nums\">\n")
		for _, e := range entries {
			fmt.Fprintf(&sb, "  <b>%s</b><span>%s</span>\n", spans(e.Term), spans(e.C))
		}
		sb.WriteString("</div>\n")
	default: // one paragraph: its words
		if len(blocks) != 1 || blocks[0].T != "p" {
			return fail("one paragraph goes here")
		}
		sb.WriteString(spans(blocks[0].C))
	}
	// A line break written " \ " in the markup carries the spaces around it; HTML wants neither.
	out := strings.ReplaceAll(strings.TrimRight(sb.String(), "\n"), " <br> ", "<br>")
	return template.HTML(out), nil //nolint:gosec // built here from escaped text
}

// pageNumber is the printed number of the interior page whose file is pages/<name>.typ, or 0.
func (t *sharedText) pageNumber(name string) int {
	for i, id := range t.Order {
		if id == name {
			return i + 1
		}
	}
	return 0
}

// spans is a line of shared text as HTML.
func spans(ss []span) string {
	var sb strings.Builder
	for _, s := range ss {
		switch s.T {
		case "text":
			sb.WriteString(html.EscapeString(s.S))
		case "b":
			sb.WriteString("<b>" + spans(s.C) + "</b>")
		case "i":
			sb.WriteString("<i>" + spans(s.C) + "</i>")
		case "a":
			sb.WriteString(`<a href="` + html.EscapeString(s.Href) + `">` + spans(s.C) + "</a>")
		case "br":
			sb.WriteString("<br>")
		case "page":
			sb.WriteString(html.EscapeString(s.N))
		}
	}
	return sb.String()
}

// plain is a line's words alone.
func plain(ss []span) string {
	var sb strings.Builder
	for _, s := range ss {
		sb.WriteString(s.S)
		sb.WriteString(plain(s.C))
	}
	return strings.TrimSpace(sb.String())
}

// lines is the items of a bullet or numbered list.
func lines(b block) ([][]span, error) {
	out := make([][]span, len(b.Items))
	for i, raw := range b.Items {
		if err := json.Unmarshal(raw, &out[i]); err != nil {
			return nil, err
		}
	}
	return out, nil
}

// terms is the entries of the one term list a block file holds.
func terms(blocks []block) ([]term, error) {
	if len(blocks) != 1 || blocks[0].T != "dl" {
		return nil, fmt.Errorf(`only "/ term: words" lines go here`)
	}
	out := make([]term, len(blocks[0].Items))
	for i, raw := range blocks[0].Items {
		if err := json.Unmarshal(raw, &out[i]); err != nil {
			return nil, err
		}
	}
	return out, nil
}
