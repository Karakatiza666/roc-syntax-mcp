# Recipes: ways to deploy a Boink app

A Boink app is three layers plus the app's own code. The app code (its `Model`, `init`, `view`, handlers and `.boink` templates) imports only the core and a vocabulary package, never a platform, so the same code can run under several platforms. The platform is the one line of the app header that decides where it runs.

| Layer | Package | Role |
|---|---|---|
| 1, platform | `platforms/web` (browser, wasm), `platforms/blitz` (Blitz), `platforms/dvui`, `platforms/macos`, `platforms/spec` (tests) | Runs the app: the host, effects, events |
| 2, core | `packages/core` (`core`) | `View` and its static render, `Lift`, `Lens`, `Ctx`, `Await`, `TestHost`. Imports no platform |
| 3, vocabulary | `packages/html` (`html`), `packages/dvui`, `packages/macos` | The elements. `Html.render(view, model)` is pure Roc |
| templates | `.boink` files, compiled by `boink` into Roc modules that import `core` only | The same as a module written by hand in Roc |

Because `core` and `html` need no platform, one app module can be built into a browser client and imported by a server at the same time. Recipes 2 and 3 use that.

All commands run from the repo root after `scripts/fetch-tools.sh` (README, [Setup](../README.md#setup)).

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

`boink dev` keeps the model across a reload when the app exposes `keep`, and applies a change of markup only with no build ([TEMPLATES_DESIGN.md](TEMPLATES_DESIGN.md) 12.1).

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

### Release build, any static host

```sh
mkdir -p build/site
scripts/roc-build-app.sh tools/roc/roc size examples/counter.roc build/site/app.wasm release
cp platforms/web/www/runtime.js examples/spa/www/index.html examples/spa/www/boot.js build/site/
python3 -m http.server -d build/site 8080          # or any static file server
```

| Item | Rule |
|---|---|
| Flavor | The word `release`: no render law and no debug exports. `roc-build-app.sh` picks the right platform flavor: a template app (a directory with `.boink` files) gets the op list of its templates (`release-ops`), a hand-written app the lowered view |
| Page | `mount({ wasm, root, flags, check: false })`. `check: true` only with a build without `release` (the check build) |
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
  client/app.roc     the web app (Model, init!, view)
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
  lib/.gitignore     written by boink gen (Page.roc, Page.roc.map)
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
scripts/ssr.sh check                               # boink gen, roc check and roc test of lib, client, server
scripts/ssr.sh build release                       # build/ssr/release/www/ and build/ssr/server
scripts/ssr.sh build check                         # build/ssr/check/www/ (check host, render law, test hook)
scripts/ssr.sh serve release 8080                  # http://127.0.0.1:8080/items/3?name=Ada
curl -s 'http://127.0.0.1:8080/items/3?name=Ada'   # the server's page, as the browser gets it
```

`scripts/ssr.sh build release` and `scripts/ssr.sh serve release 8080` do these steps:

```sh
tools/zig/zig build host boink
zig-out/bin/boink gen --target=html examples/ssr/lib                 # lib/Page.roc
mkdir -p build/ssr/release/www
scripts/roc-build-app.sh tools/roc/roc size examples/ssr/client/app.roc build/ssr/release/www/app.wasm release
cp platforms/web/www/runtime.js build/ssr/release/www/
cp examples/ssr/client/boot.js build/ssr/release/www/
tools/roc/roc build --opt=speed --output=build/ssr/server examples/ssr/server/main.roc
BOINK_WWW=build/ssr/release/www PORT=8080 build/ssr/server
```

One server binary serves either flavor: `BOINK_WWW` names the `www/` it serves at `/static/*`. `boink build` compiles only the `.boink` files of an app's own directory, so a library's templates are compiled by `boink gen --target=html <lib dir>` before both builds; it keeps its output out of git with a marked block in `<lib dir>/.gitignore`.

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

`boot.js` reads the flags element with `JSON.parse` and calls `mount({ wasm: '/static/app.wasm', root, flags, hydrate: true })`. The client's `init!` builds its model from the same string with the same pure functions, so its first update matches the server's nodes and the runtime adopts them (`app.hydration.hydrated` is `true`). On a mismatch the runtime warns in the console, clears `#app` and mounts from the templates (`app.hydration.error` names the template path): a bug costs a flash, not a broken page.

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
| `#app` holds the render and nothing else, no whitespace | An extra node fails the adoption |
| Valid HTML nesting in the view | The HTML parser changes invalid nesting (a `div` in a `p`, text directly in a `table`); the hydration of the page then falls back to a full mount from the templates. The check build reports it in `app.promises`. In a template, boink gives a warning for each such nesting when it compiles (TABLE CONTENT, TABLE PART, IMPLIED END, NESTED ELEMENT, FOREIGN CONTENT, IGNORED ELEMENT, TEXT ELEMENT, LEADING NEWLINE, FOLDED NAME; [TEMPLATES_DESIGN 7](TEMPLATES_DESIGN.md#7-boink-messages)) |
| Hydration checks the element structure and the text. Attribute values are set again by the client | An attribute difference does not show in the DOM; check the raw response body (recipe 8) |
| The client may be the check or the release flavor | Hydration reads only the first update's op stream, not a static render in the wasm |
| `bind:group` (radio and checkbox groups, [BOINK_SCHEMA 16.9](BOINK_SCHEMA.md#169-general-fields-of-a-bind-row)): on each input of a form that is posted natively, write a static `value="..."` | `value={expr}` is not written to the DOM `value` attribute. So a native form submit or `FormData` sends no value for it, even when `expr` is a `Str` |

### XSS

Request data reaches the page only through `Html.render` and the flags element.

| Place | Rule |
|---|---|
| Text and attribute values | `Html.render` escapes text (`&`, `<`, `>`) and attribute values (also `"`). Every attribute is double-quoted, so `'` needs no escape |
| The text of `style` and `script` elements | Raw text: printed with no escape, as the HTML parser reads it. The tag goes in any case (`STYLE`, `Script`), in HTML only: in an `svg` or `math` element (outside `foreignObject`, `desc`, `title`, `mi`, `mo`, `mn`, `ms`, `mtext`) their text is escaped like any other. A text that would end the element is left out, by `Html.render` and on every host: `</style` or `</script` (the element's own name) in any case, and `<!--` in a `script`, also when the texts before it in the element complete it. The check build prints `boink: refused the raw text` in the console. Never put request data in a `style` or `script` child: CSS and script are code |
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

`node scripts/prerender.mjs <app.wasm> <out.html> [flags]` runs an app's check wasm in Node (`start`, then `render_static`) and writes the static render. `tools/zig/zig build web-apps` runs it for each example whose `www/index.html` has the marker `<!--ssr-->` (`examples/hydrate`, `examples/svg`), and `serve.mjs` puts the file at the marker:

```sh
tools/zig/zig build web-apps
node scripts/prerender.mjs build/speed/hydrate.wasm build/speed/hydrate.html
```

This is what tests hydration in this repo (`examples/hydrate/specs`, run by `tools/zig/zig build spec-web`). It is not a way to deploy changing content: the page is fixed at build time, effects of `init!` do not run, and a release wasm has no static render (its output is empty). For pages that depend on the request or on data, use recipe 3.

## 5. Desktop on Blitz

`platforms/blitz`: the same engine and core with an HTML and CSS renderer ([Blitz](https://github.com/DioxusLabs/blitz)) in a native window. A desktop app uses `packages/html` as its vocabulary, so its view is written as for the web; only the platform line of the header differs. Examples: `examples/blitz/`.

```sh
scripts/blitz.sh host                               # the host library (Rust and Zig) for this machine
scripts/blitz.sh build examples/blitz/counter.roc   # build an app, print the binary's path
scripts/blitz.sh run examples/blitz/todos.roc       # build an app and open it in a window
```

Blitz keeps the nesting the view writes, as the web host does: no HTML parser sits between a view and its DOM, so text or a `span` directly in a `table`, a `tr` or `td` outside a table, a `p` in a `p` or an `a` in an `a` mount as written, in plain Roc views and in templates alike. A limit of Blitz: it makes no CSS anonymous table boxes, so text or an element that is not a table part directly in a `table`, `thead`, `tbody`, `tfoot` or `tr` is in the DOM, and its holes and handlers work, but it is not shown (the web shows it). Put it in a `td`, `th` or `caption`, or next to the table. In a template, boink gives the warning TABLE CONTENT for it. On the web, the same nesting makes the browser's HTML parser move the content out of the table in a server-rendered page, so its hydration falls back to a full mount.

Links: a click on `<a href>`, or Enter on the focused one, opens an http, https or mailto URL in the user's browser or mail program. Any other scheme (`file:`, `javascript:`, `smb:`, `tel:`, an app's own) opens nothing, whatever the view or the data put in the `href`, and is one line in the log. A link inside the app (`href="/about"`) opens nothing either: a desktop app has no pages and no address. Keep the place in the model, and change it in `on_click`:

```roc
el("button", [Html.on_click(|m| { ..m, page: About })], [text("About")])
```

`href="#id"` scrolls to that element. To open something else, such as a file or another program's scheme, call `Desktop.open!(io, target)` from a task: it takes any target the app chooses, so never one from data the app does not trust. A target with a leading `-` is `Err(OpenFailed(...))` (`xdg-open` would read it as an option; write `./-name` for such a file), and the title and body of `Desktop.notify!` are never options.

What `Desktop.open!` starts is on its own: the app never ends it, also when the task is canceled, its view goes or the app quits, and reads nothing of its output. The answer is `Ok({})` when the opener ended with exit code 0, or still runs after 5 s (it became the browser, or the program it opened, and runs until the user closes it). So `Ok` means handed over, not that anything is shown. Another exit code is `Err(OpenFailed("exit code N"))`, and an opener that cannot be started is `Err(OpenFailed("xdg-open"))`. A cancel ends the wait at once and leaves the opener. `Desktop.notify!` is the same, but has no limit: its answer comes when `notify-send` ends. To run a program the app controls, use `Process.run!` or `Process.spawn!`, which a cancel does kill.

A desktop app has no URL and no ports either: `ctx.navigate!`, `ctx.push_url!`, `ctx.replace_url!` and `ctx.port_send!` do nothing on Blitz. The first call of each, in a run of the app, is one line on standard error, such as `[host] ignored navigate!: Blitz has no URL (docs/RECIPES.md, "Desktop on Blitz")` or `[host] ignored port_send!: Blitz has no ports (docs/RECIPES.md, "Desktop on Blitz")`; later calls are silent. An app that also runs on the web can leave the calls in. On Blitz, keep the place in the model (above), and call the OS through `pf.Desktop`, `pf.File` and `pf.Process` where the web has a port.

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

A Blitz window is drawn on the GPU: with Vulkan on Linux, Metal on macOS, Direct3D 12 or Vulkan on Windows. When a window cannot be drawn, the first one or one opened later, the app ends with exit status 1 and one line on standard error:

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

An app in a directory with `.boink` templates is built by `boink` (the `ops` flavor when the app exposes `ops`). `boink dev` runs on Blitz too (`--host=blitz`), and `scripts/package-blitz.sh` makes the SDK archive `roc-boink-blitz-VERSION-x86_64-linux.tar.gz` with a prebuilt host, for app authors who have only `roc`. Design: [docs/gpu/blitz-design.md](gpu/blitz-design.md).

An `<input type="range">` is a track and a thumb in the accent color (`accent-color`, else the text color), 129 x 16 px unless the app sizes it. Its value is the middle of `min` (default 0) and `max` (default 100) when it has none, and is clamped to them and moved to a step of `step` (default 1; `any` for no step). ArrowRight and ArrowUp add the step (a hundredth of the range with `step="any"`), ArrowLeft and ArrowDown take it away (Left and Right swap with `direction: rtl`), Page Up and Page Down move a tenth of the range, and Home and End go to the ends. A press on the track moves the thumb there, a press on the thumb takes it where it is, and the thumb then follows the pointer until the release, also outside the range. Each change sends `input` with the new value, so `bind:value` and `Html.on_input` follow; a key and the end of a drag send `change` when the value changed. A disabled range takes no key, no press and no focus. Assistive technologies see a slider with its value, minimum, maximum and step, and can set the value. What a browser does that Blitz does not: a vertical range (`writing-mode`), the tick marks of a `list`, and pointer capture (the `pointerup` and `click` at the end of a drag outside the range go to the element under the pointer).

A `<select>` is a box with the label of its selected option and an arrow, as wide as its widest option, and the list of its options opens over the window. The selected option is the one that the select's `value` names (so `bind:value` and `Html.prop_of("value", ...)` hold it also when the options come after the value), else the last option with `selected`, else the first option that is not disabled; a value that no option has selects nothing, and the box is empty. A click on the box, Space, Alt+ArrowDown, Alt+ArrowUp, F4 and Enter open the list. In the list the arrow keys, Page Up, Page Down, Home and End move the highlight, letters go to the next option whose label starts with them, the pointer highlights the row under it, and a click or Enter chooses the highlighted option; Tab chooses it and keeps the focus on the select. Escape, a click outside the list (which also reaches the page) and Alt+ArrowUp or Alt+ArrowDown close the list: with no change when the keys moved nothing, else with the option the keys moved to, as Chrome does. On the closed select, ArrowDown and ArrowRight choose the next option, ArrowUp and ArrowLeft the one before, Page Down and Page Up go three options on, Home and End to the first and the last, and letters choose the next option whose label starts with them (typed within one second they make one word). Disabled options, the options of a disabled `optgroup` and the group labels are passed over; a disabled select takes no key, no click and no focus. Each choice that changes the value sends `input`, then `change`, with the new value. Assistive technologies see a combo box with its label, the label of its selected option as the value, and its expanded state; while the list is open they see a list box with a list item for each option, the highlighted one selected. A handler that refuses a choice (gives the model back as it was) shows the model's option again, as for the other fields. The limits on Blitz: `multiple` and a `size` over 1 show the same drop-down list of one choice, not a list box (the first such select of a run is one line on standard error); after a choice there is no `click` event on the select (Chrome sends one); the list has its own look (the select's font, black on white, the highlight in blue), not the system's; the `required` constraint is not checked; on Linux a screen reader does not get a closed select's value over AT-SPI (AccessKit 0.21 does not give it), and reads the selected option only while the list is open.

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
- Escape sends `cancel` to the dialog, then closes it. A `cancel` handler cannot keep it open (the engine gives no event handler `preventDefault`), but a `keyboard` subscription that prevents Escape does: then no `cancel` comes.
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

`platforms/dvui` with `packages/dvui`: a GPU UI drawn with [DVUI](https://github.com/david-vanderson/dvui) on SDL3 on Linux, with tasks, HTTP(S), stdio and WebSockets. The platform gets bug fixes only; the Blitz platform (recipe 5) supersedes it.

```sh
tools/zig/zig build dvui-run -Ddvui -Dapp=examples/dvui/todos.roc
```

Guide: [docs/dvui/README.md](dvui/README.md) (setup, the window host, headless tool mode, tests, the SDK). Templates on DVUI: [docs/dvui/TEMPLATES.md](dvui/TEMPLATES.md).

## 7. macOS

`packages/macos` (the `Mac` vocabulary of AppKit views and its template schema), `platforms/macos` (the Roc platform, the Zig engine adapter and the Swift AppKit host). Examples: `examples/macos/` (`counter`, `counter_tpl`, `todos_tpl`, `contacts_tpl`). Templates use the macOS schema from the app's platform line, so the same `boink` compiles them; `{#await}` is an error on macOS (`AWAIT TARGET`).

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

## Outside this repo

The release bundles (README, [Release](../README.md#release)) are `roc-boink-core`, `roc-boink-html`, `roc-boink-html-widgets` (the components, alias `ui`) and the web platform: `roc-boink-web` (release host) and `roc-boink-web-check` (check host and render law), and for template apps `roc-boink-web-templates` and `roc-boink-web-templates-check`. With them:

| What | How |
|---|---|
| A hand-written web app (no `.boink` files) | The app header names the bundle URLs (`header.roc`) in place of the relative paths; build it with `roc build --target=wasm32 ...` as the README shows; host it as in recipe 1 or recipe 2, with `roc-boink-runtime.js` from the release |
| A template app | The header of `header-templates.roc`; `boink gen .`, then the same `roc build`. The app exposes `ops` (README, Release) |
| The server of recipe 2 | `examples/spa/server/main.roc` imports only basic-webserver and `http`, so it builds as it is outside the repo |
| SSR with hydration, recipe 3 | The client's platform is `roc-boink-web-templates`, the server's is basic-webserver. Client, server and the package of the page name the same `roc-boink-core` and `roc-boink-html` URLs; `boink gen --target=html lib` writes the page module, then `roc build` builds the client and the server |
