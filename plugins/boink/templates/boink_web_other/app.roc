## Web-only Boink: the URL and routing, JS ports, and the shell around the wasm. Typed
## storage is here too, though every platform has it. Web.boink is the template;
## boink compiles it into the vendored Web.roc.
##
## | Need | In a template | In a handler (`ctx`) | In a task (`io`) |
## |---|---|---|---|
## | Read the URL | `<boink:port name="boink.nav" on={...} />`, `Router.event`, `Router.apply` | `ctx.current_url!(\|u\| \|m\| ...)` | |
## | Change the URL | `<a href="/about">` (the router takes the click) | `Router.push!(ctx, url)` (history entry), `replace!` (none), `go!(ctx, -1)`, `load!` (page load) | |
## | JS to Roc | `<boink:port name="n" on={\|v\| ...} />` | | |
## | Roc to JS | | `ctx.port_send!("n", value)` | |
## | Storage | `<boink:persist stored={key} bind:value={field} onproblem={...} />` | `ctx.load!(key, reply)`, `store!`, `forget!`, `stored_keys!(Local)` | `io.load!(key)` and the same names, direct style |
##
## A key is `Stored.local(name, codec)` or `Stored.session(name, codec)` (core `Stored`,
## `Codec`). A router from files (`routes/[slug]/Page.boink`, `Layout.boink`) is
## `boink new my-app --routes`; recipe 1 of roc-syntax://platform/boink/doc/recipes.
##
## Blitz (the desktop) has the history too: the same `<boink:port name="boink.nav">`, links
## and `Router` commands work there (checked with boink check of this template on Blitz),
## and `--route=/about` among the app's arguments is the first entry. Any other port name is
## the boink error SUBSCRIPTION there ("`name` of `<boink:port>` is `boink.nav`"). Storage
## works on Blitz too: the local area is a JSON file under ~/.local/share/<executable name>/
## (boink-storage.json), kept across runs; the session area lasts one run.
##
## SSR with hydration, an SPA served by basic-webserver (deep links, 404s, a CSP) and the
## index.html that mounts the wasm are recipes 2 and 3 of the page
## roc-syntax://platform/boink/doc/recipes.
app [Model, main] {
  pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-web-A5QqRbdRUpsgAToPbNgZLj9KcEFUX4qXotgghrmScewg.tar.zst",
  core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-core-6K9CeJ11m8SMhoGGPrS7LT6AoXW8FjHWnUsF6frBafCf.tar.zst",
  html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-html-FvwTRcQpNQFdMLZHa8CioYKD4WXxzheJFJ1DGzcxoSBg.tar.zst",
}

# The JS side, in the page's module script (runtime.js is the release's roc-boink-runtime.js):
#   import { mount } from './runtime.js';
#   const app = await mount({ wasm: './app.wasm', root: document.getElementById('app'), flags: '' });
#   app.onPort('level', (v) => console.log('level', v));   // ctx.port_send!("level", v)
#   app.sendPort('excitement', '');                        // <boink:port name="excitement">
# Values cross as strings both ways: encode JSON yourself. `boink build app.roc` writes the
# whole site into dist/ (index.html, `_boink/boot.js`, hashed runtime, wasm and add-ons such
# as router.js); a hand-written page passes `addons: { router: () => import('./router.js') }`
# to `mount`. The storage prefix is the site's base and ":". `boink build --check app.roc`
# is the check build; `boink dev app.roc` serves the same site and reloads.
import core.App
import core.View
import core.Ctx
import core.Template
import Web

Model : Web.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Web.init!(args, ctx)

view : View(Model)
view = Web.view

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Web.ops
