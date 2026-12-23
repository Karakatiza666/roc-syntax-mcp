## Lists in a .boink template: a `lazy` each that mounts only the rows in view, an each over any
## value with `iter`, and the edit statements that refresh only what they change.
##
## | Need | Write |
## |---|---|
## | A long list (1,000 rows or more) | `{#each xs as x (x.id) lazy}` in a box with a height and `overflow-y: auto` |
## | The rows in view | `onrange={\|r\| shown = r}`, `r : Lazy.Shown` |
## | Scroll from code | `ctx.scroll_to!("#box", Key(k), Center)` or `Index(i)`; `Start`, `Center`, `End`, `Nearest` |
## | A `Dict`, `Set`, range or iterator | `{#each users as (id, u) (id)}`: the items are read-only |
## | Change some rows | `xs = xs.map(f)`, `xs = xs.keep_if(p)`, `xs = xs.drop_if(p)` |
##
## The host owns the window of a lazy list: it measures the rows (any height), keeps the focused
## row mounted and holds the first row in view when rows come in above. The model has no field
## for it. `window={win}` and `Html.list_window` of 0.0.4 are gone (WINDOW GONE).
## The same template runs on the web. DVUI: the each goes in a `<scroll>`; macOS and Android: it
## is the only child of a `<list>` (LAZY PLACE elsewhere).
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Contacts

Model : Contacts.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Contacts.init!(args, ctx)

view : View(Model)
view = Contacts.view

ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Contacts.ops
