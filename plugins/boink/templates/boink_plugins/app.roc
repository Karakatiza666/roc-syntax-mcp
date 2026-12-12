app [Model, main] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-blitz-3hVnu5EaYi7m4sWQsS6r9PJXudZPhSVJkT4RJCyKEitd.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-core-DXNZoNqGkGS2gBwu7WDHnqHtTLdQsRQ4udRBSgFGeYAe.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-html-CGN9UvTpf88u9xZ4CcePzuspN4m7xbYxPWH28jphRc9q.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Site

Model : Site.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Site.init!(args, ctx)

view : View(Model)
view = Site.view

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Site.ops
