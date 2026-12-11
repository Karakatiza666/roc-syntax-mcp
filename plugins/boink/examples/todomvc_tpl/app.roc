## TodoMVC as a template: each, bind, edits, filters and a footer
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-core-BXRowEXKLkwqWwqAQW3Cm6zWyb2FL9AptfvBG9v3YHSu.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-html-RHgdgDPMCEpqZahSZkYMz6koTdqrfYXko4VwJwW1Gnk.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-blitz-6V8zuEYL7do1MYbW1rQ9VrpqYS3KQZGV5NSh9J8GMhRq.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import TodoMvc

# TodoMVC from a template on the Blitz host: TodoMvc.boink (byte for byte the same as
# examples/todomvc_tpl/TodoMvc.boink; the web and desktop apps differ only in their
# app.roc, which names the platform), compiled by boink (zig/boink/) next to it. A
# change to either template goes to both; the Blitz tests (tests/blitz/sets/
# todomvc.txt, its hole call sums and tests/blitz/alloc_limits.txt) run this copy.
# `scripts/blitz.sh run examples/blitz/todomvc_tpl/app.roc` builds it with boink
# and names `ops` (the op list with the read and write sets of the template) in the
# `App.{ ... }` literal; the platform then uses it in place of `Template.lower(view)`
# (docs/gpu/blitz-design.md 12, "Sets and dev mode").
Model : TodoMvc.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |flags, ctx| TodoMvc.init!(flags, ctx)

view : View(Model)
view = TodoMvc.view

# The op list that boink generates; `main` names it.
ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = TodoMvc.ops

# Parts adapted from Joy (niclas-ahden/joy, Apache-2.0; licenses/joy/), changed.
