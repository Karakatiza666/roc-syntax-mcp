app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Handlers

Model : Handlers.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Handlers.init!(args, ctx)

view : View(Model)
view = Handlers.view

# The op list that boink generates; `main` names it, so the platform runs it.
ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Handlers.ops
