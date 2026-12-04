app [Model, init!, view, ops] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/core-EdJmV8RtBJ6Rf7c29mESDitDXYiPWiX916wDTWEhUTM5.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/html-Cu236p2Trd3wDg6uabutK4eoWaWsbsmNhWCtczALzoNw.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/desktop-W2HZUgfuSAzzCheaR7EePWi71n5VeLtNbkbU631Chbu.tar.zst",
}

import core.View
import core.Ctx
import core.Template
import Handlers

Model : Handlers.Model

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Handlers.init!(args, ctx)

view : View(Model)
view = Handlers.view

# The op list for the `ops` flavor of the platform; the plain platform ignores it.
ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Handlers.ops
