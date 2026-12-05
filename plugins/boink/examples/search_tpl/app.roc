## A search box: an {#await} task per query, cancel on a new key, retry after an error
app [Model, init!, view, ops] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-blitz-8uB63S61QrQkhMhPMBmsCuEBtQPjw4Lzcx7j5W7ett1n.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-core-8V9AD6huMLa2dmfo67jbZ6KmGLWaTePt1Z9GbYpCvawJ.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-html-47YEuY4gpcbWJDLNdkLyYAcW6RWs9iURUxgZ9XEKNA5U.tar.zst",
}

import core.View
import core.Ctx
import core.Template
import Search

# `{#await}` in a template (docs/BOINK_TASK_WRITES.md 4.1, step AW3): a search with a
# pending part, the part of its result and the part of its error, with a retry. Run with
# tests/e2e/search_tpl_test.roc.
Model : Search.Model

init! : Str, Ctx(Model) => Model
init! = |flags, ctx| Search.init!(flags, ctx)

view : View(Model)
view = Search.view

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Search.ops
