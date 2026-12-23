## A keyboard calculator: one keydown match, each branch wakes only the readers of its fields
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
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
ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Calc.ops
