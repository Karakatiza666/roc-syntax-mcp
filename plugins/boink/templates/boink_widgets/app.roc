## The html-widgets package `ui` (roc-boink-html-widgets) from a .boink template on Blitz:
## select, menu, slider, tree, table, dialog and toasts. Widgets.boink is the template; boink
## compiles it into the vendored Widgets.roc.
##
## | Widget | State in the model (`init!`) | View (in the script) |
## |---|---|---|
## | select | `Ui.select_state("pear")` | `Ui.select(labels, id, lens, |m| options)` |
## | menu button | `Ui.menu_state` | `Ui.menu(id, title, lens, items)`; each item `{ label, act : Model -> Model }` |
## | slider | `Ui.slider_state(40)` | `Ui.slider(id, label, lens, { min, max, step })` |
## | colour picker | `Ui.color_state("#3366cc")` | `Ui.color_picker(id, lens)`; `Ui.color_hex(state)` |
## | tree | `Ui.tree_state` | `Ui.tree(labels, id, label, lens, |m| items)`; items in pre-order with `depth` |
## | table | `Ui.table_state(row_px, body_px)` | `Ui.table(labels, id, lens, rows_lens, row_key, columns)` |
## | dialog | `Ui.dialog_state` | `Ui.dialog(id, lens, title, children)`; `Ui.open_dialog`, `Ui.close_dialog` |
## | toasts | `Ui.toasts_state` | `Ui.toasts(id, lens)`; `Ui.toast(state, text)`, `Ui.toast_drop(state)` |
##
## Every widget is a plain Roc `View(Model)`: keyboard access, ARIA roles and the state behind
## a `Lens`. The same views work on the web platform. Each names its parts `ID-...`, so the
## select's options are `#fruit-opt-<value>` and a toast is `#toasts-<n>`.
app [Model, main] {
  pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-blitz-3hVnu5EaYi7m4sWQsS6r9PJXudZPhSVJkT4RJCyKEitd.tar.zst",
  core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-core-DXNZoNqGkGS2gBwu7WDHnqHtTLdQsRQ4udRBSgFGeYAe.tar.zst",
  html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-html-CGN9UvTpf88u9xZ4CcePzuspN4m7xbYxPWH28jphRc9q.tar.zst",
  # ui names the same core and html by their release URLs: pin all four from one release.
  ui: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-html-widgets-2qvu5dpC7wohZTxzQQaBih87KcSuP5YBGopTpo1jpxTc.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Widgets

Model : Widgets.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Widgets.init!(args, ctx)

view : View(Model)
view = Widgets.view

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Widgets.ops
