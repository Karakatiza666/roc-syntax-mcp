## TodoMVC as a template: each, bind, edits, filters and a footer
app [Model, init!, ops, view] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/core-EdJmV8RtBJ6Rf7c29mESDitDXYiPWiX916wDTWEhUTM5.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/html-Cu236p2Trd3wDg6uabutK4eoWaWsbsmNhWCtczALzoNw.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/desktop-W2HZUgfuSAzzCheaR7EePWi71n5VeLtNbkbU631Chbu.tar.zst",
}

import core.View
import core.Ctx
import core.Template
import TodoMvc

# TodoMVC from a template on the desktop: TodoMvc.boink (byte for byte the same as
# examples/todomvc_tpl/TodoMvc.boink; the web and desktop apps differ only in their
# app.roc, which names the platform), compiled by boink (zig/boink/) next to it. A
# change to either template goes to both; the desktop tests (tests/desktop/sets/
# todomvc.txt, its hole call sums and tests/desktop/alloc_limits.txt) run this copy.
# `scripts/desktop.sh run examples/desktop/todomvc_tpl/app.roc` builds it with boink
# and the `ops` flavor of the platform, which takes `ops` (the op list with the read
# and write sets of the template) in place of `Template.lower(view)`; the plain
# platform takes `view` and ignores `ops` (docs/gpu/blitz-design.md 12, "Sets and
# dev mode").
Model : TodoMvc.Model

init! : Str, Ctx(Model) => Model
init! = |flags, ctx| TodoMvc.init!(flags, ctx)

view : View(Model)
view = TodoMvc.view

# The op list for the `ops` flavor (scripts/desktop.sh).
ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = TodoMvc.ops
