## Follow the system colour scheme and reduced motion: <boink:media> subscriptions
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-core-6K9CeJ11m8SMhoGGPrS7LT6AoXW8FjHWnUsF6frBafCf.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-html-FvwTRcQpNQFdMLZHa8CioYKD4WXxzheJFJ1DGzcxoSBg.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-blitz-Fi8AzUT4ze6sjUYWPS2oJNzbqKYDfUGXTwbGjYGZWgni.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Scheme

# The app lives in Scheme.boink; boink compiles it to Scheme.roc next to it.
Model : Scheme.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Scheme.init!(args, ctx)

view : View(Model)
view = Scheme.view

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Scheme.ops
