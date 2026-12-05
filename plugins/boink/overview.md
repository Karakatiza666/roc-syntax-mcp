# boink

Boink is the Shpadoinkle UI model in Roc. The app has one `Model`, and every handler is a
`Model -> Model`. There is no `Msg` type and no `update` function. You write the UI as `.boink`
templates: HTML with `{expr}` holes and `<script lang="roc">` blocks. The `boink` compiler turns
each template into a Roc module, together with the read and write sets of each hole and handler.
The release has three layers: `core` (View, `Ctx`, `Io` tasks, TestHost), `html` (the vocabulary
and `Anim`) and a platform. This scope is the Blitz platform, for native desktop apps.

Each `boink_*` topic is a checked template app, and its traps are written at the line where
they occur. Start with `get_roc_syntax topic="boink_templates"`. `search_symbols Html.on_click`
finds one function. `list_roc_index kind="examples"` lists complete apps, TodoMVC among them.

## Platforms

| Platform | Header `pf` | Status |
|---|---|---|
| blitz (desktop: HTML and CSS drawn natively, x86_64 Linux) | `roc-boink-blitz-<hash>` | this scope, in development |
| web (wasm32 and `runtime.js`) | `roc-boink-web-<hash>` | scope `boink-web`, same templates and app contract |
| dvui (GPU desktop) | SDK only | frozen: bug fixes only, replaced by blitz |
| macos (AppKit) | checkout only | experimental, and it requires `ops` |
| spec (headless test runner) | checkout only | runs `.scm` specs |

A template is portable between platforms. Only the header and the `pf.*` modules differ. To
build a target of your own, see `topic="boink_frontend"` (a vocabulary and its template
schema). The host contract is the page `roc-syntax://platform/boink/doc/platforms`, read as an MCP resource. Deployment (an SPA, an SPA or SSR with hydration served by basic-webserver,
desktop) is `roc-syntax://platform/boink/doc/recipes`.

## The contract

A template app is a `.boink` file and an `app.roc` beside it. The `app.roc` is always this
shape:

```roc
app [Model, init!, view, ops] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-core-8V9AD6huMLa2dmfo67jbZ6KmGLWaTePt1Z9GbYpCvawJ.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-html-47YEuY4gpcbWJDLNdkLyYAcW6RWs9iURUxgZ9XEKNA5U.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-blitz-8uB63S61QrQkhMhPMBmsCuEBtQPjw4Lzcx7j5W7ett1n.tar.zst",
}

import core.View
import core.Ctx
import core.Template
import Counter

Model : Counter.Model

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Counter.init!(args, ctx)

view : View(Model)
view = Counter.view

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Counter.ops
```

`Counter.boink`:

```boink
<script lang="roc">
import core.Ctx

Model : { count : I64, draft : Str, todos : List(Str) }
</script>

<script module lang="roc">
init! : Str, Ctx(Model) => Model
init! = |_args, _ctx| { count: 0, draft: "", todos: [] }
</script>

<div class="p-4 flex flex-col gap-2">
	<button onclick={|_| count = count + 1}>Clicked {count} times</button>
	<input bind:value={draft} onkeydown={|e| if e == "Enter" { todos = todos.append(draft); draft = "" }} />
	{#each todos as t, i (t)}
		<p class:odd={i % 2 == 1}>{t}</p>
	{:else}
		<p>Nothing yet</p>
	{/each}
</div>
```

- **Model.** `Model` is a record alias in `<script lang="roc">`, and `init!` goes in
  `<script module>`. Every model field is a bare name in the markup: write `{draft}`, not
  `{m.draft}`.
- **Pins.** Pin all three URLs from one release. If `core` differs, `View` and `Ctx` are
  different types.
- **`ops`.** `ops` carries the read and write sets. The plain platform ignores `ops` and runs
  every hole after every handler. The output is the same, only slower.
- **Mistakes.** A handler is lowercase `on<event>={|e| ...}` with exactly one parameter, and
  its payload is a `Str`.
  - `onClick` is EVENT CASE.
  - `on:click` is UNKNOWN DIRECTIVE.
  - A handler with no parameter is HANDLER PARAMETER.
  - The names `model` and `ctx`, and every name that starts with `boink_`, belong to the
    generated code. A field or a component prop with such a name is NAME CLASH.
  - A name that nothing binds, as in `{xyz.draft}`, is NOT IN SCOPE.
  - The markup has one root element (ONE ROOT).
  - `class:x` and `style:x` need `{expr}`.
  - `bind:value` needs a `Str` field.
  - The modifiers are `|shape` and `|full`. `|stop` and `|prevent` parse, but the html
    target refuses them (MODIFIER).
  - `bind:group={field}` binds a group of radios or checkboxes.
  - A literal `href="javascript:..."` is SCRIPT URL. Use a handler.
  - A hole inside `<template>`, `<noscript>`, `<iframe>`, `<xmp>`, `<noembed>` or
    `<noframes>` is INERT HOLE.
  - A nesting that a browser's HTML parser changes gives a warning and does not stop the
    build, for example TABLE CONTENT for text directly in a `<table>`. On Blitz such text
    is not shown.

## Starting a project

- **Check, build, run.** `boink check|build|run app.roc` stages the generated modules and maps
  each roc error back to its template line. `boink explain X.boink` prints the read and write
  sets. The `boink` binary ships in the Blitz SDK, not in the URL bundle.
- **The built app.** `./app [args]` opens the window. The arguments reach `init!` as one
  string, which `pf.Args` reads.
- **Headless runs.**
  - `--boink-ui steps.txt` drives the view with no display, using bundled fonts and a virtual
    clock. It is the way to test, take screenshots and run CI.
  - `--boink-run` runs the tasks with no view.
- **Assets.** Nothing is read from disk at run time.
  - Put `import "tw.css" as tw : Str` in a plain `.roc` module, not in a template's
    `<script>`. There it passes `roc check`, but `boink build` cannot find the file.
  - Render the stylesheet as `{@render stylesheet}`, with
    `stylesheet = Html.el("style", [], [Html.text(Files.tw)])`. A `<style>{tw}</style>`
    renders the literal text `{tw}`.
  - Images and fonts go in through `Desktop.add_assets!`, and the markup uses them as
    `asset:NAME`. Remote `<img>` and `url()` are refused.
- **Tailwind.** Use the v4 standalone CLI, with an `@source "./App.boink"` line for each
  template, and copy `boink.css` from the Boink repo. Run the CLI again after you change
  classes.

## Reactivity

A handler's write set decides which holes run again (`topic="boink_reactivity"`).
- `{cards.count_if(|c| !c.done)}` reads only `cards.done`, but `{summary(model)}` reads
  everything.
- A helper called on a whole field reads the whole field.
- `model = f(model)` writes everything.
- A write to an `{#each}` item reruns only that item's holes.
- Measure it with `--boink-ui`, using `expect calls N` and `labels`. The counts are only
  meaningful on the `ops` flavor. On the plain bundle every hole runs.

## Handlers and tasks

See `topic="boink_handlers"`, `boink_tasks` and `boink_await`.

- **Handler bodies.** A body is statements separated by `;`: assignments to fields or to an
  item (`todo.done = !todo.done`), and calls to `<script>` functions. `drop(todo)` removes
  the item. Edit statements such as `xs = xs.append(...)` turn the handler into a `Ctx`
  handler.
- **Starting tasks.** `ctx.run!(t!)` starts a task. `ctx.latest!("key", t!)` cancels the
  earlier run under `key`. `ctx.at(field).latest!(...)` hands the task a writer for that
  field only, as `Io({})`.
  - `ctx.at` cannot be combined with `ctx.run!`, `ctx.after!` or `bind:` in the same handler
    or on the same element. Each combination is PLACE.
- **Task code.** Tasks are `Io` functions in `<script>`.
  - Write the model only through `io.write!` or the writer.
  - End the task with `Ok({})`.
- **Canceled.** Every wait (`get_text!`, `request!`, `sleep!`, `when!`) can return
  `Err(Canceled)`. Return it at once. A loop that swallows it with `Err(_) => {}` keeps
  running after the cancel, and the host's watchdog abandons it.
- **The error union is closed.** List every tag: `[Canceled, HttpErr(...), Status(U16),
  BadUtf8]`. A task that cannot fail still names `Canceled`.
- **Ownership.** The task is cancelled when its `{#if}` branch hides or its item is removed.
- **Effects.** `<boink:effect key={user} on={|_| ctx.run!(...)} />` restarts its task when
  `key` changes.
- **`{#await}`.** `{#await |io| t!(q, io)}…{:then v}…{:catch e}…{/await}` gets `Io({})`, so it
  cannot write the model. An explicit `key=` replaces the default key, which is the fields
  the task reads. Each part has one root. It works in a component and inside an `{#each}`
  item, and a task that reads `i` restarts when its row shifts.
- **Concurrency.** `pf.Task` has `spawn!` and then `fut.await!()`. There is no
  `Task.await!`.

## Desktop

See `topic="boink_desktop_app"`, `boink_styling` and `boink_desktop_effects`.

- **Windows.** `<boink-window title="Notes: {file}" size="480x320" onclose={...}>` creates a
  window in markup. Put a second window's content inside `{#if Bool.True}`, or it stays
  unpainted. A `Window.window` wrapped around `view` in app.roc is dropped under `ops`.
- **Shortcuts.** `<boink:window event="keydown">` gives only the key name, so `ctrl+s`
  arrives as `"s"`. A modifier shortcut needs `Html.keyboard` through `{@render}`.
- **Effects.** Handlers cannot call `pf.File` and the other effect modules directly
  (`Ctx(Model)` is not `Io`). Call them inside a `ctx.run!` task.
- **Focus.** `Ctx.focus!` moves the keyboard focus. `Window.focus!` only raises the window.
- **Processes.** `Process.run!` gives bytes. `Process.text(out)` gives a `Str`.
- **Stylesheets.** A stylesheet styles only its own window.
- **Style holes.** A `<style>` that mixes static text and a hole panics at mount. Make the
  hole its only child.
- **Animations.** `animate:flip` and `in:fade` animate items. Intros do not play on the first
  mount. Reduced motion makes the built-in animations instant. Rows that a windowed
  each mounts or unmounts by scrolling do not animate.

## Testing

See `topic="boink_testhost"`, `boink_specs` and `boink_playwright`.

- **TestHost.** `core.TestHost` drives the generated `view` inside `expect`. `fire_on`
  silently skips a `Ctx` handler, and that includes handlers with edit statements. A
  selector that matches nothing crashes. `evals()` ignores the read sets.
- **Desktop screenshots.** A `--boink-ui` script with `screenshot out.png` writes a PNG.
  `expect pixels FILE` compares against a golden, written with `BOINK_BLESS=1`.
- **Specs.** A `.scm` spec has steps and locators such as `(role button :name "+")`. Its
  `expect-calls` counts belong to one platform flavor.
- **Web e2e.** roc-playwright tests a web build. Web screenshots come from
  `npx playwright screenshot`.

## L3

The `Html` functions build the same `View` directly, with no template (`topic="boink_l3"`).
In L3 every hole reads everything and every handler writes its whole scope, unless you narrow
them with `Html.scope` and `.writes`.
