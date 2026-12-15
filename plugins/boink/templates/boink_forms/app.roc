## Forms: a `core.Form` in the model, a `valid` schema as its draft's `check`, and inputs
## that `bind:` into the draft. Booking.boink is the template.
##
## | Need | Write |
## |---|---|
## | The form | `Model : { booking : Form(Draft, Code) }`, `Form.new(blank)`; `Draft := {...}.{ check, is_eq }` |
## | Rules of a field | `Text` (Str), `Num` (`Bind.Entry(n)`, also `Date`), `Value` (Bool, a select), then `.at("path", v)` |
## | Rows | `row.list(\|r, _\| r.id)`, `min_items`, `max_items`; path `rows.<key>.field`; `{#each ... (r.id)}` |
## | Several fields | `Schema.object(...).refine(\|o\| [{ path, code }])` |
## | A message | `f.issues("path")`, text by `Checked.en(code, custom)` |
## | Submit | `ctx.at(f).run!(\|io, w\| Form.submit!(w, io, spec))`; `spec : Form.Spec(Draft, Out, Code)` |
## | Async check | `spec.later` and `ctx.at(f).latest!(path, \|io, w\| Form.check_later!(w, io, spec, path))` |
## | Save without a check | `ctx.at(f).run!(\|io, w\| Form.save!(w, io, put!))` |
## | Server 422 body | `Checked.problem(issues, en)` (a Roc server with the same schema) |
## | Reset | `f = Form.new(f.initial)` in a `type="button"` |
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-core-6K9CeJ11m8SMhoGGPrS7LT6AoXW8FjHWnUsF6frBafCf.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-html-FvwTRcQpNQFdMLZHa8CioYKD4WXxzheJFJ1DGzcxoSBg.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-blitz-Fi8AzUT4ze6sjUYWPS2oJNzbqKYDfUGXTwbGjYGZWgni.tar.zst",
	valid: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-valid-78qqMXj4fs31wTMzdGBdK3VZXC7w5ugxJMFYhjMFspaZ.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Booking

Model : Booking.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Booking.init!(args, ctx)

view : View(Model)
view = Booking.view

# The op list that boink generates; `main` names it, so the platform runs it.
ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Booking.ops
