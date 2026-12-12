## A keyboard calculator: one keydown match, each branch wakes only the readers of its fields
app [Model, main] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-blitz-3hVnu5EaYi7m4sWQsS6r9PJXudZPhSVJkT4RJCyKEitd.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-core-DXNZoNqGkGS2gBwu7WDHnqHtTLdQsRQ4udRBSgFGeYAe.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-html-CGN9UvTpf88u9xZ4CcePzuspN4m7xbYxPWH28jphRc9q.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Calc

# A keyboard calculator from a template: Calc.boink, compiled by boink (zig/boink/)
# to Calc.roc next to it. One keydown handler on the root decides by the key which
# fields it writes; the keypad buttons do the same with one click handler each.
# tests/e2e/calc_tpl_test.roc counts the hole calls of each key.
Model : Calc.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |flags, ctx| Calc.init!(flags, ctx)

view : View(Model)
view = Calc.view

# The op list (`main` gives it; the platform runs it in place of lowering `view`).
ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Calc.ops
