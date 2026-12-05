## The app root of Theme.boink. Files.roc, next to it, embeds tw.css and logo.svg.
app [Model, init!, view, ops] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-core-8V9AD6huMLa2dmfo67jbZ6KmGLWaTePt1Z9GbYpCvawJ.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-html-47YEuY4gpcbWJDLNdkLyYAcW6RWs9iURUxgZ9XEKNA5U.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-blitz-8uB63S61QrQkhMhPMBmsCuEBtQPjw4Lzcx7j5W7ett1n.tar.zst",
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
