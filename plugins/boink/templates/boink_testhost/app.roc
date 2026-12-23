app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
}

# Unit tests of a template app with core.TestHost, plus the desktop's headless harness,
# which clicks, checks and takes PNG screenshots. Both need only the bundles in this
# header: TestHost is in core, and the harness is in the desktop host.
#
# Run the expects with `boink test --roc=roc app.roc`, which regenerates Groceries.roc
# first, or with `roc test .boink/app/app.roc` after `boink check` (a plain `roc test
# app.roc` does not see Groceries.roc: boink writes it only into .boink/). `roc check` and
# `boink check` type-check the expects but run none of them.
import core.App
import core.View
import core.Ctx
import core.Template
import core.TestHost
import Groceries

Model : Groceries.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Groceries.init!(args, ctx)

# TestHost takes this `view`, never `ops`, so it has none of the template's read sets: after
# each handler it calls every hole, as a platform does for an app whose `main` has no `ops`.
view : View(Model)
view = Groceries.view

ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Groceries.ops

empty : Model
empty = { draft: "", items: [], next_id: 1, note: "" }

three : Model
three = { ..empty, draft: "jam", next_id: 4, items: [{ id: 1, name: "a", done: Bool.False }, { id: 2, name: "b", done: Bool.False }, { id: 3, name: "c", done: Bool.False }] }

# TestHost.start takes a start model and does not call init!. A TestHost is a value: each
# step returns a new host, so you can keep the old one and compare.
expect {
	h0 = TestHost.start(view, empty)
	# fire_on(selector, nth, event, data). `data` is what the host sends: the value for
	# `input`, "true"/"false" for a checkbox `change`, "" for `click`. The handler runs at the
	# matched element only (no bubbling).
	h1 = h0.fire_on("#draft", 0, "input", "milk")
	h2 = h1.fire_on("#add", 0, "click", "")
	h2.model().items == [{ id: 1, name: "milk", done: Bool.False }]
		and h2.model().draft == ""
		# html() prints the live DOM. bind:value shows as a value="" attribute.
		and h2.html() == "<div id=\"app\"><input id=\"draft\" aria-label=\"New item\" value=\"\"><button id=\"add\">Add</button><ul><li><label><input type=\"checkbox\"> milk</label></li></ul><span id=\"left\">1 left</span><button id=\"clear\">Clear done</button><button id=\"note\">Note</button><p id=\"noted\"></p></div>"
		# The render law: the live DOM after the updates equals a fresh static render of the
		# model.
		and h2.lawful()
		and h2.html() == View.render(view, h2.model())
		and h2.count("ul li") == 1
}

# evals() and writes() count the last step only. evals() counts the hole calls AND the key
# calls of an {#each}, so it grows with the list: Add made 8 calls with one old item and 12
# with three. writes() counts DOM writes: 8 either way. To test that only what changed was
# written, assert writes(). An evals() count breaks as soon as the data grows.
# TRAP: evals() does not show the template's read sets. The Note click writes only `note`,
# yet evals() is 10, every hole; the desktop build of this app, whose `main` names `ops`,
# calls 1 hole for that click (`expect calls` in the harness, below).
expect {
	one = TestHost.start(view, { ..empty, draft: "jam", next_id: 2, items: [{ id: 1, name: "a", done: Bool.False }] }).fire_on("#add", 0, "click", "")
	more = TestHost.start(view, three).fire_on("#add", 0, "click", "")
	note = TestHost.start(view, three).fire_on("#note", 0, "click", "")
	one.evals() == 8 and more.evals() == 12 and one.writes() == 8 and more.writes() == 8 and note.evals() == 10 and note.writes() == 1
}

# TRAP: `nth` counts only the matches that have a handler for the event. Of "button" with
# "click", #add is 0, #clear 1 and #note 2. Of "input" with "change", the first checkbox
# is 0, because #draft has no change handler. A selector that matches no element with
# such a handler crashes the test ("no element matches the selector: #nope click"), so a
# typo is loud.
# Selectors support `tag.class#id` compounds and descendants ("ul li"), but no `>` and no
# attribute selectors.
expect {
	noted = TestHost.start(view, three).fire_on("button", 2, "click", "")
	ticked = TestHost.start(view, three).fire_on("input", 1, "change", "true")
	noted.model().note == "noted"
		and ticked.model().items.map(|i| i.done) == [Bool.False, Bool.True, Bool.False]
		and ticked.html().contains("2 left")
}

# ----------------------------------------------------------------------------------
# The headless desktop harness runs the app on a real Blitz document, with no window and
# synthetic input. Every binary built on the desktop platform has it, with nothing else to
# install:
#
#   boink build --roc=roc app.roc           # the binary is app
#   ./app --boink-ui look.txt --boink-check
#
# look.txt has one step per line. SEL is a CSS selector, quoted when it has a space, and
# `@n` picks the nth match:
#
#   size 320 200
#   type #draft "milk"
#   click #add
#   type #draft "eggs"
#   click #add
#   expect count li 2
#   mark a
#   click #note
#   expect text #noted "noted"
#   expect calls 1                # hole and keys calls of the last update
#   toggle "li input" @1
#   expect calls 2
#   expect text #left "1 left"
#   expect delta a calls 3 3      # calls since `mark a`, from 3 to 3
#   labels                        # prints "labels: holes 5, reading all 0; handlers ..."
#   expect law
#   screenshot shots/list.png
#   expect pixels list.png
#
# - `expect calls` and `labels` show which holes ran, so they depend on `main`. The counts
#   above are this app's, whose `main` names `ops`: the platform runs the template's op list
#   with its read sets. Drop `ops` from `main = App.{ init!, view, ops }` and the platform
#   lowers `view` and calls every hole: the script fails with "FAIL 8 hole call(s) in the
#   last update, expected 1", then 6 for the toggle and 14 since `mark a`, and `labels`
#   prints "reading all 5", meaning every hole reads all.
# - `--boink-check` also checks the render law after every step, and with `ops` it checks
#   that no hole it skipped went stale.
# - `screenshot PATH` writes a PNG painted on the CPU with vello_cpu. It is deterministic:
#   the bundled font only, at scale 1. PATH is relative to the working directory, and
#   missing directories are created. The viewport is 480x640 unless `size W H [SCALE]` sets
#   it. `scheme dark` sets prefers-color-scheme, and the PNG changes only if the app's CSS
#   reacts to it.
# - `expect pixels FILE [TOL] [PERMILLE]` compares against a pixel golden. FILE is next to
#   the script. `BOINK_BLESS=1 ./app --boink-ui look.txt` writes it. On a mismatch the
#   step prints "FAIL list.png: 611 of 64000 pixels differ by more than 32 ..." and writes
#   the actual image to .tmp/blitz/ui/actual/list.png under the working directory.
# - A failed step prints a `FAIL ...` line, the script goes on, and the exit status is 1. A
#   script needs no window or display, so it is the desktop's CI test.
# - The `.scm` spec runner for the desktop (`--boink-spec`) is NOT in this host. It is a
#   test-only build of the host from the Boink repository (see Shopping.boink).
#
# To get a PNG of the real window instead (this opens a window, so it needs a display):
#   ./app --boink-screenshot first.png --boink-screenshot-end last.png --boink-exit-after 3000
