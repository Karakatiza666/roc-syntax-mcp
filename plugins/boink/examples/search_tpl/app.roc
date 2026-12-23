## A search box: an {#await} task per query, cancel on a new key, retry after an error
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Search

# `{#await}` in a template (docs/BOINK_TASK_WRITES.md 4.1, step AW3): a search with a
# pending part, the part of its result and the part of its error, with a retry. Run with
# tests/e2e/search_tpl_test.roc.
Model : Search.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |flags, ctx| Search.init!(flags, ctx)

view : View(Model)
view = Search.view

ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Search.ops
