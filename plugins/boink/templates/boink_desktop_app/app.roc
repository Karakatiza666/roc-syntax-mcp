## The app root of Notes.boink: plain Roc that forwards what the generated Notes.roc exports.
## The three URLs go together: the platform and the two packages it is built on. The app,
## the html package and the platform must see the same `core`, or `View` and `Ctx` are
## different types. Pin all three from the same release.
## `main` is the whole app: `App.{ init!, view, ops }`. With `ops` the platform mounts the
## template's op list, with its read and write sets, and never lowers `view`. So windows
## belong in the template: a `Window.window` around `view` here is lost.
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Notes

Model : Notes.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Notes.init!(args, ctx)

view : View(Model)
view = Notes.view

ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Notes.ops
