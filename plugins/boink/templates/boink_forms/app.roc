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
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
	valid: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-valid-4QU2xCpCtJpRC5AvajmC8Gpj1586J6DArF15ek1tZJG9.tar.zst",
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
ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Booking.ops
