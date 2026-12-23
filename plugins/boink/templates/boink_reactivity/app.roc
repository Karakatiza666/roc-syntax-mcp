app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
}

# Precompiled hole tracking: no signals. boink reads each hole's expression and each
# handler's statements and writes, into `ops`, the model paths every hole reads (its read
# set) and every handler writes (its write set). After a handler the host calls only the
# holes whose read set meets the write set, then writes only the cells that changed.
#
# What a read or write set is (`boink explain Board.boink` prints them all):
#   {title}                         reads title
#   {open_count(cards)}             reads cards (a name passed to a function: the whole path)
#   {cards.count_if(|c| !c.done)}   reads cards.done (an inline item lambda: only its fields)
#   {summary(model)}                reads cards clicks (boink follows `summary` in the script)
#   {Str.inspect(model)}            reads all (`model` passed where boink cannot follow)
#   clicks = clicks + 1             writes clicks
#   card.votes = card.votes + 1     writes cards[].votes (item-local: the list stays)
#   drop(card)                      writes cards, "drop self" (one key read, not the list)
#   cards = cards.append(...)       writes cards, "edits cards" (an edit report)
#   model = reset(model)            writes all (boink cannot see inside `reset`)
#   if c { filter = "open" } else { filter = "all" }   arm 0, arm 1: one set per arm
#   item reads scale / item writes clicks   "outer fields: scale, clicks" of the each:
#                                   a write of either refreshes every item of that list
# boink follows a function of the script into its body, so `summary(model)` reads only the
# fields `summary` reads. It reads all when the function uses its argument whole
# (`whole = |m| Str.inspect(m)`: "reads all (`whole` uses `m` whole at ...)"), or when the
# function is not the script's. A write `model = f(model)` is always "all". Pass a helper the
# fields it needs (`open_count(cards)`), or write the item lambda inline.
#
# Seeing what reran. Build it (`boink build app.roc`), then drive the app with the host's headless
# harness under the check (`./app --boink-ui steps.txt --boink-check`); a script such as
#   mark a
#   click #click
#   expect calls 2              # hole and keys calls of the last update
#   expect delta a calls 2 2    # calls since `mark a`, between 2 and 2
#   labels                      # "labels: holes 14, reading all 0; handlers ... writing all 1"
# fails on a different count. `BOINK_UI_TRACE=FILE` writes the DOM and the call count after
# each step. `--boink-check` also checks the render law (the DOM equals View.render of the
# model) and that no skipped hole went stale ("broken promise: read set: ...").
#
# The tracking needs `ops` in `main` (`main = App.{ init!, view, ops }`, below): the
# platform then runs the template's op list with its sets. Without `ops` it lowers `view`
# at run time, with no sets, and calls every hole after every handler ("reading all 14").
# Measured on this app with `boink build` (hole and keys calls per step, without `ops` ->
# with `ops`), steps in this order:
#   start 23 -> 23, click 23 -> 2, scale 23 -> 3, typing a letter 23 -> 2, vote 19 -> 6,
#   pick 17 -> 2, toggle done 19 -> 6, bump 23 -> 2, filter 19 -> 2, add 25 -> 11,
#   delete 13 -> 7, reset 11 -> 11 (writes all). The DOM was the same at every step.
#
# `computed` (a cached derived value) is not in templates: `{@const x = e}` recomputes in
# each hole that reads x, and only after a write to what e reads.
import core.App
import core.View
import core.Ctx
import core.Template
import Board

Model : Board.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Board.init!(args, ctx)

view : View(Model)
view = Board.view

# The op list that boink generates. `main` names it; a platform reads it with `main.?ops`.
ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Board.ops
