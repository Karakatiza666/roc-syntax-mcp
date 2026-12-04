## The app root of Theme.boink. Files.roc, next to it, embeds tw.css and logo.svg.
app [Model, init!, view, ops] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/core-EdJmV8RtBJ6Rf7c29mESDitDXYiPWiX916wDTWEhUTM5.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/html-Cu236p2Trd3wDg6uabutK4eoWaWsbsmNhWCtczALzoNw.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/desktop-W2HZUgfuSAzzCheaR7EePWi71n5VeLtNbkbU631Chbu.tar.zst",
}

import core.View
import core.Ctx
import core.Template
import Theme

Model : Theme.Model

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Theme.init!(args, ctx)

view : View(Model)
view = Theme.view

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Theme.ops
