## A sign-up form: a Form whose draft binds to the inputs, a valid schema, an async name check, a 422 mapped onto its fields, keyed rows and a draft save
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

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Signup.ops
