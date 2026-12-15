## The app root of Pad.boink: the tasks and their writers are all in the template.
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-core-6K9CeJ11m8SMhoGGPrS7LT6AoXW8FjHWnUsF6frBafCf.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-html-FvwTRcQpNQFdMLZHa8CioYKD4WXxzheJFJ1DGzcxoSBg.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-blitz-Fi8AzUT4ze6sjUYWPS2oJNzbqKYDfUGXTwbGjYGZWgni.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Pad

Model : Pad.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Pad.init!(args, ctx)

view : View(Model)
view = Pad.view

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Pad.ops
