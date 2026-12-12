## Web-only Boink: the URL and routing, JS ports, and the shell around the wasm. Local and
## session storage is here too, though every platform has it. Web.boink is the template;
## boink compiles it into the vendored Web.roc.
##
## | Need | In a template | In a handler (`ctx`) | In a task (`io`) |
## |---|---|---|---|
## | Read the URL | `<boink:url on={\|u\| ...} />` (Back and Forward) | `ctx.current_url!(\|u\| \|m\| ...)` | |
## | Change the URL | | `ctx.push_url!` (history entry), `ctx.replace_url!` (none), `ctx.navigate!` (page load) | |
## | JS to Roc | `<boink:port name="n" on={\|v\| ...} />` | | |
## | Roc to JS | | `ctx.port_send!("n", value)` | |
## | Storage | | `ctx.storage_get!`, `storage_set!`, `storage_remove!`, `storage_keys!`, `session_*` | `io.storage_get!` and the same names, direct style |
##
## Blitz (the desktop) has no URL and no ports. A template for it that names `<boink:url>` or
## `<boink:port>` is the boink error SUBSCRIPTION ("Blitz has no URL bar"). A handler's
## `ctx.navigate!`, `push_url!`, `replace_url!` or `port_send!` compiles there and does
## nothing; the first call of each prints one line, such as
## "[host] ignored navigate!: Blitz has no URL". Storage works on Blitz too: the local area
## is a JSON file under ~/.local/share/<executable name>/ (boink-storage.json), kept across
## runs; the session area lasts one run.
##
## SSR with hydration, an SPA served by basic-webserver (deep links, 404s, a CSP) and the
## index.html that mounts the wasm are recipes 2 and 3 of the page
## roc-syntax://platform/boink/doc/recipes.
app [Model, main] {
  pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-web-E1cASZM4eu8ux99xDmnhkBM6tuMn8szn8M4EnDwLUjFu.tar.zst",
  core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-core-DXNZoNqGkGS2gBwu7WDHnqHtTLdQsRQ4udRBSgFGeYAe.tar.zst",
  html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-html-CGN9UvTpf88u9xZ4CcePzuspN4m7xbYxPWH28jphRc9q.tar.zst",
}

# The JS side, in the page's module script (runtime.js is the release's roc-boink-runtime.js):
#   import { mount } from './runtime.js';
#   const app = await mount({ wasm: './app.wasm', root: document.getElementById('app'), flags: '' });
#   app.onPort('level', (v) => console.log('level', v));   // ctx.port_send!("level", v)
#   app.sendPort('excitement', '');                        // <boink:port name="excitement">
# Values cross as strings both ways: encode JSON yourself. `mount`'s `storagePrefix` option
# names the storage area; the default is the wasm URL's path and ":", so two apps on one
# origin keep apart. Build: `boink build app.roc` (release), `boink build --check app.roc`
# (the check build; mount it with `check: true`), `boink dev app.roc` (a dev server).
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
