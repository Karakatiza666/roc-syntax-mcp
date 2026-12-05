## The app root of Notes.boink: plain Roc that forwards what the generated Notes.roc exports.
## The three URLs go together: the platform and the two packages it is built on. The app,
## the html package and the platform must see the same `core`, or `View` and `Ctx` are
## different types. Pin all three from the same release.
## `ops` is read only by the `ops` flavor; the plain platform of this bundle ignores it, and
## the ops flavor requires it. Windows belong in the template: a `Window.window` around `view`
## here is lost under the ops flavor, which mounts `ops`.
app [Model, init!, view, ops] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-core-8V9AD6huMLa2dmfo67jbZ6KmGLWaTePt1Z9GbYpCvawJ.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-html-47YEuY4gpcbWJDLNdkLyYAcW6RWs9iURUxgZ9XEKNA5U.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-blitz-8uB63S61QrQkhMhPMBmsCuEBtQPjw4Lzcx7j5W7ett1n.tar.zst",
}

import core.View
import core.Ctx
import core.Template
import Notes

Model : Notes.Model

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Notes.init!(args, ctx)

view : View(Model)
view = Notes.view

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Notes.ops
