## A view whose shape comes from data, such as a tree of any depth or a Markdown text.
##
## | Way | Handlers | Write |
## |---|---|---|
## | A recursive snippet | none | `{#snippet node(n : Tree)}...{@render node(k)}...{/snippet}` |
## | A Roc function | none | `{@render Tree.view(tree)}`: a `View({})` built from template values |
## | Markdown | none | `{@render Doc.view(text)}`, a recursive view over `Md.parse` (package `md`) |
##
## All three have no state: a handler, a `bind:` or a component in them does not work in 0.0.7. For
## rows that write, flatten the tree to a list with a depth and use an `{#each}`.
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	md: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-markdown-791iNqybrSg7j7CS2HrzKN1b6QMTAx8p6VgAvcNiqFpZ.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Files

Model : Files.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Files.init!(args, ctx)

view : View(Model)
view = Files.view

ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Files.ops
