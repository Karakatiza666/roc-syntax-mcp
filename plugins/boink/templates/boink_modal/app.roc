## Modal dialogs in a .boink template: a `<dialog>` opened with `ctx.show_modal!(selector)` and
## closed with `ctx.close_modal!(selector)`, Escape or a `<form method="dialog">`, on Blitz and
## the web alike. Modal.boink is the template; boink compiles it into the vendored Modal.roc.
##
## | While the dialog is open | Detail |
## |---|---|
## | Focus | On its first `autofocus` element that can take it, else its first focusable element |
## | The page | Inert: a click on it reaches the dialog, no page handler runs |
## | Escape | `cancel`, then `close`; a key subscription that prevents Escape keeps it open |
## | On close | `close` on the dialog; the focus goes back where it was before the dialog opened |
##
## The `ui` package has a dialog component with its own markup and animation: topic
## `boink_widgets`.
app [Model, main] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-blitz-6V8zuEYL7do1MYbW1rQ9VrpqYS3KQZGV5NSh9J8GMhRq.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-core-BXRowEXKLkwqWwqAQW3Cm6zWyb2FL9AptfvBG9v3YHSu.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-html-RHgdgDPMCEpqZahSZkYMz6koTdqrfYXko4VwJwW1Gnk.tar.zst",
}

# Seen on Blitz with `boink build` and `./app --boink-ui steps.txt --boink-check`:
#   click #delete            the focus is on #name (autofocus)
#   click #bump              "a pointer at the centre of #bump hits dialog#confirm": no Bump
#   click #yes               `close` follows `close_modal!`; the focus is back on #delete
#   key Escape               `cancel`, then `close`
#   click #no                `close` (a button of the `<form method="dialog">`)
# The handlers that call `ctx.show_modal!` or `ctx.close_modal!` take a `Ctx`, so
# TestHost.fire_on cannot run them (boink_testhost); test a dialog with the harness.
import core.App
import core.View
import core.Ctx
import core.Template
import Modal

Model : Modal.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Modal.init!(args, ctx)

view : View(Model)
view = Modal.view

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Modal.ops
