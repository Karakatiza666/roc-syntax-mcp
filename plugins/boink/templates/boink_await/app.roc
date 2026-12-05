## `{#await}` in a desktop template: a pending part while a task runs, then the
## part for its result (`{:then v}`) or its error (`{:catch e}`), plus
## `<boink:effect>` and the writers of `ctx.at(...)`. Lookup.boink is the template; boink
## compiles it into the vendored Lookup.roc.
##
## | Rule | Detail |
## |---|---|
## | The task | `\|io\| ...` of type `Io({}) => Try(v, [Canceled, ..e])`: it reads its inputs at the start and writes no model |
## | The key | By default the model fields the task reads; `key={e}` replaces them. A new key cancels the task, shows the pending part again and starts a new one |
## | Retry | Read a counter in the task (or in `key=`) and increment it in `{:catch}` |
## | Cancel | A new key, a hidden `{#if}` branch or a removed `{#each}` item. A canceled task settles nothing, so a stale answer never shows |
## | Short form | `{#await t then v}...{/await}`: no pending part |
##
## Limits, each a boink error: `AWAIT EACH` (writes, `bind:`, `select=` or
## `ctx` in the item of an `{#each}` over a part value); `AWAIT TARGET` (macOS
## templates). What works: an `{#await}` in a component (its task may read the
## component's state and props, and each use starts its own task); a task that
## reads an `{#each}` item, also inside a `{:then}` or `{:catch}` part; a task
## that reads the index `i`, which restarts when its row shifts; and an
## `Html.await` in a plain Roc view mounted with `{@render}`, which settles.

app [Model, init!, ops, view] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-core-8V9AD6huMLa2dmfo67jbZ6KmGLWaTePt1Z9GbYpCvawJ.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-html-47YEuY4gpcbWJDLNdkLyYAcW6RWs9iURUxgZ9XEKNA5U.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-blitz-8uB63S61QrQkhMhPMBmsCuEBtQPjw4Lzcx7j5W7ett1n.tar.zst",
}

import core.View
import core.Ctx
import core.Template
import Lookup

Model : Lookup.Model

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Lookup.init!(args, ctx)

view : View(Model)
view = Lookup.view

# The op list with the template's read and write sets, for the `ops` flavor of
# the platform. The plain platform takes `view` and ignores `ops`.
ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Lookup.ops
