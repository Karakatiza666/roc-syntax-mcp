## `{#await}` in a desktop template: a pending part while a task runs, then the
## part for its result (`{:then v}`) or its error (`{:catch e}`), plus
## `<boink:effect>` and the writers of `ctx.at(...)`. Lookup.boink is the template; boink
## compiles it into the module Lookup (.boink/app/Lookup.roc).
##
## | Rule | Detail |
## |---|---|
## | The task | `\|io\| ...` of type `Io({}) => Try(v, [Canceled, ..e])`: it reads its inputs at the start and writes no model |
## | The key | By default the model fields the task reads; `key={e}` replaces them. A new key cancels the task, shows the pending part again and starts a new one |
## | Retry | Read a counter in the task (or in `key=`) and increment it in `{:catch}` |
## | Cancel | A new key, a hidden `{#if}` branch or a removed `{#each}` item. A canceled task settles nothing, so a stale answer never shows |
## | Short form | `{#await t then v}...{/await}`: no pending part |
## | No flash | `{#await t delay={150}}`: the pending part shows only when the task takes longer |
## | Keep the value | `{#await}` loads again at each mount: a cache by key is topic boink_query |
##
## Limits, each a boink error: `AWAIT EACH` (writes, `bind:`, `select=` or
## `ctx` in the item of an `{#each}` over a part value); `AWAIT TARGET` (a target
## whose schema has `.awaits = false`, such as your own frontend's; html, blitz,
## dvui and macos all take `{#await}`). What works: an `{#await}` in a component (its task may read the
## component's state and props, and each use starts its own task); a task that
## reads an `{#each}` item, also inside a `{:then}` or `{:catch}` part; a task
## that reads the index `i`, which restarts when its row shifts; and an
## `Html.await` in a plain Roc view mounted with `{@render}`, which settles.

app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Lookup

Model : Lookup.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Lookup.init!(args, ctx)

view : View(Model)
view = Lookup.view

# The op list with the template's read and write sets. `main` names it, so the platform
# runs it in place of lowering `view`.
ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Lookup.ops
