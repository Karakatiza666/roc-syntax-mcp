# boink

Boink is the Shpadoinkle UI model in Roc. The app has one `Model`, and every handler is a
`Model -> Model`. There is no `Msg` type and no `update` function. You write the UI as `.boink`
templates: HTML with `{expr}` holes and `<script lang="roc">` blocks. The `boink` compiler turns
each template into a Roc module, together with the read and write sets of each hole and handler.
The layers are `core` (View, `Ctx`, `Io`, `Http`, `Router`, `Stored`, `Form`, TestHost), `html` and a
platform. This scope is the Blitz platform, for native desktop apps.

Each `boink_*` topic is a checked template app, and its traps are written at the line where
they occur. Start with `get_roc_syntax topic="boink_templates"`. `list_roc_index
kind="examples"` lists complete apps.

## Platforms

| Platform | Header `pf` | Status |
|---|---|---|
| blitz (desktop: HTML and CSS drawn natively; Linux x86_64 and arm64, Windows x86_64) | `roc-boink-blitz-<hash>` | this scope |
| web (wasm32 and `runtime.js`) | `roc-boink-web-<hash>` | scope `boink-web`, same templates and app contract |
| dvui (GPU desktop) | `roc-boink-dvui-platform-<hash>` | scope `boink-dvui`; frozen, replaced by blitz |
| macos (AppKit) | `roc-boink-macos-<hash>` | scope `boink-macos`; requires `ops` |
| android (Jetpack Compose) | `roc-boink-android-<hash>` | scope `boink-android`, elements of package `mobile` |

Each platform is one URL for every build. `boink dev` hot-reloads on all but Android.

An HTML template runs on web and blitz: only the header and the `pf.*` modules differ. A target of your own:
`topic="boink_frontend"`. MCP resources: the host contract
`roc-syntax://platform/boink/doc/platforms`, and recipes `roc-syntax://platform/boink/doc/recipes`.

## The contract

A template app is a `.boink` file and an `app.roc` beside it. The `app.roc` is always this
shape:

```roc
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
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

ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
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
- **Pins.** Pin every URL from one release, or `View` and `Ctx` are different types.
- **`main`.** `main = App.{ init!, view, ops }` is the whole app; the header exposes only
  `Model` and `main`. `ops` (generated) carries the read and write sets; without it every hole
  runs after every handler. An L3 app has `App.{ init!, view }`.
- **Mistakes.** A handler is lowercase `on<event>={|e| ...}`, and its payload is typed: the
  text (`Str`) for `oninput` on a text field, a `Bool` for a checkbox's `onchange`,
  `Input.PointerEvent` (`x`, `y`, `local`, `button`, `mods`) for `onclick` and `onpointer*`.
  - A key handler gets `Html.KeyEvent` (`key`, `code`, `mods`, `repeat`). `e == "Enter"` is
    KEY EVENT. A misspelt `e.key` value (`"enter"`) is KEY VALUE, and an `e.code` one KEY CODE.
  - `onmousedown`, `onmouseenter` are UNKNOWN EVENT: use `onpointerdown`, `onhover`. `onclick` on a checkbox, radio or `<select>` is VALUE EVENT: use `onchange`.
  - A handler with no parameter, or an unbound `ctx`, is HANDLER PARAMETER. The `Ctx` is
    the second parameter: `{|_, ctx| ctx.run!(t!)}`.
  - The name `model`, and every name that starts with `boink_`, belong to the
    generated code (NAME CLASH).
  - A script function in a hole must be called: `{left}` is FUNCTION HOLE, write
    `{left(model)}`. Boink follows the function, so the hole reads only what `left` reads.
  - The markup has one root element (ONE ROOT).
  - `bind:value` binds the field's type: `Str` or `Bind.Entry(t)` on a text, number or date
    input, a number on a range, the options' `value={...}` type on a `<select>`. A pair that
    cannot hold what the input gives is BIND TYPE.
  - The modifiers are `|shape`, `|full`, `|prevent` (`preventDefault`) and `|stop`
    (`stopPropagation`), and they chain: `onclick|prevent|stop={...}`.
  - `{#match x}{:case Circle(r)}...{:case _}...{/match}` branches on a tag. `{:else}` there is
    MATCH ELSE.
  - Blitz refuses a `<boink:port>` other than `boink.nav` (SUBSCRIPTION), and `<select
    multiple>` or `size` over 1 (REFUSED ATTRIBUTE).

## Starting a project

- **New app.** `boink new my-app --platform=blitz` (`--routes` for a routed one) writes `app.roc` and `Counter.boink` with
  the release's URLs. Install `boink` with `tln tool install Karakatiza666/roc-boink/boink@<version>`,
  or unpack the release's `boink-VERSION-TARGET.tar.gz`.
- **Check, build, run.** On the pinned nightly, plain `roc check`, `roc test` and `roc run`
  can crash with SIGTRAP and no output: pass `--specialize=yes` to each, and to every
  `--opt=size` or `--opt=dev` build. `boink` passes it itself. `boink check|build|run app.roc`
  stages the generated modules and maps each roc error back to its template line.
  `boink explain X.boink` prints the read and write sets.
- **The built app.** `./app [args]` opens the window. The arguments reach `init!` as one
  string, which `pf.Args` reads.
- **Headless runs.** `--boink-ui steps.txt` drives the view with no display (bundled fonts, a
  virtual clock): tests, screenshots, CI.
- **Assets.** Nothing is read from disk at run time.
  - Put `import "tw.css" as tw : Str` in a plain `.roc` module, not in a template's
    `<script>`  (`boink build` cannot find the file).
  - Render the stylesheet as `{@render stylesheet}`, with
    `stylesheet = Html.el("style", [], [Html.text(Files.tw)])`.
  - Images and fonts go in through `Desktop.add_assets!`, and the markup uses them as
    `asset:NAME`. Remote `<img>` and `url()` are refused.
- **Tailwind.** The v4 standalone CLI, with `@source "./App.boink"` for each template.

## Reactivity

A handler's write set decides which holes run again (`topic="boink_reactivity"`).
- `{cards.count_if(|c| !c.done)}` reads only `cards.done`. boink follows a script function:
  `{summary(model)}` reads what `summary` reads. `Str.inspect(model)`, or a function that uses
  its argument whole, reads everything.
- `model = f(model)` writes everything.
- A write to an `{#each}` item reruns only that item's holes. `xs = xs.map(f)`, `keep_if` and
  `drop_if` refresh only the changed rows of an `{#each}` over `xs` itself.

## Components

See `topic="boink_components"`, `boink_shared_state`, `boink_widgets` (package `ui`). A component is a `.boink` file whose script is
`<script lang="roc" component>`, with `Binds : {...}` (fields of its parent that it reads and
writes) and `Props : {...}` (read-only values). It has no `Model`, and its handlers are pure:
an effect or `ctx` there is COMPONENT. A use passes each bind as
`bind:name={path}`: `<Stepper bind:value={budget.value} label={title} />`. The parent stores
those fields with the type `Stepper.Binds`. `state=` is COMPONENT PROP.

The content of a use fills the slot `children`, and `{#snippet title()}...{/snippet}` inside
the use fills `title`. `{@render children()}` is required (a use with no content is SLOT);
`{#render title()}{:else}fallback{/render}` is optional.

`{@render e}` mounts a `View({})` that a Roc function builds from template values, and a snippet
with typed parameters can render itself: trees, Markdown (`topic="boink_tree"`).

## Lists and loaded data

- **Long lists.** `{#each xs as x (x.id) lazy}` in a box with a height and `overflow-y: auto`
  mounts only the rows in view (`topic="boink_lists"`).
- **Any iterable.** `{#each dict as (k, v) (k)}`, a `Set`, a range: read-only items (EACH WRITE).
- **Cache.** `<boink:query key={k} bind:value={users} max_age={60_000} load={load!} />` keeps a
  `Query(a, e)` field loaded by key (`topic="boink_query"`).

## Handlers and tasks

See `topic="boink_handlers"`, `boink_tasks`, `boink_await`, `boink_modal`, `boink_upload` and `boink_plugins`.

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
- **Canceled.** Every wait (`send!`, `sleep!`, `when!`) can return
  `Err(Canceled)`. Return it at once: a loop
  that swallows it with `Err(_) => {}` keeps running.
- **The error union is closed.** List every tag, or use `Http.Error` (`[Canceled,
  HttpErr(Http.Problem)]`). A task that cannot fail still names `Canceled`.
- **Ownership.** A task ends when its `{#if}` branch hides or its item is removed.
- **Effects.** `<boink:effect key={user} on={|_, ctx| ctx.run!(...)} />` restarts its task
  when `key` changes.
- **`{#await}`.** `{#await |io| t!(q, io)}…{:then v}…{:catch e}…{/await}` gets `Io({})`, so it
  cannot write the model. An explicit `key=` replaces the default key, which is the fields
  the task reads. `delay={150}` avoids a flash of the pending part. Each part has one root.
- **HTTP.** `core.Http` builds a request as a value. A task sends it with
  `Http.get(url).send!(io, Http.as_text)`. A handler starts it with
  `ctx.run!(Http.get(url).task(Http.as_text, reply))`, where `reply` maps the result to a model
  change. `ctx.first!(key, t)` keeps the
  running task.

## Routes, builds, storage, forms, pointer

- **Routes.** A `routes/` tree beside app.roc is the router: `about/Page.boink` is `/about`,
  `Layout.boink` wraps the pages below it, `[id=U64]`, `[[lang]]`, `[...rest]` and `(group)`
  are segments. boink writes `Route` (`Route.href(PostsId({ id: 3 }))`) and `Routes`; app.roc
  hands `Routes` to `main`. Guards, `<boink:leave>`, `<boink:title>`: `topic="boink_routes"`.
  By hand: `Router` on the port `boink.nav` (`boink_web_other`).
- **Web build.** `Build.roc` gives `build = Build.{ web: Web.site("dist") }` (or
  `Web.single("app.html")`, `.base("/docs")`, `.urls(Hash)`). `boink build` writes the site
  with the rewrite rules for each static host (`topic="boink_web_build"`).
- **Storage.** `Stored.local("theme", Codec.text)`, then `ctx.load!`/`store!` (each takes a
  reply), `io.load!`, or `<boink:persist stored={key} bind:value={theme} onproblem={...} />`.
  A record with an absent `Try(_, [Missing])` field does not read back from `Codec.msgpack`. Codecs and MsgPack: `topic="boink_storage"`.
- **Forms.** `Form(Draft, Checked.Code(e))`, with a nominal `Draft := {...}.{ check, is_eq }`
  and a `valid` schema (corpus `boink-valid`). `Form.submit!` runs under `ctx.at(form)`; every
  form `<button>` needs `type` (`topic="boink_forms"`).
- **Pointer.** `|capture` and `|lock` go only on `onpointerdown`; `e.samples` is filled only in
  an `onpointermove` that reads it. Also drag and drop: `topic="boink_pointer"`.

## Desktop

See `topic="boink_desktop_app"` (also `boink dev`), `boink_styling` and `boink_desktop_effects`.

- **Windows.** `<boink-window title="Notes: {file}" size="480x320" onclose={...}>` creates a
  window in markup. Put a second window's content inside `{#if Bool.True}`, or it stays
  unpainted. A `Window.window` wrapped around `view` in app.roc is dropped under `ops`.
- **Shortcuts.** An element's `onkeydown` sees modifiers: `e.key == "s" and e.mods ==
  { ..Html.no_mods, primary: Bool.True }` (`primary` is Cmd on Apple, Ctrl elsewhere; there is
  no `ctrl`). `<boink:window event="keydown">` gives only the key name, so `ctrl+s` arrives as
  `"s"`. A window-wide modifier shortcut needs `Html.keyboard` through `{@render}`.
- **Effects.** Call `pf.File` and the other effect modules inside a `ctx.run!` task.
- **Animations.** `animate:flip` and `in:fade` animate items; intros do not play on the first
  mount.

## Testing

See `topic="boink_testhost"` and `boink_playwright`.

- **TestHost.** `core.TestHost` drives the generated `view` inside `expect`. `fire_on`
  crashes on a `Ctx` handler (edit statements too) and on a selector that matches nothing.
- **Screenshots, hole counts.** `--boink-ui` steps `screenshot out.png`, `expect calls N`.

## L3

The `Html` functions build the same `View` with no template (`topic="boink_l3"`). There every hole
reads everything, unless you narrow it with `Html.scope` and `.writes`.
