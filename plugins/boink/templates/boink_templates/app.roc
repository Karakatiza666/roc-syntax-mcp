app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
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
# A plain `roc check app.roc` does not see Inbox.roc: boink writes nothing beside the
# sources. `roc check .boink/app/app.roc` after `boink check` works, but then a roc error in
# a hole or handler points into the generated Inbox.roc, not at the template.
# `boink explain Inbox.boink` lists every hole, handler and what each reads and writes.
import core.App
import core.View
import core.Ctx
import core.Template
import Inbox

Model : Inbox.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Inbox.init!(args, ctx)

# `view` is the template as a View. A platform lowers it at run time only when `main` has
# no `ops`, and then calls every hole after every handler.
view : View(Model)
view = Inbox.view

# `ops` is the op list with the read and write sets of the template. With `ops` in `main`
# the platform runs it and calls only the holes that read what a handler wrote (see the
# boink_reactivity template). Leave it out of `main` and the template still runs, slower.
ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Inbox.ops
