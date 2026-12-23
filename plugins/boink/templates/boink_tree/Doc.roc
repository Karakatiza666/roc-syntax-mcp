import core.View
import html.Html
import md.Md

# `Md.parse` never fails and gives plain values: `Md.Block` and `Md.Inline`. The app decides what is
# safe: this view leaves raw HTML out and keeps only http, https and mailto links.
Doc := [].{
	view : Str -> View({})
	view = |text| Html.el("article", [], Md.parse(text, Md.default).map(block))
}

block : Md.Block -> View({})
block = |b|
	match b {
		Para(xs) => Html.el("p", [], xs.map(inline))
		Heading(h) => Html.el("h${h.level.to_str()}", [Html.attr("id", h.id)], h.content.map(inline))
		Rule => Html.el("hr", [], [])
		Code(c) => Html.el("pre", [], [Html.el("code", [], [Html.text(c.text)])])
		Quote(bs) => Html.el("blockquote", [], bs.map(block))
		List(l) => Html.el(if l.ordered "ol" else "ul", [], l.items.map(|item| Html.el("li", [], item.map(block))))
		Table(t) => Html.el("table", [], [row("th", t.head)].concat(t.rows.map(|cells| row("td", cells))))
		Html(_) => Html.text("")
	}

row : Str, List(List(Md.Inline)) -> View({})
row = |tag, cells| Html.el("tr", [], cells.map(|xs| Html.el(tag, [], xs.map(inline))))

inline : Md.Inline -> View({})
inline = |i|
	match i {
		Text(t) => Html.text(t)
		Code(t) => Html.el("code", [], [Html.text(t)])
		Soft => Html.text(" ")
		Hard => Html.el("br", [], [])
		Emph(xs) => Html.el("em", [], xs.map(inline))
		Strong(xs) => Html.el("strong", [], xs.map(inline))
		Link(l) =>
			if safe(l.dest) {
				Html.el("a", [Html.attr("href", l.dest)], l.content.map(inline))
			} else {
				Html.el("span", [], l.content.map(inline))
			}
		Image(im) => Html.text(im.alt)
		Html(_) => Html.text("")
	}

safe : Str -> Bool
safe = |url| ["https://", "http://", "mailto:"].any(|p| url.starts_with(p))

expect Html.render(Doc.view("# Hi *you*"), {}) == "<article><h1 id=\"hi-you\">Hi <em>you</em></h1></article>"

expect Html.render(Doc.view("[x](javascript:a)"), {}) == "<article><p><span>x</span></p></article>"
