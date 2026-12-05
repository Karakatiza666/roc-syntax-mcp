## A keyboard calculator: one keydown match, each branch wakes only the readers of its fields
app [Model, init!, view, ops] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-blitz-8uB63S61QrQkhMhPMBmsCuEBtQPjw4Lzcx7j5W7ett1n.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-core-8V9AD6huMLa2dmfo67jbZ6KmGLWaTePt1Z9GbYpCvawJ.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-html-47YEuY4gpcbWJDLNdkLyYAcW6RWs9iURUxgZ9XEKNA5U.tar.zst",
}

import core.View
import core.Ctx
import core.Template
import Calc

# A keyboard calculator from a template: Calc.boink, compiled by boink (zig/boink/)
# to Calc.roc next to it. One keydown handler on the root decides by the key which
# fields it writes; the keypad buttons do the same with one click handler each.
# tests/e2e/calc_tpl_test.roc counts the hole calls of each key.
Model : Calc.Model

init! : Str, Ctx(Model) => Model
init! = |flags, ctx| Calc.init!(flags, ctx)

view : View(Model)
view = Calc.view

# The op list for the release-ops platform flavor (scripts/roc-build-app.sh).
ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Calc.ops
