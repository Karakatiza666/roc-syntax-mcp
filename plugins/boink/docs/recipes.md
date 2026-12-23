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
| [2. SPA served by basic-webserver](#2-spa-served-by-basic-webserver) | the browser (wasm) | a basic-webserver app: the site of `boink build`, deep links, 404s, a CSP | web, core, html; basic-webserver |
| [3. SSR with hydration](#3-ssr-with-hydration) | the server (native Roc), per request; the browser adopts the nodes | a basic-webserver app that imports the app's generated `Route` and `Routes` | a routed app on core and html; a web client (`boink build`); a basic-webserver server: statuses, redirects, titles |
| [4. Build-time prerender](#4-build-time-prerender-the-hydration-test) | the build (Node and the app's wasm) | `serve.mjs` | the test of hydration, not a deployment |
| [5. Desktop on Blitz](#5-desktop-on-blitz) | a native window | none | blitz, core, html |
| [6. Desktop on DVUI](#6-desktop-on-dvui) | a native window (GPU) | none | dvui, core, dvui vocabulary |
| [7. macOS](#7-macos) | a native window (AppKit) | none | macos, core, macos vocabulary |
| [8. Tests: TestHost and specs](#8-tests-testhost-and-specs) | none (a model) | none, or a test server | core; the spec runners |

Hosting a server of recipe 2 or 3: [Hosting](#hosting). Putting a site on a static host: [Deploy a site](#deploy-a-site). One file: [One HTML file](#one-html-file). Using the release bundles instead of this checkout: [Outside this repo](#outside-this-repo).

## 1. SPA on the web platform

The page mounts the app from its templates in the browser. Nothing is rendered before the wasm runs.

### While you develop

```sh
tools/zig/zig build host boink                     # the web hosts and the boink tool
tools/zig/zig build web-apps                       # every app in examples/ into build/speed/
node platforms/web/www/serve.mjs 8788 speed        # http://localhost:8788/counter/, /todomvc_tpl/, ...
zig-out/bin/boink dev examples/todomvc_tpl/app.roc # build, serve on :8788, rebuild and reload on each save
```

`serve.mjs` serves each example under its own prefix: `examples/<app>/www/test-page.html`, else `examples/<app>/www/index.html` (or `platforms/web/www/index.html`), `runtime.js` and `build/<opt>/<app>.wasm`. The default page mounts with `check: true` (the render law after each update; add `?nocheck` to the URL to turn it off). It is a development server: `cache-control: no-store`, no compression, and test routes for the examples (`/quote`, `/slow`, `/search`, `/signup`).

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
- `|stop` makes the handler the last one the event reaches on its way up (the DOM's `stopPropagation`): a handler for the same event on an element around it does not run. The handlers of the element itself for that event all run (a `bind:value` and an `oninput|stop` on one field): a `bind:` and a handler of the same event on one element are one act, the bind's write first (whichever is written first), so the handler reads the value the bind just wrote (`bind:value={draft} oninput={|_| seen = draft}`). Subscriptions (`<boink:window>`, `Html.keyboard`) still get the event.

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

### Tailwind classes

Tailwind finds a class by scanning the text of the source files. It does not run the template. The class names must be whole words in the text of the `.boink` files, and the scan must include those files:

```css
@import "tailwindcss";
@source "../routes/**/*.boink";
```

The path is relative to the CSS file. List each folder that holds `.boink` files.

| Form | Tailwind finds it | Why |
|---|---|---|
| `class="p-4 text-sm"` | yes | Whole class names in the text |
| `class={"p-4 ${if open "bg-sky-500" else "bg-sky-100"}"}` | yes | Each class name is whole, and the value is one expression |
| `class="p-4 {if open "bg-sky-500" else "bg-sky-100"}"` | yes | Whole names. With a `class:` directive on the same element it is the error CLASS: write the form above |
| `class:bg-sky-500={open}` | no | The scanner reads `class:bg-sky-500` as one word, not as `bg-sky-500` |
| `class={"bg-${color}-500"}` | no | The class name is built at run time, so no whole name is in the text |
| `class:md:hover:bg-sky-500/10={open}` | n/a | The error ATTRIBUTE NAME: an attribute name has no `/` |

Rules:

- Write complete class names, also in a `{if ...}`: `"bg-sky-500"`, not `"bg-" ++ color`.
- For a condition, use the one expression form `class={"p-4 ${if cond "x" else "y"}"}`. It can sit next to `class:name={cond}` directives for classes that Tailwind does not need to find (your own CSS).
- A class with a `/`, a variant (`md:hover:`) or an arbitrary value (`w-[10px]`) goes in the expression form, as it cannot be a directive name.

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

`boink build` of a web app, with no `--output`, writes a site: a directory that any static file server can serve.

```sh
boink build app.roc                                # the site goes to dist/ (Web.site("dist"))
python3 -m http.server -d dist 8080                # or any static file server
```

```
dist/
  index.html, 404.html          the shell (the same bytes), for / and for a URL that has no file
  _boink/boot.js                the boot that boink writes: the one name that does not change
  _boink/runtime.3f9a1c07.js    the runtime, the wasm and the add-ons, with the first 8 hex digits
  _boink/app.8b21e0d4.wasm      of the SHA-256 of their content in the name
  _boink/router.c0ffee12.js     (the add-ons are in every site; a page loads one only when the app asks)
  about.html, about/index.html  one pair of shells for each static route of routes/
  ...                           www/ as it is, with its subdirectories
```

| Item | Rule |
|---|---|
| Flavor | The site holds the release flavor when the app header names the `roc-boink-web` URL. In this repository the path platform is the check flavor: `scripts/ssr.sh build release` shows the `--replace-dep` that picks the release file (`boink flavor --pick --platform=web --axes=release`). The release flavor has no render law and no debug exports; a template app runs the op list of its templates and has no static render |
| `roc` flags | `--target=wasm32 --wasm-stack-size=1048576 --opt=size`, unless you give them |
| `--output=app.wasm` | `boink build --output=app.wasm app.roc` writes the wasm only, as `roc build` does, for a script that makes its own page. `boink site --wasm=app.wasm app.roc` writes the site of a wasm that was built already |
| Shell | Your `www/index.html` when it exists (boink adds its tags before `</head>`; it needs one `id="app"` element and no script that loads the runtime or calls `mount`: WEB SHELL). Without it, boink's own shell: `<title>` is the app name, with a link for each top-level `www/*.css`. Every shell has a `<meta http-equiv="Content-Security-Policy">` (`script-src 'self' 'wasm-unsafe-eval'; object-src 'none'; base-uri 'none'`), unless your shell has its own |
| Boot | `_boink/boot.js` mounts the app with the flags (the URL less the base, a newline, and the history index; empty for an app with no routes), `check: false`, `storagePrefix: '<base>:'` and the `addons` option. A server-rendered page has an `id="boink-flags"` element: its text is the flags and the boot hydrates ([recipe 3](#3-ssr-with-hydration)) |
| Base | `Web.site("dist").base("/docs")` in `Build.roc` ([GUIDE](GUIDE.md#what-a-web-build-writes)). An app with no `routes/` at base `/` has relative URLs, so its site works under any path. A routed app, or a base, has absolute URLs with the base, because one shell answers `/docs/posts/7` and `/docs/about` |
| Cache | `_boink/*` except `boot.js`: a year (`public, max-age=31536000, immutable` in the host config files; a server such as basic-webserver omits `immutable`) (the name changes with the content, so a deploy never mixes an old runtime with a new wasm). `boot.js` and the shells: `no-cache`. The host config files that boink writes have these rules ([Deploy a site](#deploy-a-site)) |
| MIME types | `.js` as `text/javascript` (the browser refuses a module script of another type), `.wasm` as `application/wasm` |
| Deep links | A static host answers only the files it has. A static route has a shell file. A URL of a route with a parameter, and an unknown URL, need the host's fallback: [Deploy a site](#deploy-a-site) has one row for each host. A server that you write answers `index.html` for them (recipe 2) |
| Storage | The storage prefix of a site is `<base>:` and does not change with a build, so a deploy keeps what the app stored |
| Embed | A page that is not yours can mount the app: `<div id="app"></div><script type="module" src="https://host/docs/_boink/boot.js"></script>`. It needs CORS on `_boink/` when the origin differs |
| `boink dev` | Serves the same shell and boot (names without a hash) under the base, with a history fallback, so a shell that works in development works when built |

A hand-written page of your own (no `boink build`) mounts with `mount({ wasm, root, flags, check: false, addons })`. `check: true` only with a build without `release` (the check build). `restarts` (default 3) and `onFatal` (default `console.error`): see [Traps and restarts](#traps-and-restarts). `addons` names the add-ons that the page can load, by the name that the runtime asks for:

```js
addons: { router: () => import('./router.js'), pointer: () => import('./pointer.js'), stream: () => import('./stream.js'), locks: () => import('./locks.js') }
```

A page that gives no add-on that the app needs gets the error `boink: the page gave no add-on "router" (mount option addons)`. `roc-boink-router.js`, `roc-boink-pointer.js`, `roc-boink-stream.js` and `roc-boink-locks.js` are the add-ons of a release, beside `roc-boink-runtime.js` ([DEVELOPING.md](DEVELOPING.md#release-bundles-and-using-them)).

| Add-on | The app needs it when it uses |
|---|---|
| `router` | the port `boink.nav` (`Router`, `routes/`, `<boink:leave>`) |
| `pointer` | a handler of `pointerdown`, `pointerup`, `pointermove`, `pointercancel` or `contextmenu`, or the modifiers `\|capture` and `\|lock` and the samples of a move ([Pointer input](#pointer-input)). `click`, `wheel` and `hover` work without it |
| `stream` | `Http.open!`, a request body that is a stream, upload progress ([HTTP on each platform](#http-on-each-platform)) |

## 2. SPA served by basic-webserver

Example: `examples/spa`. A routed web client (a counter that shows the path it was opened at) built by `boink build` into a site, and a [basic-webserver](https://github.com/roc-lang/basic-webserver) app that serves the site. No server render. The client has `routes/`, so its shell names `_boink/` by absolute URLs and a deep link such as `/a/b` loads.

```sh
scripts/spa.sh check                               # boink check and boink test of the client, roc check and roc test of the server
scripts/spa.sh build                               # build/spa/release/dist/ (the site) and build/spa/server
scripts/spa.sh serve release 8080                  # http://127.0.0.1:8080/ and http://127.0.0.1:8080/a/b
```

```
examples/spa/
  app.roc              the web app (Model, main = App.{ init!, view, ops })
  routes/              Layout.boink, Page.boink and the not-found page [...path]/Page.boink
  www/index.html       the shell: an empty #app (boink adds its tags and the boot)
  server/main.roc      the basic-webserver app
  specs/*.scm          the deploy specs (recipe 8)
```

`boink build` of the client writes `dist/` ([Release build](#release-build-any-static-host)). The server reads `dist/index.html` once at start and serves `dist/_boink/`. It does not know the hashed names: they are in the shell and in the boot.

| Request | Answer |
|---|---|
| `GET /_boink/boot.js` | The file from `BOINK_WWW` (default `dist`), served by the host without entering Roc, with its MIME type, a weak ETag, `cache-control: no-cache`, and Brotli, Zstandard or gzip when the browser asks |
| `GET /_boink/runtime.<hash>.js`, `app.<hash>.wasm`, `router.<hash>.js` | The same, with `cache-control: public, max-age=31536000` (a year: the name changes with the content) |
| `GET` of a path whose last segment has no `.` (`/`, `/a/b`, `/v1.2/x`) | `dist/index.html` with 200, `Content-Type: text/html; charset=utf-8` and the CSP of recipe 3. So a reload of a deep link mounts the app |
| Any other path (`/nope.js`, `/a/app.wasm`) | 404 |
| A method other than `GET` or `HEAD` | 405 with `Allow: GET, HEAD` |

The rule's limit: a deep link whose last segment has a dot (`/users/a.b`) is a 404; change `route` in `server/main.roc` if your paths have dots. The files in `www/` (an image, a stylesheet) are in `dist/` but not under `_boink/`: add a `Server.static_mount` for them. basic-webserver cannot add the `immutable` token to `cache-control`; a browser still keeps the file for the year.

## 3. SSR with hydration

Example: `examples/ssr`. The server renders each page from the request, and the browser adopts the server's nodes instead of making new ones (hydration). The app is a routed app (`routes/`): the same generated `Route` and `Routes` modules run in the web client and in the basic-webserver server. `boink build` of the client writes the site ([Release build](#release-build-any-static-host)); the server splices each render into the site's `index.html`.

```
examples/ssr/
  app.roc            web client: init! = |flags, ctx| Routes.init!(flags, ctx); view, ops
  server.roc         basic-webserver app: request -> status -> flags -> model -> Html.render -> page
  Shell.roc          the page around the render: the title, the flags element, the CSP
  Percent.roc        percent-decoding of the path and query (the same on both sides)
  routes/            Layout.boink (header, counter, {#await}), Page.boink, items/[n=U64]/, greet/,
                     login/, account/ (guarded), [...path]/ (the not-found page)
  client/check-hook.js  the test hook of the check flavor (added to dist/ by the script)
  specs/*.scm        the deploy specs (recipe 8)
```

### Build and run

```sh
scripts/ssr.sh check                               # boink check and boink test of client and server
scripts/ssr.sh build release                       # build/ssr/release/dist/ (the site) and build/ssr/server
scripts/ssr.sh build check                         # build/ssr/check/dist/ (check host, render law, test hook)
scripts/ssr.sh serve release 8080                  # http://127.0.0.1:8080/items/3?name=Ada
curl -s 'http://127.0.0.1:8080/items/3?name=Ada'   # the server's page, as the browser gets it
```

`scripts/ssr.sh build release` and `scripts/ssr.sh serve release 8080` do these steps:

```sh
tools/zig/zig build host boink
boink build --opt=size --no-cache examples/ssr/app.roc --replace-dep ./platforms/web/main.roc ./platforms/web/<release file>   # examples/ssr/dist/
cp -r examples/ssr/dist build/ssr/release/dist
boink build --opt=speed --output=build/ssr/server examples/ssr/server.roc
BOINK_WWW=build/ssr/release/dist PORT=8080 build/ssr/server
```

One server binary serves either flavor: `BOINK_WWW` (default `dist`) names the site it serves. The server reads `dist/index.html` at start (it must have a `<title>` and an empty `<div id="app"></div>`: `Shell.fits`) and serves `dist/_boink/` at `/_boink/*`: the hashed files for a year, `boot.js` with revalidation. The server never knows the hashed names; they are in the shell. The router add-on (`_boink/router.<hash>.js`) is in the site, and the boot loads it, so the page needs no `addons` of its own. The check flavor adds `client/check-hook.js` and `check-repairs.js` to `_boink/` and a script tag for the hook before the boot. `.boink/` in `.gitignore` keeps the copies out of git.

### Per request

```roc
reply_for = |shell, raw_path, raw_query| {
	url = if (raw_query == "") raw_path else "${raw_path}?${raw_query}"
	trimmed = trim_slashes(raw_path)
	if trimmed != raw_path {
		return Ok(Moved(308, if (raw_query == "") trimmed else "${trimmed}?${raw_query}"))
	}
	flags = Shell.check_size("${url}\n0\n${motd}")?
	model = Routes.start(flags)
	match Routes.verdict(model) {
		Redirect(r) => Ok(Moved(302, Route.href(r)))
		Show => {
			status = match Route.parse(url) { Path(_) => 404, _ => 200 }
			Ok(Page(status, Shell.page(shell, Html.render(Routes.view, model), Html.title_of(Routes.view, model), flags)))
		}
	}
}
```

1. The flags are one string of three lines: the URL (the raw path and the raw query, percent-encoded as in the request line), the history index (0 for a new page) and the note, which is the data the server adds for this request. `Routes.start(flags)` makes the model of that exact string, as the browser makes it from the same string.
2. A guard may refuse the page: `Routes.verdict(model)` is `Redirect(route)` and the answer is a 302 to `Route.href(route)`. The body of a refused page is never rendered.
3. `Html.render(Routes.view, model)` is the body, with the hydration markers. `Html.title_of(Routes.view, model)` is the title that the browser would show (the last `<boink:title>` that the render shows).
4. `Shell.page(shell, body, title, flags)` makes the page from `dist/index.html`:

```html
<!DOCTYPE html>
<html lang="en"><head>...<title>TITLE, escaped</title>
<link rel="modulepreload" href="/_boink/runtime.3f9a1c07.js">
<script type="module" src="/_boink/boot.js"></script>
</head><body><script type="application/json" id="boink-flags">"FLAGS as a JSON string literal"</script>
<div id="app">BODY</div></body></html>
```

The boot of `boink build` reads the flags element with `JSON.parse` and calls `mount({ ..., flags, hydrate: true })`. The client's `init!` builds its model from the same string with the same pure functions, so its first update matches the server's nodes and the runtime adopts them (`app.hydration.hydrated` is `true`). Where the server's nodes differ from the view's, the runtime repairs only what differs and adopts the rest ([Hydration](#hydration)); only when nothing can be adopted does it clear `#app` and mount from the templates (`app.hydration.hydrated` is `false`, `app.hydration.error` says why): a bug costs a repair, not a broken page.

**Why the server builds its model from the string it embeds.** If the server made its model from the request directly, a field the encoding drops or changes would give the server one model and the browser another, and the page would not hydrate. `Routes.start(flags)` on the string that goes into the page makes the two models equal by construction: the same pure function on the same input.

### Statuses

A static host cannot know whether `/items/x` is a page. The server can, because it runs the router.

| Request | Answer |
|---|---|
| A path with a trailing slash (`/items/3/`) | 308 to the path without it, with the query kept. The router never writes a trailing slash |
| A URL for which `Routes.verdict` is `Redirect(r)` (`/account`, logged out) | 302, `Location: Route.href(r)` (`/login`) |
| A URL that only the catch-all page `[...path]` matches (`Route.parse` gives `Path(_)`) | 404, with the not-found page rendered |
| Any other URL | 200 |
| `GET /api/greet?name=N` | The example's API for `{#await}`: 200, 400 for a name over 40 bytes |
| Flags over 64 KiB | 500 and a log line |
| A method other than `GET` or `HEAD` | 405 with `Allow: GET, HEAD` |

The title is the page's: a page with `<boink:title>Items {n}</boink:title>` gives `<title>Items 3</title>` in the server's page. `Shell.with_title` escapes it (`&`, `<`, `>`), because it can hold what the request gave. The router in the browser then keeps the title of the page that is shown.

### The flags

| Rule | Why |
|---|---|
| The flags are one `Str` (the web platform's `init! : Str, Ctx(Model) => Model`): the URL, a newline, the history index, a newline, then the app's own text (the example: a note from the server). `Routes.start` reads the first two lines | Both sides decode the same way. A routed app needs only the first two lines; a missing note is `""` |
| The app's own part has a codec of its own. A line codec costs no parser in the client's wasm; JSON flags (`Encoding.Json`) only when the app already compiles a Roc JSON decoder into the client (then they cost about 0 B more; a JSON decoder alone adds about 31 KB to a release wasm) | Size |
| The flags element is a JSON string literal of the flags in which every `<` becomes the six characters `\u003c` (backslash, u, 0, 0, 3, c). See the code below | Inside a `<script>` element only `</script` and `<!--` are dangerous; with no `<` neither can occur. `JSON.parse` gives the exact string back. The example's note always holds `</script><!--`, so the escape is always used |
| Cap the encoded flags. The example: 64 KiB, over it 500 and a log line. The host caps the request head at 32 KiB, so only data the server adds can pass the cap: bound that data | The data is sent twice, in the flags and in the HTML |
| The same `core` path or URL in the app and the server | One nominal `View` type |

The escape, from `examples/ssr/Shell.roc`:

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
| `Router.push!`, `Router.replace!`, `Router.load!` | The host of `boink.nav` takes only URLs of the page's own origin for `push!` and `replace!` (another origin is a full load), and refuses a `javascript:` URL in any of the three by the same rule as URL attributes: nothing happens |
| `style:` values (`Html.style_of`) | One property. A value that would end its declaration, or reach past it, is left out with its property, by `Html.render` and on every host: a `;` or a `{` outside brackets, a `!` (so `!important`: write it in a stylesheet), a bracket with no partner, a string, comment or `url(` with no end, a function whose name ends in `url` (`xurl(...)`). So `red;` (a `;` at the end), `red !important` and `url(a\20 b)` (an escape that a space ends; write `url("a b")`) are left out too. The check build prints `boink: refused the style declaration` in the console. A `url(...)` in the property's own value (`background-image`) still makes a request |
| A whole `style` attribute (`style={v}`, `Html.attr_of("style", ...)`), the text of a `style` element | Allowed, as CSS: it can cover the page and request any URL. Never from request data; use `style:` for one property |
| The shell (`<title>`, anything outside `Html.render`) | The shell's own: escape it yourself |
| The flags element | `script_json` above. It is before `#app`: `getElementById` gives the first element with an id, so an element of the view with `id="boink-flags"` does not take its place |
| `id` and `name` from request data | An element's `id` or `name` can take the place of one that page scripts look up, or of a property of its form. Put a prefix before it (`user-` and the value) |
| The value form `{@render e}` (GUIDE, "A view built from data") | The same rules as every view here. Its handlers are left out. Tag and attribute names from data come from a list of the app's own |

### CSP

The example sends `Content-Security-Policy: script-src 'self' 'wasm-unsafe-eval'; object-src 'none'; base-uri 'none'` with every page. `'wasm-unsafe-eval'` lets the browser compile `app.wasm`. The page has no inline script: the boot is the file `_boink/boot.js` that `boink build` writes (the test hook is a file too, in the check flavor only), and the flags element is a JSON data block, which the browser does not run. `Shell.csp` has the policy; a CSP header should match the meta tag that the shell has (a meta tag cannot carry `frame-ancestors` or `sandbox`).

A routed app has one inline style attribute: its router root is `<div style="display: contents">`, so that the root layout's element is a child of `#app` for the app's CSS. A policy with no `style-src`, or with `style-src 'unsafe-inline'`, needs nothing. A policy with a strict `style-src` (or `default-src 'self'`) blocks an inline style attribute: add the hash of its value to the directive of the table:

| Directive | Value |
|---|---|
| `style-src-attr` | `'unsafe-hashes' 'sha256-tcbDxjMo+xKqM21aCGYbs/QAJqB7yUXC06oPWDapBgc='` |

The hash is the SHA-256 of the text `display: contents` (the value of the attribute, with no quotes), in base64. A test of boink (`zig/boink`, `zig build test`) compares this hash with the attribute that the route scan writes, so a change of the attribute fails the test until this line has the new hash.

### `{#await}` in a hydrated page

`examples/ssr/routes/Layout.boink` has an `{#await}` on `/greet` whose task GETs `/api/greet` on the same server.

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
| Routing | The server runs `Routes.start` on the flags (the URL, the history index, a note) and picks the status ([Statuses](#statuses)); the router in the browser reads the same flags |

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

A desktop app has no ports either: `ctx.port_send!` (and so every `Router` command) does nothing on Blitz. The first call, in a run of the app, is one line on standard error, `[host] ignored port_send!: Blitz has no ports (docs/RECIPES.md, "Desktop on Blitz")`; later calls are silent. An app that also runs on the web can leave the calls in. On Blitz, keep the place in the model (above), and call the OS through `pf.Desktop`, `pf.File` and `pf.Process` where the web has a port.

A template (`.boink`) of a Blitz app cannot name a port at all. boink reads the platform line of the app, and for `platforms/blitz` it gives the error SUBSCRIPTION at `<boink:port>` when it compiles the template, with the reason (no ports). The same template compiles for the web. To run one template on both, put the tag in a component that only the web app uses, or leave them out and call the OS through `pf.Desktop`, `pf.File` and `pf.Process` on Blitz.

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

A function is called in the hole: `{left(model)}`. `{left}` alone is the error FUNCTION HOLE. In an editor, the hover of the function's name shows what it reads (`m` reads `todos.done`). `{#each shown(model) as t (t.id)}` iterates the list the function makes: its items are read-only (`EACH WRITE` on a write), so to keep the items writable filter the list, `{#each todos.keep_if(|t| visible(model, t)) as t (t.id)}`.

`{@const}` is not for a value of the whole template. It names a value inside a block (`{#if}`, `{#each}`, `{#await}` part, `{#key}`, `{#snippet}`, `{:case}` body, the content of a component use), for the rest of that block. At the root, or in an element outside a block, `{@const}` is the error CONST PLACE, which points to a script function.

## A sorted view of a Dict

An `{#each}` over a `Dict` shows the pairs in the order of the `Dict`: the order of the inserts, until a `remove` moves the last pair into the freed place. To show another order, write a function of the `<script>` that makes a sorted `List` of the pairs, and give its result to the `{#each}`.

```
<script lang="roc">
User : { name : Str, age : U64 }

Model : { users : Dict(U64, User), picked : U64 }

oldest_first : Dict(U64, User) -> List((U64, User))
oldest_first = |users| List.from_iter(users.iter()).sort_by_reversed(|(_, u)| u.age)

expect oldest_first(Dict.empty().insert(1, { name: "ann", age: 25 }).insert(2, { name: "bo", age: 31 })).map(|(k, _)| k) == [2, 1]
</script>

<main>
	<button onclick={|_| users = users.insert(3, { name: "cy", age: 40 })}>Add</button>
	<ol>
		{#each oldest_first(users) as (id, u), i (id)}
			<li class:picked={picked == id} onclick={|_| picked = id}>
				{i + 1}. {u.name} ({u.age})
				<button onclick={|_| users = users.remove(id)}>Remove</button>
			</li>
		{:else}
			<li>No users</li>
		{/each}
	</ol>
</main>
```

| Step | What to do |
|---|---|
| Write the function | A top-level definition of the `<script>` with a type annotation. It takes the field (`users`), so the `{#each}` reads only that field. `List.from_iter(users.iter())` makes the list of `(key, value)` pairs; `sort_by` and `sort_by_reversed` take a function from a pair to the value to sort by. Equal values keep their order |
| Test it | An `expect` beside it: `roc test` runs it on a plain value |
| Show it | `{#each oldest_first(users) as (id, u), i (id)}`. The pattern `(id, u)` names the key and the value. The key is `(id)`. `i` is the position in the sorted list |
| Write the container | The items are read-only. A write to `u` or to `id` is the error `EACH WRITE`, which gives the fix: `users = users.insert(id, { ..u, age: 41 })`, `users = users.remove(id)`. A handler may write other fields (`picked = id`) |
| Check it | `boink explain` shows `keys {#each oldest_first(users) ...} reads users (iterated: the items are read-only)` |

On the web, Blitz, macOS and Android, the function runs once for each refresh that reaches `users`, and every item reads its value from that list. A write of another field (`picked`) does not run it. The sort costs O(n log n) for each write of `users`: for a list of thousands of items, keep the list sorted in the model (a `List` field) and write the edits of the list.

## Number a filtered list

`{#each todos.keep_if(f) as t (t.id)}` shows the kept items and keeps them writable, but the index `i` is not allowed there: its place in the environment is the index in `todos`, not in the shown list (the error `EACH` says so). To show the number of each kept item (1, 2, 3, with no gap), iterate the filtered list: `.iter()` makes it a source with an index.

```
<script lang="roc">
Todo : { id : U64, title : Str, done : Bool }

Model : { todos : List(Todo) }
</script>

<ol>
	{#each todos.keep_if(|t| !t.done).iter() as t, i (t.id)}
		<li>{i + 1}. {t.title}</li>
	{/each}
</ol>
```

| Step | What to do |
|---|---|
| Write the source | `todos.keep_if(|t| !t.done).iter()`: the filtered list, then `.iter()`. `i` is the position in the filtered list, as `.iter().with_index()` gives it |
| Know the limit | The items are read-only (`t.done = ...` is `EACH WRITE`). To change an item from the list, write the list: `todos = todos.map(|x| if x.id == t.id { ..x, done: Bool.True } else x)` |
| Keep the items writable | Drop the index: `{#each todos.keep_if(|t| !t.done) as t (t.id)}` takes `t.done = ...`, `bind:` and `drop(t)`, and shows no number |

## Update some rows of a long list

A handler that writes a list as a whole (`rows = f(rows)`, `model = update(model)`) refreshes every item of the `{#each}` that shows it, and reads the keys of the whole list. To change some rows of a long list, write a map or a filter, so the host refreshes only the changed rows.

```
<script lang="roc">
Row : { id : U64, label : Str, done : Bool }

Model : { rows : List(Row), picked : U64 }
</script>

<button onclick={|_| rows = rows.map(|r| if r.id == picked { ..r, label: "${r.label} !" } else r)}>Mark</button>
<button onclick={|_| rows = rows.map_with_index(|r, i| if i % 10 == 0 { ..r, done: Bool.True } else r)}>Every 10th</button>
<button onclick={|_| rows = rows.keep_if(|r| !r.done)}>Remove done</button>
{#each rows as r (r.id)}
	<p class:done={r.done}>{r.label}</p>
{/each}
```

| Step | What to do |
|---|---|
| Write the statement | `rows = rows.map(f)`, `rows = rows.map_with_index(f)`, `rows = rows.keep_if(p)` or `rows = rows.drop_if(p)` in a handler at the root of the template. `rows` is a model field that an `{#each}` shows, and `f` and `p` do not read `rows` |
| Return the item itself for the rows that stay | `if cond { ..r, label: ... } else r`. The host compares the old and the new item field by field (the fields that the template reads), so a row that `f` returns unchanged costs a compare and no hole call |
| Do not change the key | A change of the field in `(r.id)` makes the host read the keys of the whole list again (correct, not cheap) |
| Check it | `boink explain` shows `map rows  reports the changed items (patch), compares rows.id rows.label rows.done`. At a full write of the list it shows a note: `write rows = rows.map(...) to refresh only the changed items`. A map that boink cannot compare (an item with an opaque type) is a plain write, and `explain` gives the reason |

"Update every 10th row" of 1,000 rows (js-framework-benchmark, `examples/jsbench_tpl`) calls 100 holes with the statement, and 3,002 holes and 1,000 keys with `model = update_10th(model)`.

## Stored settings

A value that must survive a restart is a `Stored(a)`: a name, an area and a codec. Make the key once, with the codec for the whole app, and name only the key at each call.

```roc
Settings : { theme : [Light, Dark], size : U8 }

codec : Codec(Settings)
codec = Codec.msgpack({})

settings : Stored(Settings)
settings = Stored.local("prefs.settings", codec)
```

| Need | Write |
|---|---|
| Keep a model field in step with the store | `<boink:persist stored={settings} bind:value={prefs} onproblem={\|p\| banner = Stored.describe(p)} />` in a template; `View.persist(settings, lens, on_problem)` in a hand-written view |
| Read once, in a handler | `ctx.load!(settings, \|r\| \|m\| { ..m, prefs: r ?? m.prefs })` |
| Write once | `ctx.store!(settings, value, \|_\| \|m\| m)` (the reply says whether it was kept: `Err(Quota)` when the storage is full) |
| Remove one key, list the keys, clear the app's keys, ask for durable storage | `forget!`, `stored_keys!`, `clear_stored!`, `durable_storage!` |
| Until the tab closes | `Stored.session(name, codec)` |

What `persist` does: at mount it reads the key. A stored value replaces the model's, and a missing key keeps the model's value and writes nothing (the model's initial value is the one default). After each change of the value it stores the new value. When another tab or process changes the key, it puts that value in the model. A read or write error goes to `onproblem` as a `Stored.Problem` (`Removed`, `Missing`, `Invalid`, `Quota`, `Unencodable`, `Failed`); `Stored.describe` writes it as a sentence. It runs with replies only, so it needs no JSPI on the web.

| Codec | Stored as | Use it for |
|---|---|---|
| `Codec.text` | the text itself (the same bytes as a plain `localStorage` string) | a string value |
| `Codec.json({})` | JSON text | a value that another tool must read; a number above 2^53 may lose digits in another reader |
| `Codec.msgpack({})` | MessagePack bytes (base64 text in `localStorage`) | the default for a record: exact for every number, smaller than JSON |
| `Codec.bytes(media_type)` | the bytes | a blob |

A change of the stored type:

| Change | What to do |
|---|---|
| A field added, removed, or an unknown field present | Nothing, when the added field is optional (`?:`) or a `Try(_, [Missing])` |
| A rename, a new tag payload, a new meaning | `Codec.msgpack({}).or_older(old_codec, upgrade)`: when the new codec cannot read the bytes, the older one does and `upgrade` maps its value. The next store writes the new form |
| Bytes that decode as nothing | `load!` gives `Err(Invalid(reason))`; `persist` reports `Invalid` and keeps the model's value. The bytes stay until the next store |

A value has no version byte: a version is a new key name or an `or_older` chain. The prefix of the keys is per app (the mount option `storagePrefix`; `boink build` fixes it to `<base>:`), and one store per app on a desktop host, so two apps on one origin do not meet. Blitz and DVUI keep the values in one file; macOS keeps them in the app's defaults; Android keeps them in the file `storage.bin` under the app's files directory. On Android the `session` area is lost when Android ends a background process, and there is no storage sync between processes. A `Stored` with `Codec.msgpack` works on every host.

### Exclusive sections: a counter and a rename across tabs and processes

`io.exclusive!(name, body!)` runs `body!` while no other task, tab or process of the app holds the lock `name` (Web Locks on the web, a lock file under the data directory on a desktop host, the name inside the process on Android). It waits for the lock, runs `body!` with the same `Io`, and releases the lock when `body!` returns, with any result. A task canceled while it waits ends `Err(Canceled)`; a task that ends or is canceled while it holds gives the lock up. Taking the lock a task holds already is `Err(Failed("exclusive: already held by this task"))`: it would wait for itself. The body ends in `Try(a, [Canceled, Failed(Str), ..e])`: `?` on a call of the task, or `Ok`.

A counter that two tabs add to (a read and a write that no other tab comes between):

```roc
add_one! : Io(Model), Stored(U64) => Try({}, [Canceled, Failed(Str)])
add_one! = |io, count|
	io.exclusive!(
		"count",
		|held| {
			n = held.load!(count) ?? 0
			_ = held.store!(count, n + 1)
			Ok({})
		},
	)
```

A key that gets a new name moves its value under the lock, so a second tab that renames at the same time finds the old key gone and does nothing twice:

```roc
rename! : Io(Model), Stored(Settings), Stored(Settings) => Try({}, [Canceled, Failed(Str)])
rename! = |io, old, new|
	io.exclusive!(
		"rename-settings",
		|held| {
			match held.load!(old) {
				Ok(v) => {
					_ = held.store!(new, v)
					_ = held.forget!(old)
					Ok({})
				}
				Err(_) => Ok({})
			}
		},
	)
```

On the web the lock needs JSPI (every `io.*` call does), and a hand-written page passes the add-on `locks: () => import('./locks.js')` in the mount option `addons` (`boink build` does it). Without it `exclusive!` is `Err(Failed(...))`. A lock has no time bound: cancel the task for one.

## Forms

A form is a `Form` in the model (the [GUIDE](GUIDE.md#forms) has the full API), a schema that checks its draft, and inputs that bind to the draft. The schema is the `valid` package (plain Roc, no dependency, so a Roc server can import it too). Example: `examples/form_tpl`, with specs for the web and Blitz.

```roc
Draft := { name : Str, address : Address, agree : Bool, rows : List(Row) }.{
	check : Draft -> Checked.Report(User, [Taken])
	check = |d| user.report(d)
	is_eq : _
}

user : Schema(Draft, User, [Taken])
user = Schema.object(
	|d| {
		name: Text.new({}).trim().min_len(2).at("name", d.name),
		address: address.at("address", d.address),
		agree: Value.new({}).accepted().at("agree", d.agree),
		rows: row.list(|r, _| r.id).at("rows", d.rows),
	}.Checked,
)
```

`Draft.check` gives the output a submit sends (`User`) or an issue with a path for each field. An issue shows when its field is touched (blur, a choice's change, or a submit). boink wires each `bind:` into `F.draft.<rest>`: the key, `edit`, `touch`, `aria-invalid`, `name`, `novalidate` on the form, and a focus effect that moves the focus to the first invalid field after a failed submit.

| Job | Write |
|---|---|
| A field and its message | `<input id="email" bind:value={signup.draft.email} />` and `{signup.issues("email").first().map_ok(\|x\| en(x.code)) ?? ""}` |
| Submit | `<form onsubmit={\|_, ctx\| ctx.at(signup).run!(\|io, w\| Form.submit!(w, io, spec))}>`; `spec` has `send!` and the async checks `later` |
| Rows | `{#each signup.draft.rows as r (r.id)}` with `bind:value={r.label}`. The key is `rows.<id>.label`, the same path that `row.list(\|r, _\| r.id)` gives, so a row's message stays on its row when another row goes. An "Add a row" button needs `type="button"`: BUTTON TYPE is an error for a button with no `type` in a form |
| A nested group | A nested record in the draft and a schema for it: `address.at("address", d.address)`. The inputs bind `signup.draft.address.city`; the key and the issue path are `address.city` |
| An async check | `oninput={\|_, ctx\| ctx.at(signup).latest!("name", \|io, w\| Form.check_later!(w, io, spec, "name"))}`. `wait` in the `later` entry is the debounce; a newer input cancels the older request; `signup.checking.contains("name")` shows a spinner |
| A double click | `Form.begin` ends a second submit while one is sending, so one request goes out |
| Leave with unsaved changes | `<boink:leave when={signup.draft != signup.initial} />` |
| Reset | `onclick={\|_\| signup = Form.new(signup.initial)}`. `type="reset"` is the error RESET: the browser resets the DOM with no input event, and the model and the screen would differ |

### Wizard steps

A touched path is a prefix, so `touch("address")` shows the issues of one group. Move on when the step has none:

```
<button type="button" onclick={|_| signup = Form.touch(signup, "address")}>Check</button>
<button type="button" disabled={!signup.issues("address").is_empty()} onclick={|_| step = step + 1}>Next</button>
```

### Autosave and "save draft"

`Form.save!` sends the draft with no check, keeps `touched` as it was, and makes the draft the form's `initial` when the server accepts it. A button calls it; an autosave runs it after a pause under `latest!`, so each keystroke restarts the wait:

```roc
autosave! : Io({}), Writer(Form(Draft, Code)) => Try({}, [Canceled])
autosave! = |io, w| {
	io.sleep!(2000)?
	Form.save!(w, io, put_draft!)
}
```

```
<input bind:value={signup.draft.name} oninput={|_, ctx| ctx.at(signup).latest!("autosave", autosave!)} />
```

### A Roc server with the same schema

The module that holds `Draft`, `user` and `en` is plain Roc, so a basic-webserver app imports it and checks again with the same rules. `Schema.parse_with!` runs a check that needs the server (a database lookup) after the schema passes, and `Checked.problem` writes the 422 body that `Form` reads:

```roc
check! : Draft => Try(User, Str)
check! = |d|
	match user.parse_with!(d, |out| if taken!(out.name) [{ path: "name", code: Custom(Taken) }] else []) {
		Ok(out) => Ok(out)
		Err(issues) => Err(Checked.problem(issues, en))
	}
```

On `Err(body)` the server answers 422 with that body as JSON. The client then shows each message at its field. An issue at a path that the user edited while the request was in flight is dropped (`since`).

### Other 422 shapes

`Form` reads `{"errors":[{"path":"email","message":"..."}]}` and the RFC 9457 style `{"errors":[{"pointer":"#/email","detail":"..."}]}`. For another shape (here `{"errors":{"email":["is taken"]}}`), give `send!` an expectation that rewrites the body of a 422 to the first shape. There is no second API:

```roc
rails_422 : Http.Expect({})
rails_422 = {
	accept: "",
	read: |r| Http.read(Http.empty, if r.status == 422 { ..r, body: reshape(r.body) } else r),
}

spec = { send!: |u, io| Http.post("/api/signup").json(u).send!(io, rails_422), later: [] }
```

`reshape` turns the other shape into `{"errors":[{"path":...,"message":...}]}`.

### Native constraint attributes

For each bind boink writes the attributes of the field's rules, from the hints of the same `check` that gives the issues, so the attributes cannot disagree with the schema: `required`, `minlength`, `maxlength`, and `min`, `max`, `step` on number, range, date and time inputs. A rule with no bound gives the empty text, which a browser reads as no constraint. `novalidate` stays on the form, so the attributes never block a submit and show no browser bubble: they give `:required` styling, assistive technology's "required", typing limits and pickers with the right bounds.

| Platform | Attributes from the hints |
|---|---|
| Web | all of them |
| Blitz | `required` only |
| macOS | `maxlength` on `text-field` (typing past it is refused) |
| DVUI | none |

On Blitz a date input has no editor: bind a `type="text"` input to a `Bind.Entry(Date)`, and the schema's `Num` rules (`min`, `max`) check it. The same form logic runs on the desktop hosts (`invalid`, `blur` and the focus by `#id` and `[invalid]` on macOS; `aria-invalid` in the accessibility tree and the focus effect on Blitz).

In a hand-written view or a DVUI template there is no generator: call `Form.touch` and `Form.edit` yourself, and write `aria-invalid` and the focus. It is the same API.

## Pointer input

The pointer events (the [GUIDE](GUIDE.md#events) has the guarantees) are `pointerdown`, `pointerup`, `pointermove`, `pointercancel`, `click`, `auxclick`, `contextmenu`, `wheel`, `hover` and `lock`. A handler that reads `e` gets an `Input.PointerEvent` (`e.x`, `e.y`, `e.local`, `e.button`, `e.buttons`, `e.mods`, `e.kind`, `e.id`, `e.clicks`, `e.pressure`, `e.movement`, `e.samples`, ...) with sub-pixel `F64` points in CSS px. `e.kind` is `Mouse`, `Pen`, `Touch` or `Keyboard` (a click from Enter or Space is at the centre of the element). Web and Blitz run all of them; the pointer set is on macOS and DVUI too. The add-on `pointer.js` loads on the web when an app has a `pointerdown`, `pointerup`, `pointermove`, `pointercancel` or `contextmenu` handler or a modifier ([recipe 1](#release-build-any-static-host)).

| Job | Write |
|---|---|
| Hover | `<div onhover={\|on\| hot = on}>`: `true` on enter, `false` on leave. It does not bubble, and a finger has none |
| Context menu and long press | `<div oncontextmenu\|prevent={\|e\| menu = { x: e.x, y: e.y }}>`. The right button, Control-click on a Mac, the menu key, and a finger held 500 ms within 10 px (`e.kind == Touch`) all give it. `\|prevent` hides the browser's menu and the iOS callout |
| Drag | `<div onpointerdown\|capture={\|_\| drag = Bool.True} onpointermove={\|e\| if drag { x = x + e.movement.x }} onpointerup={\|_\| drag = Bool.False} onpointercancel={\|_\| drag = Bool.False}>`. `\|capture` gives the element every later move, up and cancel wherever the pointer goes, and ends the drag with exactly one `pointerup` or `pointercancel`. A captured drag never pans the page on touch (`touch-action: none`, unless your CSS sets one) |
| Ink | `onpointermove={\|e\| stroke = stroke.concat(e.samples)}` with `e.buttons.primary`. `e.samples` are the moves since the last call, oldest first, each with `x`, `y`, `local_x`, `local_y`, `pressure` and `time`; `e.pressure`, `e.tilt` and `e.twist` are the pen's. `e.predicted` has the browser's guess of the next samples (empty off the web). Reading `samples` or `predicted` is what asks the host for them: an app that does not read them pays nothing |
| Pinch zoom and pan | Keep an `Input.Pointers` in the model: `onpointerdown\|capture={\|e\| ptrs = ptrs.down(e)}`, `onpointermove={\|e\| ptrs = ptrs.moved(e)}`, `onpointerup` and `onpointercancel` with `ptrs.up(e)`. `ptrs.pinch()` gives `Ok({ scale, rotation, x, y })` for two fingers (`Err(NotTwo)` else) and `ptrs.pan()` the move of the centre. For a trackpad, `onwheel\|prevent={\|w\| if w.zoom ...}`: `w.zoom` is a pinch, or Control with the wheel |
| Shift-click range select | The handler goes on the row around the checkbox, not on the checkbox: `<li onclick={\|e\| if e.mods.shift ...}><input type="checkbox" bind:checked={item.on} /></li>`. A toggle's `change` runs before the `click` of the elements around it, so the row sees the committed value. `onclick` on a checkbox, radio, range, select, option or label is the compile error VALUE EVENT: use `onchange` or `bind:` |
| Double and triple click | `onclick={\|e\| if e.clicks == 2 ...}` |
| Other buttons | `onauxclick` (`e.button` is `Middle`, `Back`, `Forward` or `Secondary`); `onauxclick\|prevent` stops the browser's own Back and Forward on the mouse buttons |
| Pointer lock | `<canvas onpointerdown\|lock={\|_\| {}} onpointermove={\|e\| yaw = yaw + e.movement.x} onlock={\|on\| locked = on}>`. The cursor hides and `e.movement` goes on past the screen edge. Escape ends the lock; so does `ctx.unlock_pointer!()`. `onlock` reports both edges. `ctx.release_pointer!(e.id)` lets a captured pointer go before its `pointerup` |

The order is the same on every host. In one action (a click, a key, a choice) the `input` handlers of an element run before its `change` handlers, then the `click` handlers on its path. A `\|prevent` on a click handler cancels the toggle. A click that the browser forwards from a `label` to its control reaches the handlers once. A handler whose element an earlier handler of the same action removed does not run.

## Deep links

A desktop app can open `notes://posts/3` links from other programs. Build it with the scheme:

```sh
bin/boink-build app.roc --url-scheme=notes      # or: boink build --url-scheme=notes app.roc
```

Next to the executable that makes one file, which registers the scheme with the system:

| App | File | What to do with it |
|---|---|---|
| Blitz on Linux | `app.desktop` (`MimeType=x-scheme-handler/notes;`, `Exec=/path/app --route=%u`) | the installer copies it to `~/.local/share/applications/` (or `/usr/share/applications/`) and runs `update-desktop-database`; edit `Exec` when the program is installed somewhere else |
| Blitz on Windows (`--target=x64mingw`) | `app-url-scheme.ps1` | run it next to `app.exe` from the installer: it writes `HKCU\Software\Classes\notes` for the current user (no administrator rights); `-Remove` takes it away |
| macOS | `URL_SCHEME=notes scripts/macos.sh bundle APP` adds `CFBundleURLTypes` to the bundle's `Info.plist`; `boink build --url-scheme` writes `app-url-types.plist`, the same entry, for your own bundle step | AppKit hands the link to `application(_:open:)`, at the launch and while the app runs |

Boink registers nothing by itself: the files are made at build time, and the installer decides. Web apps have URLs of their own and DVUI has no bundle step, so both refuse `--url-scheme`.

The link is the route, with the authority as the first segment: `notes://posts/3?tab=2#top` is `/posts/3?tab=2#top`. It goes through `Route.parse` like any URL, so an unknown one is the not-found page and a guarded one is redirected. A deep link is untrusted input (any web page can open one), so a link with a user or a port in the authority, a space, a control character, a backslash or invalid UTF-8, or one over 2 KB, is dropped with a log line and never reaches `Router.load!`.

The first launch starts at the route (`--route=notes://posts/3` is the same as `--route=/posts/3`). While the app runs, a link goes to the running instance: on Linux and Windows the second process hands its URL to the first, over a socket in `$XDG_RUNTIME_DIR` (a named pipe on Windows) named after the executable and a hash of its path (two apps never share one), and exits 0; the first raises its window and the app hears a `push` on `boink.nav`, as for a link inside the app. macOS keeps one instance itself.

## Hosting

For the servers of recipes 2 and 3.

| Item | Note |
|---|---|
| `HOST`, `PORT` | The example servers listen on `HOST` (default `127.0.0.1`) and `PORT` (default `8080`). In a container use `HOST=0.0.0.0` |
| `BOINK_WWW` | The directory that `boink build` wrote (default `dist`): `index.html` and `_boink/` |
| The binary | `roc build` of a basic-webserver app on Linux gives a static-pie musl binary: it needs no libc on the target. A minimal image is that binary plus the `dist/` directory on a `scratch` or distroless base. Other targets: `x64musl`, `arm64musl`, `x64mac`, `arm64mac`, `x64win` (`roc build --target=...`) |
| TLS | Terminate TLS (and HTTP/2 to the browser) at a reverse proxy or load balancer in front of the server |
| Shutdown | SIGTERM starts a graceful drain: the server stops taking connections and finishes the requests in flight (up to 30 s by default; `Server.with_graceful_shutdown` changes it). A second signal forces the exit |
| Compression | The host compresses the static files it serves (Brotli, Zstandard or gzip, by `Accept-Encoding`) |
| Versions | A basic-webserver release is built for one Roc nightly. The servers' headers name basic-webserver 0.22.0, which is built for the nightly in `.roc-version`. When `.roc-version` moves, the platform URL in `examples/*/server/main.roc` must move to a basic-webserver release for that nightly; until then `scripts/e2e-deploy.sh` prints a warning and skips |

An example image (not run in this repo; build the server first with `scripts/ssr.sh build release`):

```dockerfile
FROM scratch
COPY build/ssr/server /server
COPY build/ssr/release/dist /dist
ENV HOST=0.0.0.0 PORT=8080 BOINK_WWW=/dist GREETS_DB=/data/greets.db
VOLUME /data
EXPOSE 8080
ENTRYPOINT ["/server"]
```

(`GREETS_DB` is the example's own SQLite file for its `/api/greet` count; an app without it needs no volume.)

## HTTP on each platform

`Http` (core, [GUIDE](GUIDE.md#http)) is a request as a value. A task sends it: `Http.get(url).send!(io, Http.as_json({}))`, or `req.task(want, reply)` from a handler. `examples/api` is a small client that uses all of it: a list, a create with a JSON body and the field errors of a 422, a search as you type under `latest!`, `first!` against a double click, a Cancel button, a retry, a streamed response, an upload with progress and a cookie login. The dev server (`platforms/web/www/serve.mjs`) answers its routes (`/api/users`, `/flaky`, `/ndjson`, `/upload`, `/login`, `/me`, `/after/<ms>`):

```sh
tools/zig/zig build host boink web-apps
node platforms/web/www/serve.mjs 8788 speed       # http://localhost:8788/api/
```

A request that has options that only one host knows still runs on the others: the directives (`boink-*` header lines) are never sent to a server, and a host that has no use for one drops it.

| Request option | Web | Blitz | macOS | DVUI | Android |
|---|---|---|---|---|---|
| A request, a response by `want`, `timeout_ms`, `max_bytes`, `retry`, a cancel (`ctx.cancel!`, `latest!`) | yes (`fetch`) | yes | yes | yes | yes |
| `.redirect(Follow \| Error \| Manual)` | `fetch`'s own `redirect`; `Manual` is an opaque response (`Response.status` 0, answer status 4) | follows at most 20 redirects, http(s) only, with fetch's rules (303 and a POST's 301 or 302 become a GET, `authorization` is dropped when the origin changes); `Error` is `Network("redirect")`; `Manual` gives the 3xx with its `location` | the same as Blitz | follows at most 20 redirects, with the same rules; no modes | the same as Blitz (a 301, 302, 303, 307 or 308 with a `location`) |
| `Response.url` (the final URL, after the redirects) | yes | yes | yes | none | yes |
| `.credentials(Include)` | `fetch`'s `credentials: "include"` (needs CORS): the browser keeps and sends the cookies | the run's own cookie jar (`hostio/jar.rs`): `Include` keeps the `Set-Cookie` and sends it back by the RFC 6265 rules (`Domain` only for the host's own domain, not single-label, not an IP, not a public suffix from the Public Suffix List; `Path`, `Secure`, `Expires`, `Max-Age`) | a cookie storage of the app's own on a second session, in memory | the same rules in `hostlib/jar.zig` | the same jar as DVUI (`hostlib/jar.zig`), in memory for the run |
| `.web({...})` (fetch's own options: `cache`, `mode`, `referrer`, `keepalive`, ...) | spread into fetch's options before the request's own, so they never replace the method, the headers or the abort signal | ignored, with one line on standard error per run | the same | the same | ignored, with one line in the log per run |
| `.file_body(id)` (a picked file as the body, read from disk by the host) | yes | `Network("files: not on blitz")` (Blitz has no picked files) | yes (an upload from the file) | a hard error: the request fails with `FileBodyNotOnDvui` | `Network("files: not on android")` |
| Relative URL (`/api/users`) | resolved against the page | a full URL is needed: an app has no page | the same | the same | a full URL is needed: an app has no page |
| `Http.open!`, `Transfer.next!`, `collect!` (progress), `body_stream` | yes, with the add-on `stream.js` | yes | `Network("HTTP transfers (Http.open!): not on macOS yet")` | `Network("HTTP transfers (Http.open!): not on DVUI yet")` | `Network("HTTP transfers (Http.open!): not on Android yet")` |

On Android, `Http` uses `HttpURLConnection`:

| Rule | Android |
|---|---|
| Methods | GET, HEAD, POST, PUT, DELETE, OPTIONS, TRACE and PATCH. Any other method, for example `Http.Other("PROPFIND")`, gives `Network("method PROPFIND: not on android")` |
| Cleartext | A release APK allows HTTPS only. A debug APK also allows `http://127.0.0.1` and `http://localhost` (for a test with `adb reverse`). Another `http://` URL gives a `Network` error with the platform's text |
| Permission | The APK has `android.permission.INTERNET` |
| Body without a type | A POST with a body and no `content-type` gets one from the platform. Set the header in the request |
| Headers | The response headers do not have the `x-android-*` fields that the platform adds |

Cookies: a host never gives the app a cookie to read or write (a session cookie is `HttpOnly`, so a script cannot read it on the web either). The server sets and clears them: a logout is a `Set-Cookie` that ends the cookie. On a desktop host and on Android only a request that says `.credentials(Include)` sends and keeps cookies, in memory for the run: a restart is a new session, so an app that must stay logged in across runs sends a token in a header (`.header("authorization", ...)`) it keeps in `Stored`.

### Query cache triggers

`View.query` works on every host: it uses only core tasks (`Ctx.root`, `first!`, `io.now!`). A trigger that loads again is a subscription of the app that calls `recheck` or `invalidate` ([GUIDE](GUIDE.md#query-cache)):

| Trigger | Web | Blitz | macOS | DVUI |
|---|---|---|---|---|
| A timer: `every(ms, ...)` with `invalidate` | yes | yes | yes | yes |
| The window gains focus, with `recheck` | `Html.on_window("focus", ...)` | no window focus event | no window focus event | `Dvui.on_window_focus(\|gained, m\| ...)` |
| The network comes back, with `recheck` | `Html.on_window("online", ...)` | no network event | no network event | no network event |

### Streams and uploads on the web: `stream.js`

The transfer kinds are an add-on, so an app that never opens a transfer loads nothing for them (0 B). `runtime.js` loads it at the first `open!`. A site made by `boink build` has it (`_boink/stream.<hash>.js`) and the boot names it. A hand-written page gives it to `mount`:

```js
await mount({ wasm: '/app.wasm', root, addons: { stream: () => import('/stream.js') } })
```

| Transfer | How the web host does it |
|---|---|
| A request with no body | `fetch`; the response body is read as a stream, chunk by chunk |
| A request with a body or a picked file | `XMLHttpRequest`, because `fetch` gives no upload progress (`Sent` events from `upload.onprogress`). The response is one chunk at the end, and `boink-redirect` and `boink-init` do not apply to it |
| `body_stream` (a body that the task writes with `write!` and `end_body!`) | `fetch` with a `ReadableStream` body and `duplex: "half"`. Chromium over HTTP/2 only. Another browser answers `Network("request streams: not in this browser")` |
| The timeout | Runs until the response head arrives; the body then takes as long as the server sends |
| Cancel | `t.cancel!({})`, `ctx.cancel!`, `latest!` and the end of the scope that opened the transfer abort the request |

The `Http` tasks need JSPI on the web (Chrome and Edge 137, Firefox 153, Safari 27).

### Tests

A spec stubs a request on every runner (web, native, Blitz, DVUI): `stub-http URL STATUS BODY` with `:after MS` (the answer comes after MS of the test clock) and `:chunks ("a" "b") :every MS` (a stream), `stub-http-reject`, `expect-request` (URL, method, headers, body, `:count`), `run-effect`, `expect-pending-effects` ([BOINK_SPECS.md](BOINK_SPECS.md)). `examples/api/specs` has the specs of the example.

## Deploy a site

`boink build app.roc` writes the site ([Release build](#release-build-any-static-host)). Upload the directory to a static host. A static host answers a URL with a file, so a routed app needs one more thing: an answer for the URLs that have no file. This recipe has the steps for each host.

### The three answers

| URL | Answer | Status |
|---|---|---|
| A static route of `routes/` (`/about`) | its shell file (`about.html` and `about/index.html`) | 200 |
| A route with a parameter (`/posts/7`, `/fr/docs`, `/docs/guide/x`) | the shell, by the host's rewrite (a file that boink writes, or a snippet that you merge) | 200 |
| Any other URL | `404.html` (the same shell). The router shows the not-found page | 404 |

The router decides in the browser. A host cannot run the type of a parameter, so `/posts/abc` for `posts/[id=U64]` gets 200 and the router's not-found page. A server that runs the router gives the exact status ([recipe 3](#statuses)). A root catch-all page `[...path]` has no rule on purpose: it is the not-found page, so unknown URLs stay 404.

### Steps

1. `boink build app.roc`. The summary names the files that matter:

```
site: dist/ (index.html, 6 static pages, 404.html; 200 rewrites for posts/[id=U64], [[lang]]/docs, posts/[...rest])
hosts: dist/_redirects, dist/_headers, dist/staticwebapp.config.json, dist/.htaccess, dist/.nojekyll
merge: .boink/app/hosts/{vercel.json,firebase.json,nginx.conf,Caddyfile} (see RECIPES "Deploy a site")
note: Azure cannot rewrite [[lang]]/docs (a parameter before a static segment, or no static segment before it): 404 there
```

2. Find your host in the tables. A host that reads files from the deployed directory needs nothing more: the file is in `dist/`.
3. A host that reads its config from the project (Vercel, Firebase, nginx, Caddy): open the file in `.boink/<app>/hosts/` (boink writes the files again at each build and writes nothing next to your sources), and merge its lines into your own config. Each file says at its top where its lines go.
4. Deploy `dist/`. Check the three answers: a static route, a URL with a parameter, and `/nope` (404).

### Hosts that read the deployed directory

| Host | File in `dist/` | Route with a parameter | Unknown URL | Notes |
|---|---|---|---|---|
| Netlify | `_redirects`, `_headers` | 200 | `404.html`, 404 | A rule applies only when no file matches, so a static shell and `_boink/` are never rewritten |
| Cloudflare Pages | `_redirects`, `_headers` | 200 | `404.html`, 404 | A top-level `404.html` turns off Cloudflare's automatic SPA mode, which would answer every unknown URL with 200. With `404.html` and the rules, valid URLs are 200 and unknown ones 404 |
| GitLab Pages | `_redirects` | 200 | `404.html`, 404 | 200 rewrites with placeholders and splats |
| Azure Static Web Apps | `staticwebapp.config.json` | 200 | `404.html`, 404 | A wildcard is only at the end of a route, so `[id]` becomes `prefix/*` (deeper URLs also get 200) and a pattern with a parameter before a static segment (`[[lang]]/docs`) has no rule: those URLs get 404 with the right page. The summary names such routes |
| Apache (`AllowOverride`) | `.htaccess` | 200 | `404.html`, 404 | Inert where `AllowOverride None` |
| GitHub Pages | `.nojekyll` | `404.html`, **404** | `404.html`, 404 | No rewrites exist. The app shows the right page, but the status is 404, so a crawler may skip these pages: use [recipe 3](#3-ssr-with-hydration) for pages that must be indexed. `.nojekyll` keeps `_boink/` (Jekyll drops directories that start with `_`) |

### Hosts that read their config from the project

| Host | File in `.boink/<app>/hosts/` | Where the lines go | Route with a parameter | Unknown URL |
|---|---|---|---|---|
| Vercel | `vercel.json` | your `vercel.json`: `rewrites`, `headers`, `cleanUrls`, `trailingSlash` | 200 | `404.html`, 404 |
| Firebase Hosting | `firebase.json` | your `hosting` block: `rewrites` by `regex`, `headers`; `public` is the site directory | 200 | `404.html`, 404 |
| nginx | `nginx.conf` | the `server { }` block that serves the site: `location` blocks and `error_page 404 /404.html` | 200 | `404.html`, 404 |
| Caddy | `Caddyfile` | your site block, after `root *`: a matcher, `rewrite`, `try_files`, `handle_errors` | 200 | `404.html`, 404 |

### Hosts with no file mechanism

| Host | Route with a parameter | Unknown URL | What to do |
|---|---|---|---|
| S3 website, Google Cloud Storage website | `404.html`, 404 | `404.html`, 404 | Set the error document to `404.html` once (below) |
| Surge | `404.html`, 404 | `404.html`, 404 | Surge's only rewrite is a catch-all `200.html`, which would make unknown URLs 200 too, so boink writes none |
| A file server with nothing else | no | no | Build with `Web.site("dist").urls(Hash)`: the URLs are `#/posts/3`, one `index.html` answers every route, and no rule is needed |

```sh
aws s3 website s3://BUCKET/ --index-document index.html --error-document 404.html
gcloud storage buckets update gs://BUCKET --web-main-page-suffix=index.html --web-not-found-page=404.html
```

An object store does not read `_headers`: give the files their cache header when you upload them (the hashed files last, so `boot.js` and the shells keep `no-cache`):

```sh
aws s3 sync dist s3://BUCKET --cache-control no-cache
aws s3 sync dist/_boink s3://BUCKET/_boink --exclude boot.js --cache-control "public, max-age=31536000, immutable"
```

CloudFront in front of the bucket can turn every 404 into `index.html` with status 200 (a custom error response). Then a URL with a parameter is 200, and so is every unknown URL: the page is right, but nothing is a 404 any more. That is your choice; boink never makes unknown URLs 200 on a host.

### Base, trailing slash, your own rules

| Topic | Rule |
|---|---|
| Base | With `.base("/docs")` every pattern and every target has the base, and the files stay at the root of `dist/`, which you deploy at `/docs/`. Netlify, Cloudflare Pages and Vercel publish a directory at the domain root: publish a parent directory that holds `dist/` as `docs/`, and move `_redirects` and `_headers` to the published root (the summary says so: `note: base /docs: move _redirects and _headers to the published root`) |
| Trailing slash | The router never writes one and replaces `/posts/7/` with `/posts/7`. Each rule also matches one trailing `/`. boink writes both `about.html` and `about/index.html`, so a clean-URL host and a plain file server both find a shell |
| Hash URLs | `.urls(Hash)` writes no rewrite rule. `404.html`, `_headers` and `.nojekyll` are still written |
| Your own rules | A file `www/_redirects` (also `_headers`, `.htaccess`, `staticwebapp.config.json`) is WEB CLASH, because one of the two rule sets would win silently. Put your rules in `www/hosts/<name>`: boink writes them before its own (the JSON is merged, your `routes` first). A root catch-all that is content (a CMS) is one such line: `/docs/*  /docs/  200` in `www/hosts/_redirects`. Any other file in `www/hosts/`, or a JSON that does not parse, is WEB HOSTS |
| `file://` | A site does not run from a file: the browser blocks module scripts and `fetch` of `file:` URLs. Use [one HTML file](#one-html-file) |

## One HTML file

`Web.single` gives an app as one `.html` file: an attachment, a download, an offline demo, a file that a CMS accepts. The file holds the wasm, the runtime, the add-ons, the CSS and the boot.

```roc
# Build.roc, beside app.roc
build : Build
build = Build.{ web: Web.single("app.html") }
```

`boink build app.roc` writes `app.html` and one line: `single: app.html (N bytes: the wasm, the runtime, the add-ons and the CSS in one file)`.

| Part | What boink does |
|---|---|
| The wasm | Base64 text in `<script type="application/octet-stream" id="boink-wasm">`: the browser never runs a script of another type, and the CSP does not apply to it. The boot decodes it and gives the bytes to `mount` |
| The module | One `<script type="module">`: the text of `runtime.js` without its `export` keywords, each add-on (`router`, `pointer`, `stream`) as a function that runs when the runtime asks for it, and the boot. A file of the platform with an `import` or an `export` of another shape is WEB SINGLE |
| The CSP | `<meta http-equiv="Content-Security-Policy">` with `script-src 'sha256-<hash of the module>' 'wasm-unsafe-eval'; object-src 'none'; base-uri 'none'`. A meta policy works on a `file:` page. No `unsafe-inline`, no `blob:` |
| The CSS | The top-level `www/*.css` in one `<style>`, in name order. A `url(img/x.png)` in the CSS, and an `href` or `src` in a tag of your `www/index.html` that names a file of `www/` (`<link rel="icon" href="favicon.ico">`), become `data:` URLs |
| `www/` files | Other files are not in the file. boink lists them in the warning WEB SINGLE ASSETS: reference them by a full URL, or use `Web.site` |
| The shell | Your `www/index.html` as for a site (an `id="app"` element, no script of your own), else boink's own |
| Storage | `storagePrefix` is `<file name without .html>:`. Chromium gives every `file:` page one storage origin, so two single files with the same name share keys: name them apart |
| Size | Base64 adds 31 to 40 percent after Brotli or gzip, and 4 to 16 ms to decode. That is why `Web.site` stays the default for anything served over HTTP |

### Path or Hash

| | `Web.single("app.html")` (Path) | `Web.single("app.html").urls(Hash)` |
|---|---|---|
| Served over HTTP behind a history fallback (a server that answers every path with the file, or a Roc server that embeds it with `import "app.html" as page : Str`) | URLs are `/posts/3`, as in a site | URLs are `#/posts/3` |
| Opened from disk (`file://`) | The route is kept after `#` (`app.html#/posts/3`): links, `Router.push!`, Back, Forward, reload and bookmarks work. A link opened in a new tab goes to `file:///posts/3`, which is not the app. The router writes one `console.info` that says so | The same, and no message |
| Best for | A file served by a server that you control | A file that people open from disk |

An `<a href="#intro">` of your own (an anchor in a markdown page) is a push of the current path plus `#intro` under Hash URLs: it never replaces the route. A single file talks to absolute `https://` APIs with CORS only: a relative request has no origin under `file:`.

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
build : Build
build = Build.{
	plugins: [
		BoinkPlugin.use(Upper.plugin, { prefix: "made by upper", strict: Bool.True }),
		Exe({ name: "banner", path: "tools/banner", sha256: "", options: [Str("banner", "hello")] }),
	],
}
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
app [build] {
	md: "../../plugins/markdown/main.roc",
	pf: platform "../../platforms/plugin/main.roc",
	plugin: "../../packages/plugin/main.roc",
}

import plugin.BoinkPlugin
import plugin.Build
import md.Markdown

build : Build
build = Build.{ plugins: [BoinkPlugin.use(Markdown.plugin, { holes: Bool.True })] }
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
| A hand-written web app (no `.boink` files) | The app header names the bundle URLs (`header.roc`) in place of the relative paths; build it with `roc build --target=wasm32 ...` as [DEVELOPING.md](DEVELOPING.md#release-bundles-and-using-them) shows; host it as in recipe 1 or recipe 2, with `roc-boink-runtime.js` from the release and, for the add-ons the app needs, `roc-boink-router.js`, `roc-boink-pointer.js` and `roc-boink-stream.js` (the `addons` option of `mount`, [recipe 1](#release-build-any-static-host)) |
| A template app | The same header; `boink build app.roc` writes the site ([Deploy a site](#deploy-a-site)); `boink build --output=app.wasm app.roc` writes the wasm only. The app gives `ops` in `main = App.{ init!, view, ops }` ([DEVELOPING.md](DEVELOPING.md#release-bundles-and-using-them)); `.boink/` in `.gitignore` |
| The server of recipe 2 | `examples/spa/server/main.roc` imports only basic-webserver and `http`, so it builds as it is outside the repo |
| SSR with hydration, recipe 3 | The client's platform is `roc-boink-web`, the server's is basic-webserver. Client and server name the same `roc-boink-core` and `roc-boink-html` URLs and import the same generated `Route` and `Routes`; `boink build` builds the client (the site) and the server |
