## L3: the smallest app, written with Html functions and no template
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-core-6K9CeJ11m8SMhoGGPrS7LT6AoXW8FjHWnUsF6frBafCf.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-html-FvwTRcQpNQFdMLZHa8CioYKD4WXxzheJFJ1DGzcxoSBg.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-blitz-Fi8AzUT4ze6sjUYWPS2oJNzbqKYDfUGXTwbGjYGZWgni.tar.zst",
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
