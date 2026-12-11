## L3: the smallest app, written with Html functions and no template
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-core-BXRowEXKLkwqWwqAQW3Cm6zWyb2FL9AptfvBG9v3YHSu.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-html-RHgdgDPMCEpqZahSZkYMz6koTdqrfYXko4VwJwW1Gnk.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-blitz-6V8zuEYL7do1MYbW1rQ9VrpqYS3KQZGV5NSh9J8GMhRq.tar.zst",
}

import core.App
import html.Html exposing [attr, el, on_click, text, text_of]
import core.View
import core.Ctx

# The smallest desktop app, written against `packages/html` (the web's frontend):
# one hole, two handlers. Milestone M0 runs it headless (`scripts/blitz.sh test`).
Model : { count : I64 }

main = App.{ init!, view }

init! : Str, Ctx(Model) => Model
init! = |_args, _ctx| { count: 0 }

view : View(Model)
view =
	el(
		"div",
		[],
		[
			el("button", [attr("id", "decrement"), on_click(|m| { count: m.count - 1 })], [text("-")]),
			el("span", [attr("id", "count")], [text_of(|m| m.count.to_str())]),
			el("button", [attr("id", "increment"), on_click(|m| { count: m.count + 1 })], [text("+")]),
		],
	)
