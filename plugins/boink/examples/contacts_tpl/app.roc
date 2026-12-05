## A contact list: 10,000 rows in a windowed list, a filter, a selection and a detail pane
app [Model, init!, view, ops] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-blitz-8uB63S61QrQkhMhPMBmsCuEBtQPjw4Lzcx7j5W7ett1n.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-core-8V9AD6huMLa2dmfo67jbZ6KmGLWaTePt1Z9GbYpCvawJ.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-html-47YEuY4gpcbWJDLNdkLyYAcW6RWs9iURUxgZ9XEKNA5U.tar.zst",
}

import core.View
import core.Ctx
import core.Template
import Contacts

# A contact list as a template (docs/TEMPLATES_DESIGN.md 5.13, step LW7): a windowed list
# of 10,000 contacts with a search filter, `{#each contacts.keep_if(|c| matches(query, c))
# as c (c.id) window={win}}`, a selection and a detail pane. Run with
# tests/e2e/contacts_tpl_test.roc (scripts/l3-sets.sh, and the e2e-web suite).
Model : Contacts.Model

init! : Str, Ctx(Model) => Model
init! = |flags, ctx| Contacts.init!(flags, ctx)

view : View(Model)
view = Contacts.view

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Contacts.ops
