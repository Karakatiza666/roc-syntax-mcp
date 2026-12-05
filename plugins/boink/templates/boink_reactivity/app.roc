app [Model, init!, view, ops] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-core-8V9AD6huMLa2dmfo67jbZ6KmGLWaTePt1Z9GbYpCvawJ.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-html-47YEuY4gpcbWJDLNdkLyYAcW6RWs9iURUxgZ9XEKNA5U.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-blitz-8uB63S61QrQkhMhPMBmsCuEBtQPjw4Lzcx7j5W7ett1n.tar.zst",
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
#   {summary(model)}                reads all (`model`, or a function of it)
#   clicks = clicks + 1             writes clicks
#   card.votes = card.votes + 1     writes cards[].votes (item-local: the list stays)
#   drop(card)                      writes cards, "drop self" (one key read, not the list)
#   cards = cards.append(...)       writes cards, "edits cards" (an edit report)
#   model = reset(model)            writes all (boink cannot see inside `reset`)
#   if c { filter = "open" } else { filter = "all" }   arm 0, arm 1: one set per arm
#   item reads scale / item writes clicks   "outer fields: scale, clicks" of the each:
#                                   a write of either refreshes every item of that list
# A helper that takes the whole model, in a hole or in `model = f(model)`, is "all". Pass it
# the fields it needs (`open_count(cards)`), or write the item lambda inline.
#
# Seeing what reran. Build with `ops` (below), then drive the app with the host's headless
# harness under the check (`./app --boink-ui steps.txt --boink-check`); a script such as
#   mark a
#   click #click
#   expect calls 2              # hole and keys calls of the last update
#   expect delta a calls 2 2    # calls since `mark a`, between 2 and 2
#   labels                      # "labels: holes 14, reading all 1; handlers ... writing all 1"
# fails on a different count. `BOINK_UI_TRACE=FILE` writes the DOM and the call count after
# each step. `--boink-check` also checks the render law (the DOM equals View.render of the
# model) and that no skipped hole went stale ("broken promise: read set: ...").
#
# Measured on this app (hole and keys calls per step, plain platform -> ops flavor):
#   start 23 -> 23, click 23 -> 2, scale 23 -> 4, typing a letter 23 -> 3, vote 19 -> 6,
#   pick 17 -> 3, toggle done 19 -> 6, bump 19 -> 2, filter 19 -> 3, add 25 -> 11,
#   delete 13 -> 5, reset 11 -> 11 (writes all). The DOM was the same at every step.
#
# The bundle in this header is the PLAIN desktop platform: it requires only Model, init!
# and view, lowers `view` at run time with no sets, and so calls every hole after every
# handler ("reading all 14"). The tracking above needs the `ops` flavor, which the bundle
# does not carry: make it from the bundle's own main.roc and swap it in for this build:
#   mkdir pf && tar --zstd -xf <the desktop .tar.zst> -C pf    # keep targets/ beside it
#   boink flavor --platform=blitz --axes=ops -o pf/ops.roc pf/main.roc
#   boink build --roc=roc --replace-dep <the desktop URL of the header> pf/ops.roc app.roc
# (The SDK archive has bin/boink-build, which does this with its own ops.roc.)
#
# `computed` (a cached derived value) is not in templates: `{@const x = e}` recomputes in
# each hole that reads x, and only after a write to what e reads.
import core.View
import core.Ctx
import core.Template
import Board

Model : Board.Model

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Board.init!(args, ctx)

view : View(Model)
view = Board.view

# Exposed but unused by the plain platform; the ops flavor fails without it ("You have a
# definition named ops, but it is not listed in your app header").
ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Board.ops
