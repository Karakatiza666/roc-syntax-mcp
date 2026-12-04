## A keyboard calculator: one keydown match, each branch wakes only the readers of its fields
app [Model, init!, view, ops] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/desktop-W2HZUgfuSAzzCheaR7EePWi71n5VeLtNbkbU631Chbu.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/core-EdJmV8RtBJ6Rf7c29mESDitDXYiPWiX916wDTWEhUTM5.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/html-Cu236p2Trd3wDg6uabutK4eoWaWsbsmNhWCtczALzoNw.tar.zst",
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
