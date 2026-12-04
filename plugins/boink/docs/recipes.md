# Recipes: ways to deploy a Boink app

A Boink app is three layers plus the app's own code. The app code (its `Model`, `init`, `view`, handlers and `.boink` templates) imports only the core and a vocabulary package, never a platform, so the same code can run under several platforms. The platform is the one line of the app header that decides where it runs.

| Layer | Package | Role |
|---|---|---|
| 1, platform | `platforms/web` (browser, wasm), `platforms/desktop` (Blitz), `platforms/dvui`, `platforms/macos`, `platforms/spec` (tests) | Runs the app: the host, effects, events |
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
| [5. Desktop on Blitz](#5-desktop-on-blitz) | a native window | none | desktop, core, html |
| [6. Desktop on DVUI](#6-desktop-on-dvui) | a native window (GPU) | none | dvui, core, dvui vocabulary |
| [7. macOS](#7-macos) | a native window (AppKit) | none | macos, core, macos vocabulary |
| [8. Joy with `Cont`](#8-joy-with-cont-reference) | the browser | Joy's dev server | the Joy reference |
| [9. Tests: TestHost and specs](#9-tests-testhost-and-specs) | none (a model) | none, or a test server | core; the spec runners |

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

`boink dev` keeps the model across a reload when the app exposes `keep`, and applies a change of markup only with no build ([TEMPLATES_DESIGN.md](TEMPLATES_DESIGN.md) 12.1).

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
  specs/*.scm        the deploy specs (recipe 9)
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
  specs/*.scm        the deploy specs (recipe 9)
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
</head><body><div id="app">BODY</div>
<script type="application/json" id="boink-flags">"S as a JSON string literal"</script>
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
| Valid HTML nesting in the view | The HTML parser changes invalid nesting (a `div` in a `p`); the page then mounts from the templates. The check build reports it in `app.promises` |
| Hydration checks the element structure and the text. Attribute values are set again by the client | An attribute difference does not show in the DOM; check the raw response body (recipe 9) |
| The client may be the check or the release flavor | Hydration reads only the first update's op stream, not a static render in the wasm |

### XSS

Request data reaches the page only through `Html.render` and the flags element.

| Place | Rule |
|---|---|
| Text and attribute values | `Html.render` escapes text (`&`, `<`, `>`) and attribute values (also `"`). Every attribute is double-quoted, so `'` needs no escape |
| The text of `style` and `script` elements | Printed raw, with no escape. Never put request data in a `style` or `script` child |
| `on*` attributes, `srcdoc` | Never from request data |
| URL attributes (`href`, `src`, `action`, `formaction`, SVG `href`) | Escaped, but a `javascript:` URL is still a URL: check the scheme of a URL that comes from the request |
| `style:` values | Escaped as an attribute, but CSS from the request can still inject (`;`, `url(...)`) |
| The shell (`<title>`, anything outside `Html.render`) | The shell's own: escape it yourself |
| The flags element | `script_json` above |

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

`platforms/desktop`: the same engine and core with an HTML and CSS renderer ([Blitz](https://github.com/DioxusLabs/blitz)) in a native window. A desktop app uses `packages/html` as its vocabulary, so its view is written as for the web; only the platform line of the header differs. Examples: `examples/desktop/`.

```sh
scripts/desktop.sh host                            # the host library (Rust and Zig) for this machine
scripts/desktop.sh build examples/desktop/counter.roc   # build an app, print the binary's path
scripts/desktop.sh run examples/desktop/todos.roc       # build an app and open it in a window
```

An app in a directory with `.boink` templates is built by `boink` (the `ops` flavor when the app exposes `ops`). `boink dev` runs on the desktop too (`--host=desktop`), and `scripts/package-desktop.sh` makes an SDK archive with a prebuilt host, for app authors who have only `roc`. Design: [docs/gpu/blitz-design.md](gpu/blitz-design.md).

## 6. Desktop on DVUI

`platforms/dvui` with `packages/dvui`: a GPU UI drawn with [DVUI](https://github.com/david-vanderson/dvui) on SDL3 on Linux, with tasks, HTTP(S), stdio and WebSockets. The platform gets bug fixes only; the Blitz desktop (recipe 5) supersedes it.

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

## 8. Joy with `Cont` (reference)

`reference/joy/` is a fork of the [Joy](https://github.com/niclas-ahden/joy) platform with its host in Zig (`reference/joy/UPSTREAM.md`), and `reference/cont/` is `Cont`, Shpadoinkle continuations as the `Msg` of a Joy app. `reference/calculator/` is an app on it. Joy re-renders and diffs; it is kept as a reference for sizes and behavior, not as a Boink target.

```sh
tools/zig/zig build apps                           # also the Joy examples into reference/joy/build/speed/
(cd reference/joy && node www/serve.mjs 8787 speed)   # http://localhost:8787/counter/
node --test reference/calculator/check.mjs         # the calculator's Node harness
```

## 9. Tests: TestHost and specs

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

The release bundles (README, [Release](../README.md#release)) are `boink` (core), `boink-html`, `boink-signals` (the web platform, release host) and `boink-signals-check` (check host and render law). With them:

| What | How |
|---|---|
| A hand-written web app (no `.boink` files) | The app header names the bundle URLs from `urls.txt` in place of the relative paths (README, Release); build it with `roc build --target=wasm32 ...` as the README shows; host it as in recipe 1 or recipe 2, with `runtime.js` from the release |
| The server of recipe 2 | `examples/spa/server/main.roc` imports only basic-webserver and `http`, so it builds as it is outside the repo |
| Template apps, recipe 3 | Built from a checkout of this repo: `scripts/roc-build-app.sh` and `scripts/ssr.sh` pick the platform flavor that runs a template's op list, which the release bundles do not carry |
