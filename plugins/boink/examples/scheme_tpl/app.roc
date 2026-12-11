## Follow the system colour scheme and reduced motion: <boink:media> subscriptions
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-core-BXRowEXKLkwqWwqAQW3Cm6zWyb2FL9AptfvBG9v3YHSu.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-html-RHgdgDPMCEpqZahSZkYMz6koTdqrfYXko4VwJwW1Gnk.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-blitz-6V8zuEYL7do1MYbW1rQ9VrpqYS3KQZGV5NSh9J8GMhRq.tar.zst",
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
