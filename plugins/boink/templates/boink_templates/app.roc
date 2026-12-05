app [Model, init!, view, ops] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-core-8V9AD6huMLa2dmfo67jbZ6KmGLWaTePt1Z9GbYpCvawJ.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-html-47YEuY4gpcbWJDLNdkLyYAcW6RWs9iURUxgZ9XEKNA5U.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-blitz-8uB63S61QrQkhMhPMBmsCuEBtQPjw4Lzcx7j5W7ett1n.tar.zst",
}

# A template app: Inbox.boink next to this file. boink turns it into the type module
# Inbox.roc, which exports `Model`, every type alias of `<script>`, `init!` (and the rest of
# `<script module>`), `view : View(Model)` and `ops`. app.roc stays plain Roc and only
# forwards them. The header still needs core and html: the generated module imports
# core.View, core.Attr, core.Template and html.Anim.
#
# Run the template compiler through the app, not on the .boink alone:
#   boink check --roc=roc app.roc     # compiles every .boink of this directory into
#   boink build --roc=roc app.roc     # .boink/app/ (a staged copy), runs roc on it, and
#   boink run --roc=roc app.roc       # reports roc's errors at the .boink line.
# A plain `roc check app.roc` needs Inbox.roc written first (`boink gen .`), and then a roc
# error in a hole or handler points into the generated Inbox.roc, not at the template.
# `boink explain Inbox.boink` lists every hole, handler and what each reads and writes.
import core.View
import core.Ctx
import core.Template
import Inbox

Model : Inbox.Model

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Inbox.init!(args, ctx)

# The plain desktop platform (the bundle in this header) requires only Model, init! and
# view: it lowers `view` at run time, so every hole is called after every handler.
view : View(Model)
view = Inbox.view

# `ops` is the op list with the read and write sets of the template. Only the `ops` flavor
# of the platform reads it (its `requires` names `ops`), and calls only the holes that read
# what a handler wrote (see the boink_reactivity template). The plain platform ignores it, so
# exposing it costs nothing and lets the same app.roc build on both.
ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Inbox.ops
