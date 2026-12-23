## L3: View.switch keeps a cached branch per key, where a template's {#key} remounts
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
}

import core.App
import html.Html exposing [attr, each, el, on_click, text, text_of]
import core.View
import core.Lens
import core.Ctx

# Keys that take many values (docs/BOINK_SIGNALS.md 8.1, E8).
# `View.remount` (`{#key e}` of a template) keeps one template and remounts its part
# for each new key. `View.switch` on a key its branch reads keeps a template for each
# key it shows, and frees those no block uses past a few. Each row has a switch on
# its own value: a lookup among as many cached branches as rows.
# The Blitz copy of examples/keys/app.roc (only the header differs; the web's test is
# tests/e2e/keys_test.roc). tests/blitz/perf/keys.scm bumps the key thousands of times
# (live templates, the engine's heap and the live Roc allocations stay flat) and shifts
# the rows (entries looked at per lookup).
Row : { i : U64, v : U64 }

Model : { n : U64, rows : List(Row) }

main = App.{ init!, view }

init! : Str, Ctx(Model) => Model
init! = |_flags, _ctx| { n: 0, rows: [] }

rows_lens : Lens(Model, List(Row))
rows_lens = Lens.new(|m| m.rows, |m, f| { ..m, rows: f(m.rows) })

row_view : View(Row)
row_view = el("li", [], [View.switch(|r| r.v.to_str(), |k| el("i", [], [text(k)]))])

view : View(Model)
view =
	el(
		"div",
		[],
		[
			el("button", [attr("id", "bump"), on_click(|m| { ..m, n: m.n + 1 })], [text("bump")]),
			el("button", [attr("id", "rows"), on_click(|m| { ..m, rows: (0.U64..<2000).iter().map(|i| { i, v: i }).collect() })], [text("rows")]),
			el("button", [attr("id", "shift"), on_click(|m| { ..m, rows: m.rows.map(|r| { ..r, v: r.v + 1 }) })], [text("shift")]),
			View.remount(|m| m.n.to_str(), el("p", [attr("id", "k")], [text_of(|m| m.n.to_str()), el("input", [attr("id", "in")], [])])),
			View.switch(|m| m.n.to_str(), |k| el("b", [attr("id", "s")], [text(k)])),
			el("ul", [attr("id", "list")], [each(rows_lens, |r| r.i.to_str(), row_view)]),
		],
	)
