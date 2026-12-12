# Recipes: ways to deploy a Boink app

A Boink app is three layers plus the app's own code. The app code (its `Model`, `init`, `view`, handlers and `.boink` templates) imports only the core and a vocabulary package, never a platform, so the same code can run under several platforms. The platform is the one line of the app header that decides where it runs.

| Layer | Package | Role |
|---|---|---|
| 1, platform | `platforms/web` (browser, wasm), `platforms/blitz` (Blitz), `platforms/dvui`, `platforms/macos`, `platforms/spec` (tests) | Runs the app: the host, effects, events |
| 2, core | `packages/core` (`core`) | `View` and its static render, `Lift`, `Lens`, `Ctx`, `Await`, `TestHost`. Imports no platform |
| 3, vocabulary | `packages/html` (`html`), `packages/dvui`, `packages/macos` | The elements. `Html.render(view, model)` is pure Roc |
| templates | `.boink` files, compiled by `boink` into Roc modules that import `core` only | The same as a module written by hand in Roc |

Because `core` and `html` need no platform, one app module can be built into a browser client and imported by a server at the same time. Recipes 2 and 3 use that.

All commands run from the repo root after `scripts/fetch-tools.sh` ([Setup](DEVELOPING.md#setup)).

## Choose

| Recipe | Who renders the first page | Server | Layers |
|---|---|---|---|
| [1. SPA on the web platform](#1-spa-on-the-web-platform) | the browser (wasm) | `serve.mjs` or `boink dev` while you develop; any static file server in production | web, core, html |
| [2. SPA served by basic-webserver](#2-spa-served-by-basic-webserver) | the browser (wasm) | a basic-webserver app: the files, deep links, 404s, a CSP | web, core, html; basic-webserver |
| [3. SSR with hydration](#3-ssr-with-hydration) | the server (native Roc), per request; the browser adopts the nodes | a basic-webserver app that imports the app's library | a library on core and html; a web client; a basic-webserver server |
| [4. Build-time prerender](#4-build-time-prerender-the-hydration-test) | the build (Node and the app's wasm) | `serve.mjs` | the test of hydration, not a deployment |
| [5. Desktop on Blitz](#5-desktop-on-blitz) | a native window | none | blitz, core, html |
| [6. Desktop on DVUI](#6-desktop-on-dvui) | a native window (GPU) | none | dvui, core, dvui vocabulary |
| [7. macOS](#7-macos) | a native window (AppKit) | none | macos, core, macos vocabulary |
| [8. Tests: TestHost and specs](#8-tests-testhost-and-specs) | none (a model) | none, or a test server | core; the spec runners |

Hosting a server of recipe 2 or 3: [Hosting](#hosting). Using the release bundles instead of this checkout: [Outside this repo](#outside-this-repo).

## 1. SPA on the web platform

The page mounts the app from its templates in the browser. Nothing is rendered before the wasm runs.

### While you develop

```sh
tools/zig/zig build host boink                     # the web hosts and the boink tool
tools/zig/zig build web-apps                       # every app in examples/ into build/speed/
node platforms/web/www/serve.mjs 8788 speed        # http://localhost:8788/counter/, /todomvc_tpl/, ...
zig-out/bin/boink dev examples/todomvc_tpl/app.roc # build, serve on :8788, rebuild and reload on each save
```

`serve.mjs` serves each example under its own prefix: `examples/<app>/www/index.html` (or `platforms/web/www/index.html`), `runtime.js` and `build/<opt>/<app>.wasm`. The default page mounts with `check: true` (the render law after each update; add `?nocheck` to the URL to turn it off). It is a development server: `cache-control: no-store`, no compression, and test routes for the examples (`/quote`, `/slow`, `/search`, `/signup`).

A template item that reads its own list (`{todos.keep_if(|t| !t.done).len()}` in `{#each todos as todo}`) runs in every item when that list's read path changes: a `done` write in a list of 100 items calls 200 holes (each item's `done` hole and its count hole), not 1. A write of another path (a title) still calls 1. To pay once, show the count outside the `{#each}` (docs/TEMPLATES_DESIGN.md 5.5, EL1).

A list inside an item is written in place by a template `{#each}` item handler, also one with a `Ctx` parameter (`{|_, ctx| ...}`). In L3, a write to it from an item handler with a `Ctx` (`Html.on_click_with` in an `Html.each`) copies that list once per write: do the effects in the `Ctx` handler and the inner-list write in a plain handler, a reply (`ctx.after!(0, ...)`) or a template (`packages/core/Lens.roc`, tests/e2e/copies_test.roc).

`boink dev` keeps the model across a reload (with the app's `keep` when `main` gives one, else a generated one), and applies a change of markup only with no build ([TEMPLATES_DESIGN.md](TEMPLATES_DESIGN.md) 12.1).

### Form fields

Form fields show the model, as on the desktop ([recipe 5](#5-desktop-on-blitz)). When the user edits a field and a handler of that field itself runs for the edit's event (`input`, `change`, `click` or a key event), the field shows the model's value after the update. A handler that keeps the edit leaves the text and the caret as they are. A handler that refuses it takes the edit away, with the caret or the selection (and the end that Shift+Arrow moves) where it was before the key, or before the composition for an input method's commit. A handler that transforms it shows the model's text, with the caret as far from the end as the edit left it, never inside a character. A refused checkbox shows the model's state, a refused radio its whole group (the radios of one `name` and form that have a `checked` hole), a `details` whose own `click` handler ran the model's `open` (the browser's own toggle does not run; a `toggle` handler does not answer). A field with no handler of its own for the event, also one whose handler is on an element around it, keeps what the user did.

A `<select>` shows the option of the model's value after each update: also when its options come after the value, are added, moved or removed, and after a pick that its own handler refuses or transforms. A value that no option has selects none (the select is blank). Radios and checkboxes bind a group with `bind:group`: `<input type="radio" name="size" value="s" bind:group={size} />` checks the radio when `size` is "s" and writes "s" when it is clicked; `<input type="checkbox" value="rice" bind:group={fillings} />` checks the box when the list `fillings` has "rice", appends it at the end when it is checked (once) and removes it when it is unchecked, so the list is in the order the user checked the boxes. The model can be any type with `is_eq` (a tag union with `value={Small}`, a number, an item's id with `value={item.id}` in an `{#each}`), and a checkbox group's model a `List` of it. `bind:value` and `bind:checked` on a radio are compile errors that name `bind:group`.

While an input method composes in a field, nothing is written to it and its `input` handlers get nothing; the commit comes as one `input` at the end of the composition. A value the app writes meanwhile shows when the composition is canceled, and goes when it commits: the field then shows the committed text or the model's, never parts of both. A cleared preedit and a commit in one task are one commit.

In the server render (`Html.render`, [recipe 3](#3-ssr-with-hydration)) a textarea's value is its text and a select's value the `selected` of its option of that value (the option's `value`, else its text with the spaces stripped and collapsed; options in an `optgroup` count). Neither has a `value` attribute. Hydration takes the textarea with its text.

Known limits on the web:

- A field's own `input` handler must write the value at once, as on the desktop: a handler that keeps a number ("1.", "-"), writes something else, or starts a task that writes the value later makes each key go away; a write from a task moves the caret to the end of the text, as any script write does.
- Ctrl+Z and Ctrl+Shift+Z are the browser's: they go to the field's handler as an edit, and after the runtime wrote the field's value (an answer that changed the text, or a write from elsewhere) the browser's undo history of that field may do nothing.
- A server-rendered select whose model value no option has shows its first option until the runtime starts, then none. Two options with the model's value are both `selected` in the server render: the browser shows the last one until the runtime starts, then the first.
- How a Linux input method (IBus, Fcitx) delivers a cleared preedit and a commit through the browser is not tested; the tests drive the composition through the DevTools protocol.

Origin: these rules are the same as Joy's `runtime.js`, and are not HTML's or Chromium's: only a field whose value or state comes from the model is shown again, and a radio's whole group with it (Joy's `restoreControl` and `pinChecked`); the caret after a transformed edit keeps its distance from the end (Joy's `writeValue`), a cleared preedit is a cancel only when no commit follows it, and Firefox's `input` after `compositionend` is not a second commit (Joy's `compositionend` handling), and a select's value chooses its option when the option comes after it and again at each change of the options (Joy's `restoreControl` and `pinOptions`). The code here is new. Joy is under the Apache License 2.0: see `THIRD_PARTY_NOTICES.md` and `licenses/joy/README.md`.

### Handler modifiers

`|prevent` and `|stop` follow the event name of a handler, alone, together, and with a mode word in any order (`onclick|prevent={...}`, `onclick|stop={...}`, `onclick|shape|prevent|stop={...}`). They work on the web and on Blitz ([recipe 5](#5-desktop-on-blitz)), on an element's handler, a component's and a handler that uses `ctx`:

- `|prevent` cancels the event's default action (the DOM's `preventDefault`): a click on a checkbox does not toggle it and sends no `input` or `change`, a click on a link does not follow it, a submit does not submit. On the web there is no link-click subscription for client-side navigation: `|prevent` on an `<a>`'s `onclick` is what keeps the browser on the page, and the handler then changes the model (or calls `ctx.push_url!`).
- `|stop` makes the handler the last one the event reaches on its way up (the DOM's `stopPropagation`): a handler for the same event on an element around it does not run. The handlers of the element itself for that event all run (a `bind:value` and an `oninput|stop` on one field). Subscriptions (`<boink:window>`, `Html.keyboard`) still get the event.

When an event runs several handlers, a modifier of any of them applies: `onclick|prevent` on a `div` keeps a checkbox in it from toggling. A subscription's handler takes neither (`Html.keyboard` has its own `prevent`). DVUI refuses both at compile time, and macOS refuses `|prevent` (its controls act before the handler runs) and honors `|stop`.

### Custom elements

A template listens to the events of a custom element (a web component, such as Shoelace or Web Awesome) with a handler, as for a DOM event:

```html
<sl-input value={name} onsl-change={|v| name = v}></sl-input>
<my-list onpicked={|_| picked = picked + 1}></my-list>
<div onsl-change={|v| last = v}>
	<sl-input></sl-input>
	<sl-input></sl-input>
</div>
```

| Rule | Detail |
|---|---|
| Where | On an element whose tag has a hyphen (`<sl-input>`, `<my-list>`), with any event name. On another element (a wrapper `div`) only when the event name has a hyphen (`onsl-change`). `<div onmychange={...}>` is the error UNKNOWN EVENT: it can be a typo of `onchange` |
| Name | Lower-case letters, digits and `-`. An event name with upper-case letters (`myChange`) cannot be written in a template: use `Html.on("myChange", ...)` in a plain view, placed with `{@render V.view at f}` |
| Value | A handler in braces with its parameter. A text value (`onsl-change="go()"`) is the error ON ATTRIBUTE: the browser can run such text as script |
| The parameter | The custom element's `value` property as a `Str`, else "". The event's `detail` is not read |
| Delivery | As for a DOM event: a bubbling event reaches the element's handler, then the handlers around it; a non-bubbling event reaches only the element's own handler. `\|stop` and `\|prevent` work. An event from inside a shadow root reaches the host's handler when it is `composed` |

Blitz runs no JavaScript, so a custom element there has no script that sends its events. DVUI and macOS have no custom elements.

### Traps and restarts

A trap (a Roc `crash`, an overflow, a stack overflow) outside a task ends the app's wasm instance: in an update, a handler, the view, a subscription, a timer, a reply or the first mount. The runtime then starts a fresh instance of the same module on the same page:

- It drops everything the old instance owned: its event listeners, subscriptions (intervals, animation frames, window and document listeners), timers, sockets, pending tasks and replies. A fetch, timer or task wait of the old instance that ends later reaches nothing, and a task of it never resumes.
- It clears `#app` and mounts from `init!`, as a page without hydration does. The model is lost: the app restarts with the state `init!` gives, and the half-updated page is dropped, not adopted. `keep` does not carry the model across a restart. It is a `boink dev` feature (the model the last page saved when it went), and a restart does not load it.
- `mount` takes `restarts` (default 3): the number of restarts in one page load. A trap in the first mount of a restart counts too, so a mount that always traps never loops. The trap after the last allowed restart ends the app: the runtime calls the `mount` option `onFatal(error)` once (default: `console.error`), leaves the page as it is, ignores later events and keeps no instance. With `restarts: 0` the first trap calls `onFatal`.
- `app.restarts` is the count so far, and `app.fatal` is the error that ended the app (null while it runs). The check build prints `boink: restarted after a trap (N of M)` in the console at each restart (in check mode, `check: true`). The release build has no such text.
- A trap inside a task ends that task only, as before. The instance goes on, with no restart.
- In a browser without JSPI (`WebAssembly.Suspending`), an app with tasks does not start: `mount` rejects, `onFatal` (if given) gets the error once, there is no restart and the root is not cleared. An app without tasks needs no JSPI (docs/BOINK_SIGNALS.md 5.3).

```js
window.app = await mount({ wasm: './app.wasm', root, restarts: 3, onFatal: (e) => showSorryPage(e) });
```

Known limits: only a call into the instance from an event, a subscription, a timer, a reply or the mount is restarted. A trap in the runtime's other calls while it applies an update is thrown as before: the check flavor's `render_static` (the render law, which runs the view as the update did), and the counters it reads after each update (`stat_calls`, `stat_ops`, `stat_write`), which read a number and do not trap. A JavaScript error while the runtime writes the DOM is not a trap and is thrown as before.

### Keyboard shortcuts

A key handler, `onkeydown` or `onkeyup`, gets an `Html.KeyEvent`:

```roc
Html.KeyEvent : { key : Str, code : Str, mods : Html.Mods, repeat : Bool }
Html.Mods : { primary : Bool, shift : Bool, alt : Bool, secondary : Bool }
```

`key` is the W3C key value: the character that the key gives (`"s"`, `"&"`), or a key name (`"Enter"`, `"ArrowDown"`, `"Escape"`). `code` is the physical key, as on a US keyboard (`"KeyS"`, `"Digit1"`); use it for keys by place, such as W, A, S and D in a game. `repeat` is true for the keydowns of a held key. A shortcut is a key and exactly its modifiers:

```html
<div tabindex="0" onkeydown={|e|
	if e.key == "s" and e.mods == { ..Html.no_mods, primary: Bool.True } {
		saved = saved + 1
	} else if e.key == "Escape" {
		open = Bool.False
	}
}>...</div>
```

`Html.no_mods` has no modifier down. `primary` is the platform's shortcut key, and `secondary` is the other one:

| Platform | `primary` | `secondary` | `alt` |
|---|---|---|---|
| macOS (web on a Mac, Blitz on macOS) | Command | Control | Option |
| Windows, Linux | Control | Windows, Super or Meta | Alt |

The web and Blitz hosts make the event with one rule, so a shortcut works on every keyboard layout:

- With `primary` or `secondary` down, a letter comes in lower case: Primary+Shift+S and Primary+S under Caps Lock give `"s"`.
- With `primary` or `secondary` down, a letter of a layout that is not Latin (Cyrillic, Greek, Hebrew, ...) becomes the US letter of its key: Primary and the key S of a Russian layout give `"s"`. A Latin layout keeps its own letters: on AZERTY Primary+Z is the key labelled Z.
- With `primary` or `secondary` down and Shift up, a key of the digit row gives its digit: Primary+1 on AZERTY gives `"1"`, not `"&"`. With Shift down, the key gives what the layout prints (Primary+Shift+1 on a US layout gives `"!"`).
- Punctuation stays as the layout gives it. With no `primary` and no `secondary`, nothing changes: the handler sees what the user typed (`"S"` under Shift, `"ы"` on a Russian layout).
- While an input method composes, its key events do not reach handlers or key subscriptions.
- AltGr off Apple is not `primary` and not `alt`: AltGr+Q on a German layout gives `"@"` with no modifier.

A string compared with `e.key` that has more than one character must be a W3C key name: boink gives an error for `e.key == "Entr"`, with the hint `"Enter"`. A string compared with `e.code` must be a W3C code value (`"KeyQ"`, `"Space"`, `"ArrowLeft"`, `"F13"`): boink gives an error for `e.code == "KeyQQ"`, with the hint `"KeyQ"`. This holds for a `match e.code` arm too. `e == "Enter"` is an error too, with the hint `e.key == "Enter"`.

In Roc, `Html.on_key(|e, m| ...)` and `Html.on_key_with(|e, m, ctx| ...)` take the same event on an element, and `Html.keyboard` and `Html.on_key_down` on the document. `Html.on("keydown", ...)` stops the view with a message that names them. DVUI and macOS have their own key events: DVUI's `key` subscription, and macOS's `<shortcut>` (docs/BOINK_SCHEMA.md 21.2).

### Release build, any static host

```sh
mkdir -p build/site
scripts/roc-build-app.sh tools/roc/roc size examples/counter/app.roc build/site/app.wasm release
node scripts/strip-js-comments.mjs platforms/web/www/runtime.js build/site/runtime.js   # runtime.js without comments
cp examples/spa/www/index.html examples/spa/www/boot.js build/site/
python3 -m http.server -d build/site 8080          # or any static file server
```

| Item | Rule |
|---|---|
| `runtime.js` | The release one has no comments, as `roc-boink-runtime.js` of a release ([DEVELOPING.md](DEVELOPING.md#release-bundles-and-using-them)); a check build may serve the commented source |
| Flavor | The word `release`: no render law and no debug exports. The platform reads the app's `main`: a template app (`main = App.{ init!, view, ops }`) runs the op list of its templates and has no static render, a hand-written app the lowered view |
| Page | `mount({ wasm, root, flags, check: false })`. `check: true` only with a build without `release` (the check build). `restarts` (default 3) and `onFatal` (default `console.error`): see [Traps and restarts](#traps-and-restarts) |
| `examples/spa/www` | `index.html` has an empty `<div id="app">` and no inline script; `boot.js` mounts with absolute URLs (`/runtime.js`, `/app.wasm`) and passes `location.pathname` as the flags. Write your own `boot.js` to pass other flags |
| MIME types | `.js` must be served as `text/javascript` (the browser refuses a module script of another MIME type); serve `.wasm` as `application/wasm` |
| Deep links | A static host answers only the files it has. For `/some/view` to load the app, the host must answer `index.html` for paths that are not files (recipe 2 does) |

## 2. SPA served by basic-webserver

Example: `examples/spa`. A plain Roc client (a counter that shows the path it was opened at) in the release flavor, and a [basic-webserver](https://github.com/roc-lang/basic-webserver) app that serves it. No server render.

```sh
scripts/spa.sh check                               # roc check and roc test of client and server
scripts/spa.sh build                               # build/spa/release/www/ and build/spa/server
scripts/spa.sh serve release 8080                  # http://127.0.0.1:8080/ and http://127.0.0.1:8080/a/b
```

```
examples/spa/
  client/app.roc     the web app (Model, main = App.{ init!, view, ops })
  www/index.html     the page: an empty #app, /boot.js
  www/boot.js        mount({ wasm: '/app.wasm', ..., flags: location.pathname, check: false })
  server/main.roc    the basic-webserver app
  specs/*.scm        the deploy specs (recipe 8)
```

What the server does:

| Request | Answer |
|---|---|
| `GET /runtime.js`, `/boot.js`, `/app.wasm` | The file from `BOINK_WWW` (default `www`), served by the host without entering Roc, with its MIME type (`text/javascript; charset=utf-8`, `application/wasm`), a weak ETag, `cache-control: no-cache`, and Brotli, Zstandard or gzip when the browser asks |
| `GET` of a path whose last segment has no `.` (`/`, `/a/b`, `/v1.2/x`) | `index.html` (read once at start) with 200, `Content-Type: text/html; charset=utf-8` and the CSP of recipe 3. So a reload of a deep link mounts the app |
| Any other path (`/nope.js`, `/a/app.wasm`) | 404 |
| A method other than `GET` or `HEAD` | 405 with `Allow: GET, HEAD` |

The rule's limit: a deep link whose last segment has a dot (`/users/a.b`) is a 404; change `route` in `server/main.roc` if your paths have dots. For long caching, give the files content-hashed names and use `Server.file_root_with_cache` with `Server.public_for(seconds)` in place of `Server.file_root`.

## 3. SSR with hydration

Example: `examples/ssr`. The server renders each page from the request, and the browser adopts the server's nodes instead of making new ones (hydration). It is a dual build: one library with the page, built into a web client and imported by a basic-webserver server. `boink` only compiles the library's templates.

```
examples/ssr/
  lib/main.roc       package [Page, Flags, Percent] { core, html }
  lib/Page.boink     Model, init : Flags -> Model (pure), the view, the handlers
  lib/Flags.roc      the flags: the request's raw path and query, plus server data; encode, decode
  lib/Percent.roc    percent-decoding of the path and query (the same on both sides)
  client/app.roc     web app: init! = |s, _ctx| Page.init(Flags.decode(s)); view, ops
  client/boot.js     mount({ ..., hydrate: true }), release flavor
  client/boot-check.js  the same with check: true and a test hook (window.serverNodes)
  server/main.roc    basic-webserver app: request -> flags -> model -> Html.render -> page
  server/Route.roc   request -> Flags (the server's own data goes here)
  server/Shell.roc   the page around the render, the flags element, the CSP
  specs/*.scm        the deploy specs (recipe 8)
```

### Build and run

```sh
scripts/ssr.sh check                               # boink check and boink test of lib, client, server
scripts/ssr.sh build release                       # build/ssr/release/www/ and build/ssr/server
scripts/ssr.sh build check                         # build/ssr/check/www/ (check host, render law, test hook)
scripts/ssr.sh serve release 8080                  # http://127.0.0.1:8080/items/3?name=Ada
curl -s 'http://127.0.0.1:8080/items/3?name=Ada'   # the server's page, as the browser gets it
```

`scripts/ssr.sh build release` and `scripts/ssr.sh serve release 8080` do these steps:

```sh
tools/zig/zig build host boink
mkdir -p build/ssr/release/www
scripts/roc-build-app.sh tools/roc/roc size examples/ssr/client/app.roc build/ssr/release/www/app.wasm release
cp platforms/web/www/runtime.js build/ssr/release/www/
cp examples/ssr/client/boot.js build/ssr/release/www/
zig-out/bin/boink build --roc=tools/roc/roc --opt=speed --output=build/ssr/server examples/ssr/server/main.roc
BOINK_WWW=build/ssr/release/www PORT=8080 build/ssr/server
```

One server binary serves either flavor: `BOINK_WWW` names the `www/` it serves at `/static/*`. `site: "../lib/main.roc"` in the header of client and server names a local package with templates: `boink build` copies the package into the app's own copy (`client/.boink/app/pkg/site/`, its templates compiled with the app's target) and the copy's header names it; nothing is written in `lib/`. `.boink/` in `.gitignore` keeps every copy out of git.

### Per request

```roc
page_for = |raw_path, raw_query| {
	s = Shell.check_size(Flags.encode(Route.flags(raw_path, raw_query)))?
	model = Page.init(Flags.decode(s))
	Ok(Shell.page(Html.render(Page.view, model), s))
}
```

1. `Route.flags`: the raw path, the raw query (percent-encoded, as in the request line), and the data the server adds for this request.
2. `Flags.encode`: the string `s` the page will carry.
3. `Page.init(Flags.decode(s))`: the model of that exact string, through the same decode the browser runs.
4. `Html.render(Page.view, model)`, then the page:

```html
<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><title>Boink SSR</title>
<link rel="modulepreload" href="/static/runtime.js">
<script type="module" src="/static/boot.js"></script>
</head><body><script type="application/json" id="boink-flags">"S as a JSON string literal"</script>
<div id="app">BODY</div>
</body></html>
```

`boot.js` reads the flags element with `JSON.parse` and calls `mount({ wasm: '/static/app.wasm', root, flags, hydrate: true })`. The client's `init!` builds its model from the same string with the same pure functions, so its first update matches the server's nodes and the runtime adopts them (`app.hydration.hydrated` is `true`). Where the server's nodes differ from the view's, the runtime repairs only what differs and adopts the rest ([Hydration](#hydration)); only when nothing can be adopted does it clear `#app` and mount from the templates (`app.hydration.hydrated` is `false`, `app.hydration.error` says why): a bug costs a repair, not a broken page.

**Why the server builds its model from the string it embeds.** If the server made its model from the request directly, a field the encoding drops or changes would give the server one model and the browser another, and the page would not hydrate. Going through `Flags.decode(Flags.encode(...))` on the server makes the two models equal by construction: the same pure function on the same input.

### The flags

| Rule | Why |
|---|---|
| The flags are one `Str` (the web platform's `init! : Str, Ctx(Model) => Model`). Raw path and raw query; the library decodes what it uses (`Percent.decode`, `Percent.param`) | Both sides decode the same way |
| The codec is the app's. The example uses one field per line: each field escapes `%` to `%25`, then newline to `%0A`; decode splits on newlines and undoes `%0A`, then `%25`. The field count is fixed, and a missing field decodes to `""`, so an old page does not crash a new library | No parser in the client's wasm |
| JSON flags (`Encoding.Json`) only when the app already compiles a Roc JSON decoder into the client (then they cost about 0 B more). Otherwise use a line codec: a JSON decoder alone adds about 31 KB to a release wasm | Size |
| The flags element is a JSON string literal of `s` in which every `<` becomes the six characters `<` (backslash, u, 0, 0, 3, c). See the code below | Inside a `<script>` element only `</script` and `<!--` are dangerous; with no `<` neither can occur. `JSON.parse` gives the exact string back |
| Cap the encoded flags. The example: 64 KiB, over it 500 and a log line. The host caps the request head at 32 KiB, so only data the server adds can pass the cap: bound that data | The data is sent twice, in the flags and in the HTML |
| The same `core` path or URL in the library, the client and the server | One nominal `View` type |

The escape, from `examples/ssr/server/Shell.roc`:

```roc
script_json : Str -> Str
script_json = |s| Encoding.Json.to_str(s).replace_each("<", "\\u003c")
```

`Encoding.Json.to_str` runs on the server only, so the client pays nothing for it.

### Page rules

| Rule | Why |
|---|---|
| `init` is pure and takes only the flags. The client's `init!` may start effects through its `Ctx`, but returns `Page.init(...)` unchanged | Effects do not change the first model |
| `#app` holds the render and nothing else, no whitespace | An extra node is removed as a foreign node: a repair, and a repair in a list or region means no control in it keeps what the user did before the boot ([Hydration](#hydration)) |
| Valid HTML nesting in the view | The HTML parser changes invalid nesting (a `div` in a `p`, text directly in a `table`); the hydration of the page then repairs the parts that moved (rebuilt or created from the templates). The check build reports it in `app.promises`. In a template, boink gives a warning for each such nesting when it compiles (TABLE CONTENT, TABLE PART, IMPLIED END, NESTED ELEMENT, FOREIGN CONTENT, IGNORED ELEMENT, TEXT ELEMENT, LEADING NEWLINE, FOLDED NAME; a lint of the same kind, CLICKABLE LINK, for an `<a onclick>` with no `href`; [TEMPLATES_DESIGN 7](TEMPLATES_DESIGN.md#7-boink-messages)) |
| Hydration checks the element structure and the text, and the attributes of each adopted element ([Hydration](#hydration)) | An attribute the view gives gets the view's value; the attributes that run script or change behavior go unless the view gives them; others (an extension's `class`, `style`, `data-*`) stay. Check the raw response body for the server's own (recipe 8) |
| The client may be the check or the release flavor | Hydration reads the first update's op stream and the kind of each slot (`anchor_kinds`), not a static render in the wasm |
| `bind:group` (radio and checkbox groups, [BOINK_SCHEMA 16.9](BOINK_SCHEMA.md#169-general-fields-of-a-bind-row)): on each input of a form that is posted natively, write a static `value="..."` | `value={expr}` is not written to the DOM `value` attribute. So a native form submit or `FormData` sends no value for it, even when `expr` is a `Str` |

### Hydration

`mount({ ..., hydrate: true })` adopts the server's nodes for the view's first update (docs/BOINK_CONSOLIDATE.md rows RD1b, HY1, JF3). What a user and an app observe:

**The page format: region markers.** `Html.render` is the page a server sends, with hydration markers; `View.render` is the plain print, with none (for an e-mail, a static export, any HTML no runtime hydrates). `Html.render` (`View.render_page`) writes a comment pair around the nodes of each region: each list (`each`, `{#each}`), `show` (`{#if}` without `:else`), `switch` (`{#if}` with `:else`) and `await` (`{#await}`, its pending part on the server): `<!--boink:each-->` ... `<!--/boink:each-->`, `<!--boink:show-->` ... `<!--/boink:show-->`, `<!--boink:switch-->` ... `<!--/boink:switch-->`, `<!--boink:await-->` ... `<!--/boink:await-->`. They are part of hydration: they tell the runtime where each region's server nodes start and end, and the close marker becomes the region's anchor. They nest as the regions do (paired as a stack), an empty list or a hidden `show` is a pair with nothing between, and the markers of a list of table rows are in the `tbody`, those of a list of options in the `select`. None is written inside an element whose content the HTML parser reads as text (`textarea`, `title`, `style`, `script`, `xmp`, `iframe`, `noembed`, `noframes`, `noscript`, `plaintext`; HTML 13.1.2): a region there is adopted by its place. The render law (`View.render_law`), `View.render` and the native renders write none. Model text cannot forge a marker: `Html.render` escapes `<` and `>` in text and attribute values, so `<!--` and `-->` from the model are text. A marker that a page script or an extension inserts is only a comment where the runtime expects one: at worst a wrong repair, never script.

**What differs is repaired, the rest adopted.** Nodes are matched by their place. An element matches when it has the view's tag, for an `input` the same `type` (none is `text`), and when the view gives a static `id`, the same `id`; a text matches a text, which then gets the view's text. The rest:

| Server node | What happens |
|---|---|
| Matches | Adopted: the same node, with its focus, text selection, scroll, playing media and the listeners others added |
| Foreign (an extension's element, a comment that is not a marker, whitespace or text where the view has an element, an extra row) | Removed; the nodes around and above it are adopted |
| An element whose tag, `input` type or static `id` differs | Rebuilt from the templates, with what is under it; its siblings and parent are adopted |
| Missing (a row, an element) | Created in its place; the server element there is adopted by the view's node it matches after it |
| A region whose marker is missing, broken or unpaired | The region is made again (a full repair of it); never an error |
| Nothing in `#app` can be adopted | `#app` is cleared and mounted from the templates; `app.hydration.hydrated` is `false` |

A `<template>`'s content (where the HTML parser puts its children) hydrates as any element's children: it is matched and repaired by the same rules. It has no holes (HE1), so it hydrates as static nodes.

Lists have no identity in HTML: a row the view does not have at the front of a list makes each row after it be repaired one place on (its text set to the view's), and the last server row is removed. The page always ends as the view gives it. A check page (`check: true`) that loads `check-repairs.js` from the web platform's `www/` (serve.mjs puts it in every page; `examples/ssr`'s `boot-check.js` imports it) tells each repair in the console, `boink: hydration repaired removed|rebuilt|created TAG at #app>1>0>2` (the child indices from `#app` at the time of the repair, comments and texts counted), at most 20 lines, then `boink: hydration repaired …and N more`; a rebuilt `#app` is one line. A release page prints nothing, and its runtime.js has only the call of the hook (`boinkRepair`), which it makes in check mode only.

**Attributes of an adopted element.** An attribute the view gives (static, or a hole) has the view's value. An attribute the view does not give is removed when it runs script, loads, or changes behavior, validation or identity: every `on*`, every URL attribute of the runtime's list for `javascript:` URLs (`href`, `src`, `action`, `formaction`, `data`, `xlink:href`; `to`, `from`, `by`, `values` of an SVG animation), `disabled`, `readonly`, `checked`, `selected`, `value`, `hidden`, `inert`, `open`, `id`, `name`, `for`, `form`, `tabindex`, `autofocus`, `contenteditable`, `role`, `target`, `required`, `pattern`, `min`, `max`, `step`, `maxlength`, `multiple`, `accept` and every `aria-*` (one table, `SWEPT` in `platforms/web/www/runtime.js`). Any other (`class`, `style`, `data-*` an extension adds) stays. A rebuilt element has the view's attributes. Removing `value`, `checked` or `selected` changes a control's default only, never its current state.

**Form controls the user changed before the boot.** A control is dirty when its state is not what the server's HTML gave it: a text that is not its default value, a checkbox or radio whose checkedness is not its default, a select whose selected options are not those with `selected` (or, with none, the one the browser picks; HTML 4.10.7). Autofill counts. Dirtiness is decided first, from the HTML as the browser parsed it, before the attributes above are removed. Then:

| Case | What happens |
|---|---|
| A dirty control that is adopted | It keeps its state, its focus and its selection through the first update. Right after it, in the same task, each such control is delivered once, in document order, through its own handlers as the user's change: `input` (if it has an `input` handler), then `change` (if it has a `change` handler). A text field that has the focus gets `input` only; its `change` comes when the user commits. Of a radio group, only the radio the user checked is delivered |
| After the delivery | The field rules hold (recipe 1, [Form fields](#form-fields)): an accepted state stays, a refused or transformed one shows the model's value |
| No handler of its own for the event | It keeps the user's state; nothing is delivered |
| In a part that was rebuilt or created, or in a list or region where anything was repaired | Not kept, not delivered: it has the view's state. A shifted row would get the wrong row's edit; rows of the same text cannot show the shift. Losing the edit is the smaller harm |
| Not dirty | It gets the view's state, as any adopted node; nothing is delivered |

Limits: a control in a composition (IME) when the runtime starts is not handled; its text is a dirty text like any other. A file input with files chosen before the boot keeps them (a script cannot write its files) and nothing is delivered.

Specs: `examples/hydrate_repair/specs` and `examples/hydrate_await/specs` (each case above on a served page whose boot the spec holds, [BOINK_SPECS 6.18](BOINK_SPECS.md#618-built-jf3-a-held-boot-and-hydrations-repairs-on-the-web)).

### XSS

Request data reaches the page only through `Html.render` and the flags element.

| Place | Rule |
|---|---|
| Text and attribute values | `Html.render` escapes text (`&`, `<`, `>`) and attribute values (also `"`). Every attribute is double-quoted, so `'` needs no escape |
| The text of `style` and `script` elements | Raw text: printed with no escape, as the HTML parser reads it. The tag goes in any case (`STYLE`, `Script`), in HTML only: in an `svg` or `math` element (outside `foreignObject`, `desc`, `title`, `mi`, `mo`, `mn`, `ms`, `mtext`) their text is escaped like any other. Its content is its text children joined in order, holes included: one text node on every host. Other children (an element, `each`, `show`) stop the view. A text that would end the element is left out, by `Html.render` and on every host: `</style` or `</script` (the element's own name) in any case, and `<!--` in a `script`, also when the texts before it in the element complete it; with a hole among the children, the whole text is left out (docs/BOINK_SPECS.md 6.19). The check build prints `boink: refused the raw text` in the console. Never put request data in a `style` or `script` child: CSS and script are code |
| Void elements (`area`, `br`, `col`, `embed`, `hr`, `img`, `input`, `link`, `meta`, `source`, `track`, `wbr`) | The tag goes in any case (`BR`, `Img`), in HTML only (an SVG `source` is not void). A void element has no end tag and no children: children in the view are not printed or mounted |
| Attributes named `on` and a letter, in any case (`onclick`, `ONERROR`) | Refused (web): the attribute is left out, by `Html.render` and by the browser runtime, from a hole, a property, a flag or the view's own text. A handler is a Roc function (`Html.on_click`, `onclick={\|e\| ...}`). Names such as `once` are refused too; `on-click` and `data-onclick` are not. The check build prints `boink: refused the handler text of onclick` in the console |
| `srcdoc` (iframe: HTML of the page's own origin) | Allowed. Never from request data: its scripts run with the page's origin, unless the `sandbox` attribute lacks `allow-scripts` or `allow-same-origin` |
| URL attributes (`href`, `src`, `action`, `formaction`, `data`, `xlink:href`; any element) | A `javascript:` URL is refused (web): the attribute is left out, by `Html.render` and by the browser runtime, whatever it was before. It covers holes, properties and attributes written in the template. In a template, boink gives the error SCRIPT URL for such a literal value (`href="javascript:go()"`), with the same rule. The scheme is read as a browser reads it (any case, tabs and newlines inside, controls and spaces before it). The check build prints `boink: refused a javascript: URL in href` in the console. Other schemes are not refused: check a request's URL when a `data:` document (`iframe`, `object`) or another site is a problem. Blitz keeps the attribute; a click on a link there opens only http, https and mailto links ([recipe 5](#5-desktop-on-blitz)) |
| SVG animation (`animate`, `set`, in any case and with any prefix: `to`, `from`, `by`, `values`) | A `javascript:` URL is refused (web) by the rule of URL attributes, whatever the `attributeName` is, as an animation can write it in the `href` of a link. The value is read as a list with `;` between the entries, and one such entry is enough. A hole that hydrates on a page with such a URL removes it and restarts the animation |
| `Html.prop_of`, `Html.bool_of` | Write the state of a control: the properties `value`, `checked`, `selected`, `selectedIndex`, `indeterminate`, `muted`, `scrollTop`, `scrollLeft`. Any other name is an attribute only, so `innerHTML`, `outerHTML`, `textContent` or `text` make no markup and no script. Set another property (`volume`, a custom element's) through a port |
| Names of elements and attributes (plain Roc views: a name can come from a value) | A tag is an ASCII letter, then no whitespace, control or `"'<>/=`; an attribute name is not empty and has none of these. An element with another tag is written as `boink-refused`, with its attributes, holes, handlers and children; an attribute with another name is left out, also a hole. The same holds in `Html.render` and on every host with a DOM. The check build prints `boink: refused the tag` or `boink: refused the attribute name` in the console. A name that is one can still be a choice with effects (`script`, `srcdoc`): take it from a list of your own, never from request data |
| `Ctx.navigate!` | A `javascript:` URL is refused by the same rule: nothing happens (the check build prints it in the console). `push_url!` and `replace_url!` take only URLs of the page's own origin: the browser throws on others |
| `style:` values (`Html.style_of`) | One property. A value that would end its declaration, or reach past it, is left out with its property, by `Html.render` and on every host: a `;` or a `{` outside brackets, a `!` (so `!important`: write it in a stylesheet), a bracket with no partner, a string, comment or `url(` with no end, a function whose name ends in `url` (`xurl(...)`). So `red;` (a `;` at the end), `red !important` and `url(a\20 b)` (an escape that a space ends; write `url("a b")`) are left out too. The check build prints `boink: refused the style declaration` in the console. A `url(...)` in the property's own value (`background-image`) still makes a request |
| A whole `style` attribute (`style={v}`, `Html.attr_of("style", ...)`), the text of a `style` element | Allowed, as CSS: it can cover the page and request any URL. Never from request data; use `style:` for one property |
| The shell (`<title>`, anything outside `Html.render`) | The shell's own: escape it yourself |
| The flags element | `script_json` above. It is before `#app`: `getElementById` gives the first element with an id, so an element of the view with `id="boink-flags"` does not take its place |
| `id` and `name` from request data | An element's `id` or `name` can take the place of one that page scripts look up, or of a property of its form. Put a prefix before it (`user-` and the value) |

### CSP

The example sends `Content-Security-Policy: script-src 'self' 'wasm-unsafe-eval'; object-src 'none'; base-uri 'none'` with every page. `'wasm-unsafe-eval'` lets the browser compile `app.wasm`. The page has no inline script: `boot.js` is a file (one per flavor, the test hook only in the check one), and the flags element is a JSON data block, which the browser does not run.

### `{#await}` in a hydrated page

`examples/ssr/lib/Page.boink` has an `{#await}` on `/greet` whose task GETs `/api/greet` on the same server.

| What | How it works |
|---|---|
| On the server | `Html.render` renders the await's pending part. No task runs on the server |
| In the browser | The runtime adopts the pending part with the rest of the page and starts the task once, after hydration. Its settle replaces the pending part as in a SPA |
| The task's requests | Same origin as the page, or a CSP with a `connect-src` that names the API's origin |
| Later writes | A write to a field the task does not read starts nothing; a write to a field it reads restarts it (the await's key, [TEMPLATES_DESIGN.md](TEMPLATES_DESIGN.md) 4.3) |

### basic-webserver

| Item | Note |
|---|---|
| Version | basic-webserver 0.22.0, built for the Roc nightly in `.roc-version` (see [Hosting](#hosting)) |
| Static files | `Server.static_mount` and `Server.static_file` are served by the host, with no Roc call |
| Threads | `respond!` runs on several threads at once. The `Context` (the example: a SQLite handle) is shared by every handler thread; the library is pure |
| `Html` | basic-webserver has its own `pf.Html`. Import Boink's as `html.Html`, and do not import `pf.Html` under the same name |
| Routing | `path` and `query` are in the flags; the app reads them in `init` |

## 4. Build-time prerender (the hydration test)

`node scripts/prerender.mjs <app.wasm> <out.html> [flags]` runs an app's check wasm in Node (`start`, then `render_page`: `Html.render`, with the region markers of [hydration](#hydration)) and writes the page render. `tools/zig/zig build web-apps` runs it for each example whose `www/index.html` has the marker `<!--ssr-->` (`examples/hydrate`, `examples/svg`), and `serve.mjs` puts the file at the marker:

```sh
tools/zig/zig build web-apps
node scripts/prerender.mjs build/speed/hydrate.wasm build/speed/hydrate.html
```

This is what tests hydration in this repo (`examples/hydrate/specs`, `examples/hydrate_repair/specs`, run by `tools/zig/zig build spec-web`). It is not a way to deploy changing content: the page is fixed at build time, effects of `init!` do not run, and a release wasm has no static render (its output is empty). For pages that depend on the request or on data, use recipe 3.

## 5. Desktop on Blitz

`platforms/blitz`: the same engine and core with an HTML and CSS renderer ([Blitz](https://github.com/DioxusLabs/blitz)) in a native window. A desktop app uses `packages/html` as its vocabulary, so its view is written as for the web; only the platform line of the header differs. Examples: `examples/blitz/`.

```sh
scripts/blitz.sh host                               # the host library (Rust and Zig) for this machine
scripts/blitz.sh build examples/blitz/counter.roc   # build an app, print the binary's path
scripts/blitz.sh run examples/blitz/todos.roc       # build an app and open it in a window
```

Blitz keeps the nesting the view writes, as the web host does: no HTML parser sits between a view and its DOM, so text or a `span` directly in a `table`, a `tr` or `td` outside a table, a `p` in a `p` or an `a` in an `a` mount as written, in plain Roc views and in templates alike. Text or an element that is not a table part directly in a `table`, `thead`, `tbody` or `tfoot` is shown in an anonymous row and cell of its own, and directly in a `tr` in an anonymous cell, as CSS says and as the web shows a table built by the DOM API. In a template, boink gives the warning TABLE CONTENT for it. On the web, the same nesting makes the browser's HTML parser move the content out of the table in a server-rendered page, so its hydration falls back to a full mount.

Links: a click on `<a href>`, or Enter on the focused one, opens an http, https or mailto URL in the user's browser or mail program. Any other scheme (`file:`, `javascript:`, `smb:`, `tel:`, an app's own) opens nothing, whatever the view or the data put in the `href`, and is one line in the log, as is an `href` that is no URL (`https://`: the line says the address could not be parsed). A link inside the app (`href="/about"`) opens nothing either: a desktop app has no pages and no address. Keep the place in the model, and change it in `on_click`:

```roc
el("button", [Html.on_click(|m| { ..m, page: About })], [text("About")])
```

`href="#id"` scrolls to that element. To open something else, such as a file or another program's scheme, call `Desktop.open!(io, target)` from a task: it takes any target the app chooses, so never one from data the app does not trust. A target with a leading `-` is `Err(OpenFailed(...))` (`xdg-open` would read it as an option; write `./-name` for such a file), and the title and body of `Desktop.notify!` are never options.

What `Desktop.open!` starts is on its own: the app never ends it, also when the task is canceled, its view goes or the app quits, and reads nothing of its output. The answer is `Ok({})` when the opener ended with exit code 0, or still runs after 5 s (it became the browser, or the program it opened, and runs until the user closes it). So `Ok` means handed over, not that anything is shown. Another exit code is `Err(OpenFailed("exit code N"))`, and an opener that cannot be started is `Err(OpenFailed("xdg-open"))`. A cancel ends the wait at once and leaves the opener. `Desktop.notify!` is the same, but has no limit: its answer comes when `notify-send` ends. To run a program the app controls, use `Process.run!` or `Process.spawn!`, which a cancel does kill.

A desktop app has no URL and no ports either: `ctx.navigate!`, `ctx.push_url!`, `ctx.replace_url!` and `ctx.port_send!` do nothing on Blitz. The first call of each, in a run of the app, is one line on standard error, such as `[host] ignored navigate!: Blitz has no URL (docs/RECIPES.md, "Desktop on Blitz")` or `[host] ignored port_send!: Blitz has no ports (docs/RECIPES.md, "Desktop on Blitz")`; later calls are silent. An app that also runs on the web can leave the calls in. On Blitz, keep the place in the model (above), and call the OS through `pf.Desktop`, `pf.File` and `pf.Process` where the web has a port.

A template (`.boink`) of a Blitz app cannot name them at all. boink reads the platform line of the app, and for `platforms/blitz` it gives the error SUBSCRIPTION at `<boink:port>` and at `<boink:url>` when it compiles the template, with the reason (no ports, no URL bar). The same template compiles for the web. To run one template on both, put the two tags in a component that only the web app uses, or leave them out and call the OS through `pf.Desktop`, `pf.File` and `pf.Process` on Blitz.

Form fields show the model. When the user edits a field (types, deletes, pastes, cuts, commits an input method's text, undoes, toggles a checkbox, radio or `details`) and a handler of that field itself runs for the edit's event (`input`, `change`, `click` or a key event), the field shows the model's value after the update, as the view says:

- The handler keeps the edit (`{ ..m, name: v }`): the text and the caret stay as the user left them.
- The handler refuses it (gives the model back as it was): the edit goes away, and the caret, or both ends of the selection with the end that Shift+Arrow moves, are where they were before the key. After a refused input method commit they are where they were before the composition. A refused checkbox shows the model's state, also one the model never set to true, and a refused radio shows its whole group as the model has it (the radios of one `name` and form; other groups are left alone). A refused `details` stays as the model has its `open`.
- The handler transforms it (upper case, a filter, a length limit, separators): the field shows the model's text, with the caret as far from the end of the text as the edit left it, never inside a character. A transform back to the text from before the edit is a refusal.
- No handler of the field ran: the field keeps what the user did. That holds for a field with no handler for the event, for a field whose only handler is on an element around it (that handler gets the event and can write the model, which the field shows when the model's value changes), and for a field with no `value` (or `checked`) hole. A field with only a `change` handler keeps what is typed until Enter or until it loses the focus; a refused `change` then goes away.

While an input method composes in a field, nothing is written to it: the preedit goes on. A value the app writes meanwhile shows when the composition is canceled. After a commit the field shows the committed text, or the model's text when the handler refuses or transforms the commit, never parts of both, and the handler gets one of these texts. A composition canceled over a selection deletes the selection, and that edit goes to the field's `input` handler: what the handler keeps replaces a value the app wrote during the composition, and one Ctrl+Z gives back the text from before the composition with its selection, its ends in text order (the end that Shift+Arrow moved is not kept).

So a field's own `input` handler must write the field's value at once, in the update of the event. Fields that do not do that cannot be typed in:

- A handler that keeps a number (`I64.from_str(v)`, the model as it was when that fails): the user cannot type "1." or "-", which are no number yet. Keep the text in the model, and parse it where you use it.
- A handler that writes something else (a counter) and leaves the value as it was: each key goes away.
- A handler that leaves the model as it was and starts a task that writes the value later: the key goes away and comes back when the task writes it, and a key typed before that is lost.

Undo and redo in text fields: Ctrl+Z undoes, Ctrl+Shift+Z and Ctrl+Y redo, in a text input or a textarea (the letter counts in any Latin layout, under caps lock too; in a Cyrillic, Greek or Hebrew layout the key where a US keyboard has Z or Y). Each field has its own undo history. What your `input` or `change` handler makes of an edit (upper-cased, trimmed, formatted), also the handler of an element around the field, is undone together with that edit: one Ctrl+Z gives back the text before it, and the model gets that text through the field's `input` event. Any other write to the field (by a `keydown` or `click` handler, a task, a timer, another field's handler) starts its history anew. Typing is one step, pauses included; a caret move, a click in the field, leaving it, Enter, each word delete (Ctrl+Backspace, Ctrl+Delete), a cut, a paste and an input method's composition start a new one, and so do Backspace and Delete after typing. Undo and redo send one `input` event when they changed the text and none when there is nothing to undo; they send no `change` by themselves (leaving the field does, as after typing). Nothing happens in a `readonly` or disabled field, or while an input method composes. A field keeps at most 1000 steps and 1 MiB of their text. This differs from browsers, which keep one history per page and, after the app writes a field, undo into texts nobody wrote and send `input` events for undos that change nothing.

### No usable GPU

A Blitz window is drawn on the GPU: with Vulkan on Linux, Metal on macOS, Direct3D 12 or Vulkan on Windows. When a window cannot be drawn, the first one or one opened later, or when a window's surface cannot be configured again after a resize, the app ends with exit status 1 and one line on standard error:

```
[host] no usable GPU: no GPU adapter for window 0. A window needs a Vulkan driver; check with `vulkaninfo --summary` (docs/RECIPES.md, "No usable GPU"): No suitable graphics adapter found; ...
```

It says what could not be made (the GPU adapter, its device, the window's surface, its configuration or the renderer), for which window (0 is the main one), what a window needs, the command that shows whether it is there, and the reason the graphics library gave.

| OS | A window needs | Check with | When it is missing |
|---|---|---|---|
| Linux | a Vulkan driver | `vulkaninfo --summary` (package `vulkan-tools`): it lists at least one device | Install the GPU's Vulkan driver: `mesa-vulkan-drivers` for Intel and AMD (Debian, Ubuntu, Fedora), NVIDIA's own driver for NVIDIA. With no GPU, as in many virtual machines, Mesa's software driver (lavapipe, in the same package) draws on the CPU. OpenGL alone is not enough |
| macOS | a GPU with Metal | `system_profiler SPDisplaysDataType`: it has a line `Metal Support` | A virtual machine may have none |
| Windows | a driver with Direct3D 12 or Vulkan | `dxdiag`, tab Display: "Feature Levels" has 11_0 or higher | Install the GPU vendor's driver |

Environment variables can hide a working driver: `VK_DRIVER_FILES` and `VK_ICD_FILENAMES` (Linux) name the drivers Vulkan may load, `WGPU_BACKEND` the graphics API and `WGPU_ADAPTER_NAME` the adapter. Unset them and start the app again. The tests and the headless modes of an app (`--boink-ui`, `--boink-run`) need no GPU.

An app in a directory with `.boink` templates is built by `boink` (an app with templates names `ops` in `main = App.{ init!, view, ops }`). `boink dev` runs on Blitz too (`--host=blitz`, or an app that names a `roc-boink-blitz` URL): the dev build links the dev mode of the host in the URL bundle, so `boink dev app.roc` needs no checkout (in the repository, an app on `platforms/blitz/main.roc` gets the host built by `scripts/blitz.sh` first; `--no-host-build` skips that). Dev mode is on the web, Blitz, macOS and DVUI platforms. On macOS (`--host=macos`, or an app on the macOS platform) `boink dev app.roc` builds the app, starts it, swaps a markup edit in with no build, and restarts it after a code edit with the model (`keep`) and the window's place kept; the host library of the URL bundle has dev mode, so no checkout and no host build are needed. On DVUI (`--host=dvui`, or an app on the DVUI platform) `boink dev app.roc` does the same with the model kept; the dev build draws from the template's op list, so a markup edit swaps in with no build. `boink dev app.roc -- --script FILE` runs the app headless on a script whose `dev MS` step waits for the changes. The release artifact is the URL bundle `roc-boink-blitz` plus the `boink` archive of the system, for app authors who have only `roc` and `boink`; the examples are in `examples/blitz` of the repository. Design: [docs/gpu/blitz-design.md](gpu/blitz-design.md).

An `<input type="range">` is a track and a thumb in the accent color (`accent-color`, else the text color), 129 x 16 px unless the app sizes it. Its value is the middle of `min` (default 0) and `max` (default 100) when it has none, and is clamped to them and moved to a step of `step` (default 1; `any` for no step). ArrowRight and ArrowUp add the step (a hundredth of the range with `step="any"`), ArrowLeft and ArrowDown take it away (Left and Right swap with `direction: rtl`), Page Up and Page Down move a tenth of the range, and Home and End go to the ends. A press on the track moves the thumb there, a press on the thumb takes it where it is, and the thumb then follows the pointer until the release, also outside the range. Each change sends `input` with the new value, so `bind:value` and `Html.on_input` follow; a key and the end of a drag send `change` when the value changed. A disabled range takes no key, no press and no focus. Assistive technologies see a slider with its value, minimum, maximum and step, and can set the value. What a browser does that Blitz does not: a vertical range (`writing-mode`), the tick marks of a `list`, and pointer capture (the `pointerup` and `click` at the end of a drag outside the range go to the element under the pointer).

A `<select>` is a box with the label of its selected option and an arrow, as wide as its widest option, and the list of its options opens over the window. The selected option is the one that the select's `value` names (so `bind:value` and `Html.prop_of("value", ...)` hold it also when the options come after the value), else the last option with `selected`, else the first option that is not disabled; a value that no option has selects nothing, and the box is empty. A click on the box, Space, Alt+ArrowDown, Alt+ArrowUp, F4 and Enter open the list. In the list the arrow keys, Page Up, Page Down, Home and End move the highlight, letters go to the next option whose label starts with them, the pointer highlights the row under it, and a click or Enter chooses the highlighted option; Tab chooses it and keeps the focus on the select. Escape, a click outside the list (which also reaches the page) and Alt+ArrowUp or Alt+ArrowDown close the list: with no change when the keys moved nothing, else with the option the keys moved to, as Chrome does. On the closed select, ArrowDown and ArrowRight choose the next option, ArrowUp and ArrowLeft the one before, Page Down and Page Up go three options on, Home and End to the first and the last, and letters choose the next option whose label starts with them (typed within one second they make one word). Disabled options, the options of a disabled `optgroup` and the group labels are passed over; a disabled select takes no key, no click and no focus. Each choice that changes the value sends `input`, then `change`, with the new value. Assistive technologies see a combo box with its label, the label of its selected option as the value, and its expanded state; while the list is open they see a list box with a list item for each option, the highlighted one selected. A handler that refuses a choice (gives the model back as it was) shows the model's option again, as for the other fields. The limits on Blitz: `multiple` and a `size` over 1 show the same drop-down list of one choice, not a list box (the first such select of a run is one line on standard error; a template that writes `multiple` or a `size` over 1 as a literal on a `<select>` is the compile error REFUSED ATTRIBUTE, and a value from a hole is not checked); after a choice there is no `click` event on the select (Chrome sends one); the list has its own look (the select's font, black on white, the highlight in blue), not the system's; the `required` constraint is not checked; on Linux a screen reader does not get a closed select's value over AT-SPI (AccessKit 0.21 does not give it), and reads the selected option only while the list is open.

An `<input type="file">` is a "Choose file" button and the chosen file's name, or the number of files. It takes the app's font, color, width and outline; the button has no selector of its own. A click opens the system's file chooser, and so do Enter and Space when the input has the focus; a drop on the input picks the dropped file. A disabled input does none of these.

### Modal dialogs

`ctx.show_modal!(selector)` opens the `<dialog>` at `selector` as a modal, and `ctx.close_modal!(selector)` closes it, on the web and on Blitz, after the update that called them. Keep the dialog's `open` in the model, and set it to false in the dialog's `close` handler, so the view has the same `open` as the window (the render law):

```roc
el("button", [Html.on_click_with(|m, ctx| { ctx.show_modal!("#confirm"); { ..m, open: True } })], [text("Delete")])
el(
	"dialog",
	[attr("id", "confirm"), Html.bool_of("open", |m| m.open), Html.on("close", |_, m| { ..m, open: False })],
	[
		el("p", [], [text("Really delete?")]),
		el("button", [Html.on_click_with(|m, ctx| { ctx.close_modal!("#confirm"); { ..m, open: False } })], [text("Yes")]),
		el("form", [attr("method", "dialog")], [el("button", [], [text("No")])]),
	],
)
```

While the dialog is open:

- The focus is in it: on its first element with `autofocus` that can take the focus, else on its first element that can, else on the dialog. That element is scrolled into view.
- The rest of the page is inert: a click there, or on the backdrop, focuses the dialog and reaches no handler of the page; Tab and Shift+Tab go round the dialog's elements only; the page's elements are not focusable for a screen reader.
- The dialog is in the top layer: it is painted over everything, also over a `position: fixed` box with any `z-index`, on its `::backdrop`, and it matches `:modal`.
- Escape sends `cancel` to the dialog, then closes it. To keep it open, use a `keyboard` subscription that prevents Escape: then no `cancel` comes.
- A second `show_modal!` of another dialog opens it over the first. Escape closes the top one.

When the dialog closes (`close_modal!`, Escape, a button of its `<form method="dialog">`), the focus goes back to the element that had it before the dialog opened, without scrolling, and the dialog gets `close`. `show_modal!` on a dialog that is open as a modal does nothing; `close_modal!` on a closed dialog does nothing. A dialog that the view removes closes with no `close` event.

On Blitz (Blitz patch 0064) these limits hold: `::backdrop` paints only its `background-color` (a gradient or an image is not painted); a transform on an element around the dialog is not applied to the dialog; `returnValue` is not kept; a dialog that the app shows with `open` only (no `show_modal!`) is not modal, as on the web.

### Keyboard

A Blitz window does not do everything a browser does with keys. These do not work:

- `readonly` and `maxlength`: a user can edit a read-only field and type past the length.
- Tab does not leave an `<iframe srcdoc>` once focus is in it.
- A click on the `<label>` of a `select`, `textarea` or `button` does not focus or click it, and a click on the label of a file input opens no chooser.
- `<input type="reset">` does nothing.
- An empty `required` field blocks a submit and takes the focus, but Blitz shows no message there and sends no `invalid` event.
- Of the constraints of a form, Blitz checks only `required` on a text field, a `textarea`, a checkbox and a radio button: not `pattern`, `min`, `max`, `step`, `minlength`, `maxlength`, the format of an `email` or `url` field, nor `required` on a `select` or a file input.
- A positive `tabindex` does not change the Tab order: Tab follows the document.
- The arrow keys scroll the page on a radio button with no `name` (a browser moves to the next unnamed one and checks it).
- `autofocus="false"` gives no focus, where a browser gives the field the focus as for any value of `autofocus`.
- The Menu key does nothing.
- A number field takes only the characters of a number (0 to 9, `.`, `e`, `E`, `+`, `-`), but its value is the text it shows: a browser gives `3` for `+3` and an empty value for `..`.
- Escape does not clear a search field, and Shift+Insert (paste), Ctrl+Delete, PageUp and PageDown in a `textarea` and the arrow keys in a number field do nothing. There is no paste by the middle mouse button or from a context menu.
- `details` sends no `toggle` event.
- The keys scroll the page or a box at once; Chrome animates the scroll by default.
- When the caret moves in a text field that is scrolled out of view (by typing or by an arrow key), the page does not scroll back to the field.
- When an element in a box with `scroll-behavior: smooth` takes the focus, the box scrolls to it at once (the page follows its own `scroll-behavior`).

Escape closes the top modal dialog, as in a browser ("Modal dialogs", above): the dialog gets `cancel`, then `close`, and the focus goes back. A `keyboard` subscription that prevents Escape keeps the dialog open. Escape does nothing on a dialog that the view opened with `open` only.

Not available: `<input>` of type `date`, `time`, `datetime-local` and `color` has no editor or picker (typing changes nothing), `contenteditable` cannot be edited, `popover` and `popovertarget` show nothing, and an unknown `type` is not a text field. Use text fields or controls of the app's own.

## 6. Desktop on DVUI

`platforms/dvui` with `packages/dvui`: a GPU UI drawn with [DVUI](https://github.com/david-vanderson/dvui) on SDL3 on Linux, with tasks, HTTP(S), stdio and WebSockets. The platform gets bug fixes only; the Blitz platform (recipe 5) supersedes it. An app has the shape of every platform: `app [Model, main]` and `main = App.{ init!, view }` (`import core.App`); a template app's `view` is the module's (`view = Counter.view`), and the platform lowers it at run time.

```sh
tools/zig/zig build dvui-run -Ddvui -Dapp=examples/dvui/todos.roc
```

Guide: [docs/dvui/README.md](dvui/README.md) (setup, the window host, headless tool mode, tests, the SDK). Templates on DVUI: [docs/dvui/TEMPLATES.md](dvui/TEMPLATES.md).

## 7. macOS

`packages/macos` (the `Mac` vocabulary of AppKit views and its template schema), `platforms/macos` (the Roc platform, the Zig engine adapter and the Swift AppKit host). Examples: `examples/macos/` (`counter`, `counter_tpl`, `todos_tpl`, `contacts_tpl`). An app is one `App` value as on the other platforms, and gives its view as template ops: `main = App.{ init!, view, ops }`. Templates use the macOS schema from the app's platform line, so the same `boink` compiles them; `{#await}` is an error on macOS (`AWAIT TARGET`).

On any machine you can check the templates and build the engine library for Apple silicon:

```sh
zig-out/bin/boink check --roc=tools/roc/roc examples/macos/counter_tpl/app.roc
tools/zig/zig build macos-engine                   # zig-out/lib/libboink_engine.a, zig-out/include/boink_engine.h
```

The app links on a Mac with the Swift host and the AppKit frameworks. Brief for the Mac build: [docs/BOINK_MACOS_HANDOVER.md](BOINK_MACOS_HANDOVER.md); targets and schema: [docs/TEMPLATE_TARGETS.md](TEMPLATE_TARGETS.md).

## 8. Tests: TestHost and specs

| Tool | What it runs | Command |
|---|---|---|
| `core.TestHost` | A view on a model in pure Roc: mount, fire a handler by selector, the render law, hole calls and DOM writes. No platform, no browser | `tools/roc/roc test tests/unit/main.roc` |
| Specs on the native runner | `.scm` specs beside an app (`examples/<app>/specs/`, `tests/spec/specs/`), each app on the test-only spec platform (`platforms/spec`), with effects | `tools/zig/zig build spec-native` |
| Specs on the web runner | The same specs in headless Chromium on the check host; also the pages of an external server (`(setup (page "/PATH") (hosts web))`: the raw response, hydration) | `tools/zig/zig build spec-web` |
| Deploy specs | Recipes 2 and 3 built, served on a free port by their own server, and their specs run on the web runner: MIME types, deep links, 404s, the escapes in the raw body, the CSP, hydration with the server's nodes, the `{#await}` start | `scripts/e2e-deploy.sh` (or `tools/zig/zig build e2e-deploy`) |

A TestHost check, from `tests/unit/TestHostTests.roc`:

```roc
expect {
	lens = Lens.new(|m| m.xs, |m, f| { ..m, xs: f(m.xs) })
	view = Html.el("div", [Html.on_click(|m| { ..m, xs: m.xs.rev() })], [Html.each(lens, |x| x, Html.el("p", [], [Html.text_of(|x| x)]))])
	h = TestHost.start(view, { xs: ["a", "b", "c", "d"] }).fire_on("div", 0, "click", "")
	h.writes() == 3 and h.lawful() and h.html() == "<div><p>d</p><p>c</p><p>b</p><p>a</p></div>"
}
```

`fire_on` and `fire` run pure handlers only. A handler that takes a Ctx stops the test with "handler takes a Ctx: use fire_on_with!". A template handler with an edit statement on a list that an `{#each}` shows (for example `rows = rows.swap(0, 2)`) is such a handler: it reports its edit with `Ctx.edit!`. An `expect` cannot call `fire_on_with!`, because it is an effect. Run it in a program, as `tests/native/edit_writes.roc` does.

A deploy spec checks the server's raw response and the hydrated page (shortened from `examples/ssr/specs/ssr_items.scm`):

```scheme
(test "ssr: the request gives the model"
  (setup
    (page "/items/3?name=Ada")
    (hosts web))
  (steps
    (expect-status "/items/3?name=Ada" 200)
    (expect-header "/items/3?name=Ada" content-type "text/html; charset=utf-8")
    (expect-body-has "/items/3?name=Ada" "<h1 id=\"hello\" title=\"Ada\">Hello, Ada!</h1>")
    (expect-adopted)
    (expect-count (css "#items li") 3)
    (click (css "#inc"))
    (click (css "#inc"))
    (expect-text (css "#count") "2")))
```

`scripts/e2e-deploy.sh` runs a spec named `NAME_check.scm` on the check flavor only, `NAME_release.scm` on the release flavor only, and the others on each flavor. `expect-hydrated` (the server's nodes, one by one) needs the check flavor's test hook; `expect-adopted` works on a release page. The format and every step: [docs/BOINK_SPECS.md](BOINK_SPECS.md).

## Derived values

A value that follows from the model (the number of open todos, a total, a label) is a function in the `<script>` of the template. The template calls it in a hole, and boink reads what the function reads, so the hole runs again only after a write of a field that the function reads.

```
<script lang="roc">
Todo : { id : U64, title : Str, done : Bool }

Model : { todos : List(Todo), draft : Str }

left : Model -> U64
left = |m| m.todos.keep_if(|t| !t.done).len()

expect left({ todos: [{ id: 1, title: "a", done: Bool.False }, { id: 2, title: "b", done: Bool.True }], draft: "" }) == 1
</script>

<p>{left(model)} left</p>
```

| Step | What to do |
|---|---|
| Write the function | A top-level definition of the `<script>` with a type annotation: `left : Model -> U64`. It takes the model, or a field (`left : List(Todo) -> U64`, called as `{left(todos)}`) |
| Test it | An `expect` beside it in the `<script>`: `roc test` runs it on a plain value, with no view and no host |
| Call it | `{left(model)}` in a text, an attribute, a key or an `{#each}` source. Pass the field when the function needs only that field, so the hole reads only that field |
| Read the result | `boink explain` lists the function and what it reads for each parameter. A call that boink cannot follow reads the whole model: `explain` gives the reason |

The function is called by each hole that uses it, and again only when a field it reads changes. There is no cache.

A function of the template's own `<script module>` is called in the same way, and boink reads what it reads:

```
<script module lang="roc">
left : Model -> U64
left = |m| m.todos.keep_if(|t| !t.done).len()
</script>

<p>{left(model)} left</p>
```

boink emits the call as `TodoMvc.left(model)` (the module name of `TodoMvc.boink`), because in Roc the items of `<script module>` are in the module's type block. `{TodoMvc.left(model)}` also works.

| Where the function is | Write | The hole reads |
|---|---|---|
| `<script>` or the own `<script module>` | `{left(model)}` | what `left` reads (`todos.done`) |
| A plain `.roc` module | `{Todos.left(todos)}`: pass the field | `todos` |
| A plain `.roc` module | `{Todos.left(model)}` | everything: boink does not read other modules, so the hole runs on every change |

A function is called in the hole: `{left(model)}`. `{left}` alone is the error FUNCTION HOLE. In an editor, the hover of the function's name shows what it reads (`m` reads `todos.done`). `{#each shown(model) as t}` is an EACH SOURCE error: filter the list, `{#each todos.keep_if(|t| visible(model, t)) as t (t.id)}`.

`{@const}` is not for a value of the whole template. It names a value inside a block (`{#if}`, `{#each}`, `{#await}` part, `{#key}`, `{#snippet}`, `{:case}` body, the content of a component use), for the rest of that block. At the root, or in an element outside a block, `{@const}` is the error CONST PLACE, which points to a script function.

## Hosting

For the servers of recipes 2 and 3.

| Item | Note |
|---|---|
| `HOST`, `PORT` | The example servers listen on `HOST` (default `127.0.0.1`) and `PORT` (default `8080`). In a container use `HOST=0.0.0.0` |
| `BOINK_WWW` | The directory of the static files (`runtime.js`, `boot.js`, `app.wasm`; recipe 2 also `index.html`) |
| The binary | `roc build` of a basic-webserver app on Linux gives a static-pie musl binary: it needs no libc on the target. A minimal image is that binary plus the `www/` directory on a `scratch` or distroless base. Other targets: `x64musl`, `arm64musl`, `x64mac`, `arm64mac`, `x64win` (`roc build --target=...`) |
| TLS | Terminate TLS (and HTTP/2 to the browser) at a reverse proxy or load balancer in front of the server |
| Shutdown | SIGTERM starts a graceful drain: the server stops taking connections and finishes the requests in flight (up to 30 s by default; `Server.with_graceful_shutdown` changes it). A second signal forces the exit |
| Compression | The host compresses the static files it serves (Brotli, Zstandard or gzip, by `Accept-Encoding`) |
| Versions | A basic-webserver release is built for one Roc nightly. The servers' headers name basic-webserver 0.22.0, which is built for the nightly in `.roc-version`. When `.roc-version` moves, the platform URL in `examples/*/server/main.roc` must move to a basic-webserver release for that nightly; until then `scripts/e2e-deploy.sh` prints a warning and skips |

An example image (not run in this repo; build the server first with `scripts/ssr.sh build release`):

```dockerfile
FROM scratch
COPY build/ssr/server /server
COPY build/ssr/release/www /www
ENV HOST=0.0.0.0 PORT=8080 BOINK_WWW=/www GREETS_DB=/data/greets.db
VOLUME /data
EXPOSE 8080
ENTRYPOINT ["/server"]
```

(`GREETS_DB` is the example's own SQLite file for its `/api/greet` count; an app without it needs no volume.)

## Plugins

A plugin turns a file of another format into a template, or makes a module that has no file. This recipe writes a Roc plugin, then an Exe plugin, and adds them to an app. Rules: [TEMPLATES_DESIGN.md](TEMPLATES_DESIGN.md) 5.9a. `Build.roc` and each plugin package can name the plugin platform and the `BoinkPlugin` package by their release URLs (`roc-boink-plugin` and `roc-boink-plugin-api` in the release's `urls.txt`) in place of the paths below.

### A Roc plugin

A Roc plugin is a package with one type module. Its `plugin` value is a `Plugin(opts, st)` record (`packages/plugin/BoinkPlugin.roc`). `configure` checks the options and names the extensions the plugin claims; `transform` gives the template text and a map from that text to the file, one `Run` per copied piece. The complete example is `examples/plugin_tpl/plugins/upper/Upper.roc`:

```roc
import plugin.BoinkPlugin exposing [Config, Diag, Env, Input, Output, Plugin, Run]

Upper :: [].{
	Options : { prefix : Str, strict : Bool }

	plugin : Plugin(Options, Options)
	plugin = { name: "upper", version: "0.1.0", configure: configure, transform: transform }
}

configure : Upper.Options, Env -> Try((Config, Upper.Options), Str)
configure = |opts, _env|
	if opts.prefix == "" Err("`prefix` is empty.") else Ok(({ claims: [".up"], virtual: [] }, opts))
```

| Rule | Why |
|---|---|
| Give a `version` | A plugin with no version is never cached. Change the version, or the code, when the output changes |
| Give the same output for the same input | The cache and dev mode depend on it. `boink build --verify-plugins` checks it |
| Copy text in runs (`Run`: output line and column, source line and column, length) | boink's messages and roc's errors in a hole then point at the line of the plugin's file |
| Name the other files you read in `deps` | boink gives their bytes in `Input.deps` next time, and a change of one runs the plugin again (and in `boink dev`, a markup swap when the code is the same) |
| Return `Err([{ line, col, title, text }])` for an error in the file | boink tells it at that place of the file |
| A module with no file: list it in `virtual` and give `load` | boink calls `load` with the name and compiles the text as `<Name>.boink`. `update` gets the changed files and names the modules to make again. An Exe plugin whose `load` reads files names them in `deps`: a change of one loads the module again, and in `boink dev` it is a markup swap when the code is the same |

### An Exe plugin

An Exe plugin is any program. It reads one JSON object per line on stdin and writes one reply line to stdout for each: `configure` (with the options as a JSON object), `transform`, `load`, `update` and `finish`. The message forms are in TEMPLATES_DESIGN.md 5.9a; a complete plugin in POSIX shell and awk is `tests/plugin/exe/banner`. It runs in `.boink/<app>/` with only `PATH` and `BOINK_*` set, and has 10 s to answer each request.

### The app

```roc
plugins : List(Use)
plugins = [
	BoinkPlugin.use(Upper.plugin, { prefix: "made by upper", strict: Bool.True }),
	Exe({ name: "banner", path: "tools/banner", sha256: "", options: [Str("banner", "hello")] }),
]
```

Then run `boink plugin pin app.roc` to write the `sha256` of `tools/banner`, and run it again after each change of that file: boink does not run an Exe plugin whose file changed. `boink build app.roc` and `boink dev app.roc` then work as for an app with `.boink` files. In the editor, `boink lsp` shows the plugin's errors and boink's errors in a claimed file (`Post.md`) as you type, and roc's errors on save, at the lines of that file. Hover and go to definition work in a hole of that file, at its lines. `boink explain --app=app.roc Post.md` shows what each hole of the file reads and each handler writes, at its line in `Post.md`.

### With roc-blueprint

A project can use [roc-blueprint](https://github.com/lukewilliamboswell/roc-blueprint) and boink together. The two files do different jobs, and boink never reads `Blueprint.roc`:

| File | Owns |
|---|---|
| `Blueprint.roc` | Tools (roc, boink), environments and tasks, for example `Task("build", [Use("dev"), Run(["boink", "build", "app.roc"])])` |
| `Build.roc` | The template plugins of one app, read by `boink` when the task runs |

## Markdown pages

The markdown plugin (`plugins/markdown`) makes each `.md` file of an app a component. The complete example is `examples/docs_md`: three pages and a template that shows them. Rules: [GUIDE.md](GUIDE.md#the-markdown-plugin).

### The plugin

`Build.roc`, next to `app.roc`:

```roc
app [plugins] {
	md: "../../plugins/markdown/main.roc",
	pf: platform "../../platforms/plugin/main.roc",
	plugin: "../../packages/plugin/main.roc",
}

import plugin.BoinkPlugin exposing [Use]
import md.Markdown

plugins : List(Use)
plugins = [BoinkPlugin.use(Markdown.plugin, { holes: Bool.True })]
```

### A page

`Intro.md` is the module `Intro`. The front matter becomes `Intro.meta`:

```markdown
---
title: Introduction
tags: [docs, markdown]
---

# Markdown pages

The *markdown plugin* gives boink this page. A brace in the text is `\{`.
```

A page with no `<script lang="roc">` is a component with no props. Use it in a template as `<Intro />`, and read its front matter as `Intro.meta.title`.

### A page with state

Give the page an instance script with `component` and its `Binds`. Holes and block lines then work as in a `.boink` file:

```markdown
<script lang="roc" component>
Binds : { count : U64 }
</script>

The count is {count}.

<button id="add" onclick={|_| count = count + 1}>Add one</button>

{#if count > 2}
You clicked *more than two* times.
{/if}
```

The parent gives the prop: `<Counter bind:count={count} />`.

### Tables, ids and code

| Write | Gives |
|---|---|
| A table: a header row, a row such as `\|:--\|:-:\|--:\|`, then rows | `<table>`, each column aligned left, center or right; `\|` is a pipe in a cell, and a hole may be in a cell |
| `## Forms` | `<h2 id="forms">`; a second `## Forms` gets `forms-1` |
| `# Guide {#guide}` | `<h1 id="guide">`; a link `[the guide](#guide)` goes to it |
| A fenced code block with `roc` after the fence | `<pre><code class="language-roc">`, with no highlight. Braces in code are text, not holes |

### Errors

boink tells each error at the `.md` file: `Intro.md:3:8` for a front matter value that is not in the subset (FRONT MATTER), the place of a `{` with no `}` (UNCLOSED HOLE), and boink's and roc's errors in a hole at its line and column. In `boink dev`, a change of prose is a markup swap with no build; a change of a hole is a build.

## Outside this repo

The release bundles ([Release bundles](DEVELOPING.md#release-bundles-and-using-them)) are `roc-boink-core`, `roc-boink-html`, `roc-boink-html-widgets` (the components, alias `ui`) and the web platform `roc-boink-web`, one URL for hand-written and template apps: `roc build` makes the production build, and `boink check`, `boink build --check` and `boink dev` build the same app on the check platform (check host and render law) and the dev platform that the bundle holds. With them:

| What | How |
|---|---|
| A hand-written web app (no `.boink` files) | The app header names the bundle URLs (`header.roc`) in place of the relative paths; build it with `roc build --target=wasm32 ...` as [DEVELOPING.md](DEVELOPING.md#release-bundles-and-using-them) shows; host it as in recipe 1 or recipe 2, with `roc-boink-runtime.js` from the release |
| A template app | The same header; `boink build` with the same options as `roc build`. The app gives `ops` in `main = App.{ init!, view, ops }` ([DEVELOPING.md](DEVELOPING.md#release-bundles-and-using-them)); `.boink/` in `.gitignore` |
| The server of recipe 2 | `examples/spa/server/main.roc` imports only basic-webserver and `http`, so it builds as it is outside the repo |
| SSR with hydration, recipe 3 | The client's platform is `roc-boink-web`, the server's is basic-webserver. Client, server and the package of the page name the same `roc-boink-core` and `roc-boink-html` URLs; `boink build` builds the client and the server (each with the page module in its own copy, `.boink/<app>/pkg/site/`) |
