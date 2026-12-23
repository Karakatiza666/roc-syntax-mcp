## The query cache in a .boink template: core `Query(a, e)` keeps loaded values by key in the
## model, and `<boink:query>` keeps the value of its key loaded.
##
## | Use | When |
## |---|---|
## | `<boink:query>` | A value shared by key and kept across navigation: a user, a page of results |
## | `{#await}` (topic boink_await) | A value that lives in its block and goes with it |
## | `<boink:effect key={...}>` that writes a `Remote` | The old load must be canceled when the key changes |
##
## In a page or a layout (topic boink_routes) the cache is a field of a layout, `bind:value={root.users}`,
## and `load` is `Str, Io({}) => Try(a, [Canceled, ..e])`: what it needs goes in the key. A load
## that runs when the page goes still lands in the layout's cache.
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Users

Model : Users.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Users.init!(args, ctx)

view : View(Model)
view = Users.view

ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Users.ops
