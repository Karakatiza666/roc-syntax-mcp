## L3: the smallest app, written with Html functions and no template
app [Model, init!, view] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-core-8V9AD6huMLa2dmfo67jbZ6KmGLWaTePt1Z9GbYpCvawJ.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-html-47YEuY4gpcbWJDLNdkLyYAcW6RWs9iURUxgZ9XEKNA5U.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-blitz-8uB63S61QrQkhMhPMBmsCuEBtQPjw4Lzcx7j5W7ett1n.tar.zst",
}

import html.Html exposing [attr, el, on_click, text, text_of]
import core.View
import core.Ctx

# The smallest desktop app, written against `packages/html` (the web's frontend):
# one hole, two handlers. Milestone M0 runs it headless (`scripts/blitz.sh test`).
Model : { count : I64 }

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
