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
| blitz (desktop: HTML and CSS drawn natively; Linux x86_64 and arm64, Windows x86_64) | `roc-boink-blitz-<hash>` | this scope |
| web (wasm32 and `runtime.js`) | `roc-boink-web-<hash>` | scope `boink-web`, same templates and app contract |
| dvui (GPU desktop) | `roc-boink-dvui-platform-<hash>` | scope `boink-dvui`; frozen, replaced by blitz |
| macos (AppKit) | `roc-boink-macos-<hash>` | scope `boink-macos`; requires `ops` |
| spec (headless test runner) | checkout only | runs `.scm` specs |

Each platform is one URL for every build. `boink dev` hot-reloads on all of them.

A template is portable between platforms. Only the header and the `pf.*` modules differ. To
build a target of your own, see `topic="boink_frontend"` (a vocabulary and its template
schema). The host contract is the page `roc-syntax://platform/boink/doc/platforms`, read as an MCP resource. Deployment (an SPA, an SPA or SSR with hydration served by basic-webserver,
desktop) is `roc-syntax://platform/boink/doc/recipes`.

## The contract

A template app is a `.boink` file and an `app.roc` beside it. The `app.roc` is always this
shape:

```roc
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-core-DXNZoNqGkGS2gBwu7WDHnqHtTLdQsRQ4udRBSgFGeYAe.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-html-CGN9UvTpf88u9xZ4CcePzuspN4m7xbYxPWH28jphRc9q.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-blitz-3hVnu5EaYi7m4sWQsS6r9PJXudZPhSVJkT4RJCyKEitd.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Counter

Model : Counter.Model

main = App.{ init!, view, ops }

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
  <input bind:value={draft} onkeydown={|e| if e.key == "Enter" { todos = todos.append(draft); draft = "" }} />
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
- **`main`.** `main = App.{ init!, view, ops }` is the whole app; the header exposes only
  `Model` and `main`. `ops` (generated) carries the read and write sets. Leave it out and the
  platform lowers `view` and runs every hole after every handler: the same output, slower.
  An L3 app has no `ops`: `App.{ init!, view }`.
- **Mistakes.** A handler is lowercase `on<event>={|e| ...}` with exactly one parameter, and
  its payload is a `Str`, except in `onkeydown` and `onkeyup`.
  - A key handler gets `Html.KeyEvent` (`key`, `code`, `mods`, `repeat`). `e == "Enter"` is
    KEY EVENT. A misspelt `e.key` value (`"enter"`) is KEY VALUE, and an `e.code` one KEY CODE.
  - `onClick` is EVENT CASE.
  - `on:click` is UNKNOWN DIRECTIVE.
  - A handler with no parameter, or an unbound `ctx`, is HANDLER PARAMETER. The `Ctx` is
    the second parameter: `{|_, ctx| ctx.run!(t!)}`.
  - The name `model`, and every name that starts with `boink_`, belong to the
    generated code. A field or a component prop with such a name is NAME CLASH.
  - A name that nothing binds, as in `{xyz.draft}`, is NOT IN SCOPE. Names of `<script module>`
    are in scope.
  - A script function in a hole must be called: `{left}` is FUNCTION HOLE, write
    `{left(model)}`. Boink follows the function, so the hole reads only what `left` reads.
  - `{@const}` stands only inside a block (`{#if}`, `{#each}`, `{:case}`, a snippet). At the
    root it is CONST PLACE: a value of the whole template is a script function.
  - The markup has one root element (ONE ROOT).
  - `class:x` and `style:x` need `{expr}`.
  - `bind:value` needs a `Str` field.
  - The modifiers are `|shape`, `|full`, `|prevent` (`preventDefault`) and `|stop`
    (`stopPropagation`), and they chain: `onclick|prevent|stop={...}`.
  - `{#match x}{:case Circle(r)}...{:case _}...{/match}` branches on a tag. `{:else}` there is
    MATCH ELSE.
  - `bind:group={field}` binds a group of radios or checkboxes.
  - A literal `href="javascript:..."` is SCRIPT URL. Use a handler.
  - A hole inside `<template>`, `<noscript>`, `<iframe>`, `<xmp>`, `<noembed>` or
    `<noframes>` is INERT HOLE.
  - A nesting that a browser's HTML parser changes gives a warning and does not stop the
    build, for example TABLE CONTENT for text directly in a `<table>`.
  - `<a onclick={...}>` with no `href` warns CLICKABLE LINK: use `<button>`.
  - Blitz refuses `<boink:port>` and `<boink:url>` (SUBSCRIPTION), and `<select multiple>` or
    `size` over 1 (REFUSED ATTRIBUTE).

## Starting a project

- **New app.** `boink new my-app --platform=blitz` writes `app.roc` and `Counter.boink` with
  the release's URLs. Install `boink` with `tln tool install Karakatiza666/roc-boink/boink@<version>`,
  or unpack the release's `boink-VERSION-TARGET.tar.gz`.
- **Check, build, run.** On the pinned nightly, plain `roc check`, `roc test` and `roc run`
  can crash with SIGTRAP and no output: pass `--specialize=yes` to each, and to every
  `--opt=size` or `--opt=dev` build. `boink` passes it itself. `boink check|build|run app.roc`
  stages the generated modules and maps each roc error back to its template line.
  `boink explain X.boink` prints the read and write sets.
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
- `{cards.count_if(|c| !c.done)}` reads only `cards.done`. boink follows a script function:
  `{summary(model)}` reads what `summary` reads. `Str.inspect(model)`, or a function that uses
  its argument whole, reads everything.
- A helper called on a whole field reads the whole field.
- `model = f(model)` writes everything.
- A write to an `{#each}` item reruns only that item's holes.
- Measure it with `--boink-ui`, using `expect calls N` and `labels`. Without `ops` in
  `main`, every hole runs.

## Components

See `topic="boink_components"`, `boink_shared_state` and `boink_widgets` (the `ui` package). A component is a `.boink` file whose script is
`<script lang="roc" component>`, with `Binds : {...}` (fields of its parent that it reads and
writes) and `Props : {...}` (read-only values). It has no `Model`, and its handlers are pure:
an effect or `ctx` there is COMPONENT. A use passes each bind as
`bind:name={path}`: `<Stepper bind:value={budget.value} label={title} />`. The parent stores
those fields with the type `Stepper.Binds`. `state=` is COMPONENT PROP.

The content of a use fills the slot `children`, and `{#snippet title()}...{/snippet}` inside
the use fills `title`. `{@render children()}` is required (a use with no content is SLOT);
`{#render title()}{:else}fallback{/render}` is optional.

## Handlers and tasks

See `topic="boink_handlers"`, `boink_tasks`, `boink_await`, `boink_modal`, `boink_upload`, `boink_drag_drop` and `boink_plugins` (Build.roc).

- **Handler bodies.** A body is statements separated by `;`: assignments to fields or to an
  item (`todo.done = !todo.done`), and calls to `<script>` functions. `drop(todo)` removes
  the item. Edit statements such as `xs = xs.append(...)` turn the handler into a `Ctx`
  handler.
- **Starting tasks.** `ctx.run!(t!)` starts a task.
  `ctx.latest!("key", t!)` cancels the earlier run under `key`. `ctx.at(field).latest!(...)`
  hands the task a writer for that field only, as `Io({})`.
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
- **Effects.** `<boink:effect key={user} on={|_, ctx| ctx.run!(...)} />` restarts its task
  when `key` changes.
- **`{#await}`.** `{#await |io| t!(q, io)}…{:then v}…{:catch e}…{/await}` gets `Io({})`, so it
  cannot write the model. An explicit `key=` replaces the default key, which is the fields
  the task reads. Each part has one root. It works in a component and inside an `{#each}`
  item, and a task that reads `i` restarts when its row shifts.
- **Concurrency.** `pf.Task.spawn!`, then `fut.await!()`; no `Task.await!`.

## Desktop

See `topic="boink_desktop_app"` (also `boink dev`), `boink_styling` and `boink_desktop_effects`.

- **Windows.** `<boink-window title="Notes: {file}" size="480x320" onclose={...}>` creates a
  window in markup. Put a second window's content inside `{#if Bool.True}`, or it stays
  unpainted. A `Window.window` wrapped around `view` in app.roc is dropped under `ops`.
- **Shortcuts.** An element's `onkeydown` sees modifiers: `e.key == "s" and e.mods ==
  { ..Html.no_mods, primary: Bool.True }` (`primary` is Cmd on Apple, Ctrl elsewhere; there is
  no `ctrl`). `<boink:window event="keydown">` gives only the key name, so `ctrl+s` arrives as
  `"s"`. A window-wide modifier shortcut needs `Html.keyboard` through `{@render}`.
- **Effects.** Handlers cannot call `pf.File` and the other effect modules directly
  (`Ctx(Model)` is not `Io`). Call them inside a `ctx.run!` task.
- **Focus.** `Ctx.focus!` moves the keyboard focus. `Window.focus!` only raises the window.
- **Processes.** `Process.run!` gives bytes. `Process.text(out)` gives a `Str`.
- **Stylesheets.** A stylesheet styles only its own window.
- **Animations.** `animate:flip` and `in:fade` animate items. Intros do not play on the first
  mount. Reduced motion makes the built-in animations instant. In a windowed each, a row
  that a write inserts or removes plays its own intro and outro; one that scrolling or a
  write moves across the window edge does not animate.

## Testing

See `topic="boink_testhost"`, `boink_specs` and `boink_playwright`.

- **TestHost.** `core.TestHost` drives the generated `view` inside `expect`. `fire_on`
  crashes on a `Ctx` handler, and that includes handlers with edit statements. Its
  `fire_on_with!` is an effect, which an `expect` cannot call: run it in a program. A
  selector that matches nothing crashes. `evals()` ignores the read sets.
- **Desktop screenshots.** A `--boink-ui` script with `screenshot out.png` writes a PNG.
  `expect pixels FILE` compares against a golden, written with `BOINK_BLESS=1`.
- **Specs.** A `.scm` spec has steps and locators such as `(role button :name "+")`. Its
  runners need a Boink checkout; the release has no spec package. `expect-calls` counts
  differ with and without `ops`.
- **Web e2e.** roc-playwright tests a web build. Web screenshots come from
  `npx playwright screenshot`.

## L3

The `Html` functions build the same `View` directly, with no template (`topic="boink_l3"`).
In L3 every hole reads everything and every handler writes its whole scope, unless you narrow
them with `Html.scope` and `.writes`.
