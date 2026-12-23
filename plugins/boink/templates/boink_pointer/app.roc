## Pointer input (Boink 0.0.4): hover, a context menu and a long press, ink from `e.samples`,
## wheel and pinch zoom (`e.zoom`, `Input.Pointers`), Shift-click range select (`e.mods`),
## pointer lock. Pointer.boink is the template; a drag with `|capture` and dropped files are in Board.boink.
##
## | Need | Write |
## |---|---|
## | hover | `onhover={\|on\| ...}` (a Bool) |
## | menu, long press | `oncontextmenu\|prevent={\|e\| ...}`, `e.kind == Touch` for a finger |
## | ink, pen | `onpointermove={\|e\| ... e.samples ...}`, `e.pressure`, `e.tilt` |
## | trackpad pinch, Control with the wheel | `onwheel\|prevent={\|w\| if w.zoom ...}` |
## | two-finger pinch, pan | `Input.Pointers`: `down`, `moved`, `up`, then `pinch()`, `pan()` |
## | Shift-click, double click | `onclick={\|e\| ... e.mods.shift ... e.clicks == 2 ...}` on the row |
## | middle, back, forward | `onauxclick={\|e\| ... e.button == Middle ...}` |
## | pointer lock | `onpointerdown\|lock`, `onlock={\|on\| ...}`, `e.movement`, `ctx.unlock_pointer!()` |
##
## Per the 0.0.4 changelog (EV1 to EV8) and the recipe "Pointer input"; only Blitz was run here:
##
## | Host | What it sends |
## |---|---|
## | web | all ten events; the add-on `pointer.js` loads at the first `pointerdown`, `pointerup`, `pointermove`, `pointercancel` or `contextmenu` handler or modifier (`click`, `wheel`, `hover` need none); `\|capture` sets `touch-action: none` unless your CSS sets one; `e.predicted` only here |
## | Blitz | all ten; menu at the secondary press or a finger held 500 ms within 10 px; the moves of one loop pass are one `pointermove` (the rest in `e.samples`); a trackpad pinch is a `wheel` with `zoom`; Escape, a blur or `ctx.unlock_pointer!()` end a lock |
## | DVUI | on containers, canvas, plot, button, label: the pointer set, `onwheel`, `onlock` (no `onhover` in its list); a frame's moves are one `pointermove`; lock is SDL's relative mouse mode |
## | macOS | all ten; menu for the right button and Control-click; pen pressure, tilt, twist; `\|prevent` on `onwheel` and `oncontextmenu` |
##
## Run headless on Blitz (`boink build app.roc`, then `./app --boink-ui steps.txt --boink-check`),
## every step passed:
##   hover #hover                   then: expect text #hover "over"
##   drag #ink 0.1 0.5 0.9 0.5      then: expect text #ink "4" (four moves, one sample each)
##   moves #ink 0.1 0.5 0.3 0.5 0.5 0.5   then: expect text #ink "4" (no button held)
##   wheel #zoom 50                 then: expect text #zoom "1" (a plain wheel: no zoom)
##   pinch #zoom 0.5                then: expect text #zoom "1.5" (a spread is a negative dy)
##   click #look                    then: expect text #lock "locked"
##   raw-motion 30 0                then: expect text #yaw "30"
##   key Escape                     then: expect text #lock "free"
##   click #look, click #free       then: expect text #lock "free" (`ctx.unlock_pointer!()`)
## The harness has no Shift-click and no context click; the expects below cover those.
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import core.TestHost
import Pointer

Model : Pointer.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Pointer.init!(args, ctx)

view : View(Model)
view = Pointer.view

# The op list that boink generates; `main` names it, so the platform runs it.
ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Pointer.ops

# `boink test app.roc` runs these. TestHost sends the host's wire: whole numbers, points in
# hundredths of a px, `X Y LX LY LW LH MX MY B BS F K ID ...` (B the button + 1, BS the held
# buttons, F the modifiers: 2 is Shift, K the kind: 2 is Touch). A wheel is `X Y DX DY DZ Z F`.
start : Model
start = Pointer.fresh

# A finger (kind 2) at x px with the primary button held.
finger : I64, U64 -> Str
finger = |x, id| "${(x * 100).to_str()} 0 0 0 0 0 0 0 1 1 0 2 ${id.to_str()}"

# Two fingers 100 px apart spread to 200 px: the zoom doubles.
expect {
	h = TestHost.start(view, start)
		.fire_on("#zoom", 0, "pointerdown", finger(0, 1))
		.fire_on("#zoom", 0, "pointerdown", finger(100, 2))
		.fire_on("#zoom", 0, "pointermove", finger(200, 2))
	h.model().zoom == 2
}

# A click on row a, then a Shift-click on row c: rows a to c are on.
expect {
	h = TestHost.start(view, start)
		.fire_on("#rows li", 0, "click", "0 0 0 0 0 0 0 0 1 0 0")
		.fire_on("#rows li", 2, "click", "0 0 0 0 0 0 0 0 1 0 2")
	h.model().rows.map(|r| r.on) == [Bool.True, Bool.True, Bool.True, Bool.False]
}

# A long press of a finger is a `contextmenu` of kind Touch.
expect {
	h = TestHost.start(view, start).fire_on("#area", 0, "contextmenu", "500 600 0 0 0 0 0 0 0 0 0 2 1")
	h.model().menu == { open: Bool.True, x: 5, y: 6, touch: Bool.True }
}

# A move with the primary button held and two samples (after `;`, six numbers each).
expect {
	h = TestHost.start(view, start).fire_on("#ink", 0, "pointermove", "0 0 0 0 0 0 0 0 0 1;100 100 0 0 0 0 200 200 0 0 0 0")
	h.model().ink.len() == 2
}

# A wheel zoom of 50 px down halves the zoom.
expect TestHost.start(view, start).fire_on("#zoom", 0, "wheel", "0 0 0 5000 0 1 0").model().zoom == 0.5
