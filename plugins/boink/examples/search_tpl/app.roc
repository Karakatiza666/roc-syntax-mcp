## A search box: an {#await} task per query, cancel on a new key, retry after an error
app [Model, main] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-blitz-3hVnu5EaYi7m4sWQsS6r9PJXudZPhSVJkT4RJCyKEitd.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-core-DXNZoNqGkGS2gBwu7WDHnqHtTLdQsRQ4udRBSgFGeYAe.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-html-CGN9UvTpf88u9xZ4CcePzuspN4m7xbYxPWH28jphRc9q.tar.zst",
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

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Search.ops
