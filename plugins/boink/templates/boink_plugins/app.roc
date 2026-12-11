app [Model, main] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-blitz-6V8zuEYL7do1MYbW1rQ9VrpqYS3KQZGV5NSh9J8GMhRq.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-core-BXRowEXKLkwqWwqAQW3Cm6zWyb2FL9AptfvBG9v3YHSu.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-html-RHgdgDPMCEpqZahSZkYMz6koTdqrfYXko4VwJwW1Gnk.tar.zst",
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
