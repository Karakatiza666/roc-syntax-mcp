## Several windows: a live title, a preferences window with its own Ctrl+S, focus and raise
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-core-BXRowEXKLkwqWwqAQW3Cm6zWyb2FL9AptfvBG9v3YHSu.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-html-RHgdgDPMCEpqZahSZkYMz6koTdqrfYXko4VwJwW1Gnk.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-blitz-6V8zuEYL7do1MYbW1rQ9VrpqYS3KQZGV5NSh9J8GMhRq.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Windows

Model : Windows.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Windows.init!(args, ctx)

view : View(Model)
view = Windows.view

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Windows.ops
