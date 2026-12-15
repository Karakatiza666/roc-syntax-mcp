app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-core-6K9CeJ11m8SMhoGGPrS7LT6AoXW8FjHWnUsF6frBafCf.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-html-FvwTRcQpNQFdMLZHa8CioYKD4WXxzheJFJ1DGzcxoSBg.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-blitz-Fi8AzUT4ze6sjUYWPS2oJNzbqKYDfUGXTwbGjYGZWgni.tar.zst",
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
ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Handlers.ops
