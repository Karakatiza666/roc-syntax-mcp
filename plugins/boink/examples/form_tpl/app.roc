## A sign-up form: a Form whose draft binds to the inputs, a valid schema, an async name check, a 422 mapped onto its fields, keyed rows and a draft save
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
import Signup

# A sign-up form (FM4): a `Form` whose draft binds to the inputs, checked by a `valid` schema,
# with an async name check, a submit that maps a 422 onto its fields, rows with keys, and a
# draft save. Run with tests/e2e/form_tpl_test.roc against the dev server's /api/names/<name>
# and /api/signup (platforms/web/www/serve.mjs), and by examples/form_tpl/specs/form.scm and
# form-blitz.scm against staged answers.
Model : Signup.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |flags, ctx| Signup.init!(flags, ctx)

view : View(Model)
view = Signup.view

ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Signup.ops
