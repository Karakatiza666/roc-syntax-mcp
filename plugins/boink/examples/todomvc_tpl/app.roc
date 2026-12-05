## TodoMVC as a template: each, bind, edits, filters and a footer
app [Model, init!, ops, view] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-core-8V9AD6huMLa2dmfo67jbZ6KmGLWaTePt1Z9GbYpCvawJ.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-html-47YEuY4gpcbWJDLNdkLyYAcW6RWs9iURUxgZ9XEKNA5U.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-blitz-8uB63S61QrQkhMhPMBmsCuEBtQPjw4Lzcx7j5W7ett1n.tar.zst",
}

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
# and the `ops` flavor of the platform, which takes `ops` (the op list with the read
# and write sets of the template) in place of `Template.lower(view)`; the plain
# platform takes `view` and ignores `ops` (docs/gpu/blitz-design.md 12, "Sets and
# dev mode").
Model : TodoMvc.Model

init! : Str, Ctx(Model) => Model
init! = |flags, ctx| TodoMvc.init!(flags, ctx)

view : View(Model)
view = TodoMvc.view

# The op list for the `ops` flavor (scripts/blitz.sh).
ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = TodoMvc.ops

# Parts adapted from Joy (niclas-ahden/joy, Apache-2.0; licenses/joy/), changed.
