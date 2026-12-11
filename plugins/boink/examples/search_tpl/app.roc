## A search box: an {#await} task per query, cancel on a new key, retry after an error
app [Model, main] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-blitz-6V8zuEYL7do1MYbW1rQ9VrpqYS3KQZGV5NSh9J8GMhRq.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-core-BXRowEXKLkwqWwqAQW3Cm6zWyb2FL9AptfvBG9v3YHSu.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-html-RHgdgDPMCEpqZahSZkYMz6koTdqrfYXko4VwJwW1Gnk.tar.zst",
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
