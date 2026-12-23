# Writing a Boink platform (host)

A Boink platform takes the app's `view : View(Model)`, lowers it to template ops, and runs
those ops on a native UI. It then routes events back to handlers and answers effects. Most of
a platform is Zig (or Rust, or Swift), not Roc. This page states the contract. For the other
half, the vocabulary package and its `boink.zon` template schema, see the `boink_frontend`
topic. Paths are those of the Boink source tree.

## The four parts

| Part | Language | Where (Blitz as the example) |
|---|---|---|
| The Roc platform module: `requires`, `provides`, `hosted`, the lowering of `view` | Roc | `platforms/blitz/main.roc`, `Host.roc` |
| The shared engine, instantiated over your comptime host type `H` | Zig | `hostlib/engine/engine.zig`, an adapter in `platforms/blitz/engine/engine.zig` |
| The applier of the op stream: create, clone, write holes, move, remove | your UI's language | `platforms/blitz/host/src/` (Rust, Blitz) |
| Event routing and effects: `dispatch`/`fire` into the engine, `Host.call!` answers | Zig plus your language | `router.rs`, `tasks.rs`, `ui.rs` |

`hostlib/engine/README.md` ("Add a target") gives the order. Choose an output (`.html` or
`.tree`), write `H` and instantiate `Engine(H)`, write the applier, route events, then write
the effects ("the largest part"). Then write a vocabulary and a schema. Check the result
against `View.render` and `TestHost`.

A schema is not read at run time. boink embeds every `boink.zon` when boink itself is built
(`zig/boink/src/schema.zig`, decision O3 of `docs/BOINK_SCHEMA.md`), and the released boink
has the targets html, dvui, macos, blitz, android and ios only. A new template target is therefore a boink
build with your schema added to the list of `addModules` in `zig/boink/build.zig` and to
`targets` in `schema.zig`. Without `--target`, boink picks the schema from the app's platform
line: a path in a `.platforms` directory, or a URL of Boink's own release, by the bundle's
name (`roc-boink-web-HASH.tar.zst` is html; `-blitz-`, `-macos-`, `-android-`, `-dvui-platform-`). Any
other URL gets html, so pass `--target` for a platform of your own.

## 1. The Roc side

Every Boink platform requires the same app contract, one value of core's `App`:

```
platform ""
	requires {
		[Model : model] for main : App(model)
	}
	exposes [Args, Clipboard, Desktop, File, Process, Task, Timer, WebSocket, Window]
	packages { core: "../../packages/core/main.roc", ws: "...", roc: "nightly-2026-12-16-0107675" }
	provides { "roc_init": init_for_host!, "roc_view": view_for_host, "roc_render": render_for_host, ... }
	hosted { "roc_call": Host.call!, "roc_write": Host.write!, "roc_settle": Host.settle!, ... }
```

This is the Blitz header (`platforms/blitz/main.roc:11-57`), abridged. `App(model)`
(`packages/core/App.roc`) is `{ init!, view, ops ?:, keep ?:, dev ?: }`, and an app gives it
as `main = App.{ init!, view, ops }`. The rules:

- **The same `core`.** The platform, `html` and the app must name the same `core` path or URL,
  or there are two nominal `View` types (Blitz `main.roc` packages comment).
- **`init!` gets a `Str`.** On Blitz it is the command-line arguments, joined by newlines.
- **`view_for_host` lowers the view once.** It calls a `Template` lowering with `ctx_for` (the
  `Ctx` of a block handle). Blitz and dvui call
  `Template.lower_await_checked(view, ctx_for, settle_for!, settle_roots)`. Web calls
  `lower_await`. The `_checked` variants report an item action outside its list as op 15.
  `Template.lower_settle(view, ctx_for, settle!)` is the lowering whose `settle!` gets the
  settled part as a `View` rather than a table: the settle of a template's `ops`, and of a
  plain view that a template mounts with `{@render}`.
- **`render_for_host`** is `View.render`: the static page that the render law checks against.
- **Optional fields, one `main.roc`.** The platform reads each optional field with
  `main.?field`, which gives `Ok(x)` or `Err(MissingField)`, and the compiler drops the code of
  a field the app does not give:
  - `ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)`. A `.boink` app
    gives it, with read and write sets, and `view_for_host` uses it instead of lowering
    `view` (`match main.?ops { Ok(ops) => ..., Err(MissingField) => Template.lower_await_checked(main.view, ...) }`).
  - `keep : Ctx.Keep(Model)`, the model kept across a dev rebuild.
  - `dev : {}`, which `boink dev` writes into its copy of the app, so the dev-mode code is
    linked only then.

  The fields are optional (`?:`), not defaulted (`??`): on the pinned nightly a defaulted
  field crashes the compiler for an app that leaves it out (upstream compiler bug 17). Blitz,
  DVUI and macOS read all three (a DVUI template gives no `ops`: its target lowers into
  `view`); macOS requires `ops`. The web platform reads `ops` and `keep`; its check and
  dev stages are whole platforms in `check/` and `dev/` of its bundle, which boink swaps
  in with `--replace-dep`.
- **`Host.roc` is the hosted side.** Its shape depends on how effects are answered (section 4):
  - Blitz and dvui use fiber-task primitives (`call!`, `write!`, `start!`, `spawn!`,
    `cancel_key!`, `settle!`).
  - Web has one hosted function for each JS feature, each with a boxed reply.
  - macOS has `timer!` and `fail!` (which answers status 0) with boxed replies, plus the
    fiber-task primitives (`call!`, `write!`, `start!`, `settle!`).

## 2. The engine and the host type `H`

`pub fn Engine(comptime H: type) type` (`hostlib/engine/engine.zig:77`). The interface is the
header comment at `engine.zig:14-68, and the optional `lazy` hook of a lazy `{#each}``. `H` provides the following:

| Group | Declarations |
|---|---|
| Roc types | `RocStr`, `Callable`, `EnvList`, `KeyList`, `BoolList`, `CallArg`, `PairArg`, `RocTemplate`, `Op`, `Model` (a `usize` on wasm32, a box natively), `no_model`, `no_ev`, `roc_host`, `gpa` |
| Roc calls | `box`, `increfModel`, `slice`, `strOf`, `rocStr`, `dropStr`, `dropKeys`, `callErased` |
| Errors | `oom()` and `fail(msg)`. Both are noreturn |
| Options | `output` (`.html` or `.tree`), `gates` (false compiles a gate as its child), `debug`, `check_default`, `style_groups`, `mount_writes_false`, `empty_str`, `hint_shape`, `hint_gate`, and the optional `sets` (`@hasDecl(H, "sets") and H.sets`) |
| Output | `sendTemplate(ti, t)` (once, before the first clone), `clone(ti, base, before)`, `writeHole(node, hole, value, flag)`, `writeStyle` (with style groups only), `on(i, handler, k)`, `sub(i, sub, k)`, `unsub(i, k)`, `move(i, before)`, `remove(i)`. A `before` of NONE means the end of the root |
| Animation (optional, found with `@hasDecl`) | `intro`, `leave`, `onLeave`, `revive`, `flip`, and the call-back `left(handle)` |
| Hooks | `lowered`, `onFree`, `actStart`, `actEnd`, `refreshed` and others. An empty or inline hook costs nothing |
| Await (optional) | `startAwait(bh, f, arg)` |

There is one engine per process. Each host instantiates it once:

| Host | Instantiation | Location |
|---|---|---|
| Web | `Engine(Web)` | `platforms/web/host/host.zig:355` |
| Blitz | `Engine(Native)` | `platforms/blitz/engine/engine.zig:390` |
| DVUI | `Engine(Desk)` | `platforms/dvui/host/engine/engine.zig:98` |
| macOS | `Engine(H)` | `platforms/macos/engine/adapter.zig:343` |

DVUI's `Desk` (`engine.zig:106`) is the smallest complete `H` to copy.

**What `sets` gives.** With `sets` on, the engine keeps a bit for each read path and a mask for
each write set (`compile.zig` `pathSet`, `writeMask`). After a write, it skips every hole whose
read bits the mask misses. Without sets, every write refreshes everything its scope reaches.
That is still correct, only slower. Labels then change nothing, as in TestHost.

## 3. The applier

The engine compiles the Roc op list (`Template.Op`, codes in `packages/core/Template.roc:20-64`)
into templates. It then emits node operations. The web buffer (`platforms/web/host/ops.zig`)
numbers them:

```
TEMPLATE=1 CLONE=2 TEXT=3 ATTR=4 PROP=5 BOOL=6 ON=7 MOVE=8 REMOVE=9
SUB=10 UNSUB=11 INTRO=12 LEAVE=13 REVIVE=14 FLIP=15 LAZY=16
```

A block handle is a `Template.Block`, a `U64`: the slot index in the low 32 bits and a generation above.
The web buffer carries it as two words, low then high; the native records have a 64-bit field.
For example, `ON` carries the node, the event, the block handle and the handler index.
`MOVE` carries first, last and before, and `REMOVE` carries first and last. The applier keeps
a table from node index to native widget, and applies each op in that order.

The hosts deliver the ops in different ways:

- **Blitz** reads a buffer after each engine call ("never a call into Rust per op"). macOS
  does the same, with its own record codes (`platforms/macos/engine/ops.zig`).
- **DVUI** calls a sink directly from `H` (`template`, `clone`, `text`, `attr`, `on`, `sub`,
  `unsub`, `move`, `remove`).

The hole names and kinds (`Hole(11|12|13|14, name, ...)`), the tag names and the event names
are the vocabulary's contract. The engine does not interpret them. Kind 12, live state, is
written only when it differs from what the widget holds.

## 4. Events and effects

**Routing.**

1. `ON` tells the applier which (block handle, handler index) a widget event belongs to.
2. On a native event, call the engine's dispatch with that pair and the event data string.
   - Web: `dispatch(bh, hi, ptr, len)`.
   - Blitz: `boink_engine_dispatch`.
   - macOS: `boink_engine_dispatch`.
   - DVUI: `dispatch`, which calls `Core.runActs`.
3. Subscriptions use `fire(bh, sub_index, data)`.
4. A handle carries a generation. An event for a block that is gone is dropped
   (`liveBlock(bh) orelse return false`).
5. The event data is a string whose format the frontend defines. Html uses these: a scroll
   event is "TOP HEIGHT", a checkbox gives "true" or "false", and a key subscription sends
   key, code and flags separated by tabs.

**Handlers.**

- A handler is `On(event, mode, Pure(...) | With(...))` (`packages/core/Attr.roc:31`).
- The mode bits are: 1 list, 2+1 select, 4 shape (no kept item changes), 8 drop self.
- The op code is 20 + mode.
- A `With` handler gets the `Ctx` of its block from the platform's `ctx_for`.
- Write labels follow the event name after a space. `Attr.writes` gives "click draft todos",
  and boink's view lowering (`.lowering = .view`, dvui) gives "click /todos". On the ops
  lowering, boink puts the sets in each op's `b` instead, as masks over a label table (op 7
  with `n` 2), and the event is bare.
- The engine (`compile.zig`) splits the labels off, so the applier sees the bare event. A
  host without `sets` compiles a label table, a label scope (op 7 with `n` 1) or a stored
  mark (`a` "=") as its child (`compile.zig` `node`).

**Effects.** A `Ctx` is three functions (`packages/core/Ctx.roc:13-34`):

| Function | Carries |
|---|---|
| `send!` | `Reply(effect, k)`, where the effect is one of Http, HttpFile, Timer, `Call(kind, num, text, bytes)`, or `Task(...)` |
| `say!` | Effects with no reply: 1 cancel, 2 log, 3 navigate, 4 push URL, 5 replace URL, 6 port, 7 show modal, 8 close modal, 9 focus, 10 edit |
| `access!` | Reads or writes the model at a block: mode 0 now, 1 at the end of the scope, 2 read only |

There are two ways to answer them:

- **Web and macOS** have one hosted function for each effect. The boxed reply runs at reply
  time, only if the block is still mounted.
- **Blitz and dvui** turn every reply effect into a task. Tasks run on fibers, and every `Io`
  operation is `Host.call!(kind, n, text, bytes)`. The reply is
  `{ status, num, text, body }`. Status 2 means canceled for every kind that waits.

The `Io.call!` kinds are tabulated in `docs/gpu/DESIGN.md:837-877`: 1 HTTP, 2 sleep, 5 now, 11 print, 12 cancel a key, files 30-38, desktop 40-47, processes 50-56, storage 70-73, picked files 80-84, and WebSocket 20-28 through `Host.ws!`. `Await.wait!` kind 100 + k maps to `Host.call!` kind k on Blitz.

A task belongs to a block. Freeing the block cancels the task and the children it started
with `io.run!`. The host must enforce this: a canceled task never writes. An await block
(op 17) has the same rule. Its settle replaces the pending block with the settled part, which
the platform lowers with `Template.settled_await(_checked)`.

## 5. The worked examples

| Platform | Status | Host | Frontend | Notes |
|---|---|---|---|---|
| `web` (`roc-boink-web`: the release platform at its root, the check and dev platforms in `check/` and `dev/`) | Released | Zig compiled to wasm32 (`platforms/web/host/`), plus `www/runtime.js` (the DOM applier and the JS effects) | `html` | One hosted function for each JS feature. Tasks need JSPI |
| `blitz` (`roc-boink-blitz`) | Released. It supersedes dvui | Rust with Blitz (winit, Vello on wgpu) applies the ops. The engine is a Zig static library (`platforms/blitz/engine/`) | `html` (its own target `blitz`, which refuses what the host cannot do), with `ui` components | Fiber tasks, `Host.call!`. Prebuilt `libhost.a` for x64 and arm64 glibc and x64 mingw in the bundle. One prebuilt host links every app; dev mode is linked only into an app whose `main` has `dev` |
| `dvui` (`roc-boink-dvui-platform`, package `roc-boink-dvui`) | Released, and frozen since 2026-11-21: bug fixes and the template-target work only | Zig on DVUI/SDL. `Desk` is its `H`. The bundle's root is the window platform; `headless/` is a headless one (`boink build --headless`) | `dvui` | Lowers `view` at run time (schema `.lowering = .view`) and reads no optional field of `main` |
| `macos` (`roc-boink-macos`, listed in `manifest-macos.json`) | Released for Apple silicon, macOS 15 or later | A Zig adapter (C ABI `boink_engine_*`) plus a Swift host over AppKit views (`platforms/macos/host/`) | `macos` (`Mac`) | Requires `ops`, even for L3 apps: `ops = \|ctx_for, _\| Template.lower_checked(view, ctx_for)`. Timers, log, `Io` tasks and HTTP |
| `android` (`roc-boink-android`) | Released (arm64-v8a, x86_64) | The engine as a static library behind JNI, and a Kotlin host on Compose (`platforms/android/host/`). The app is an archive of a glibc target that `android/apk.sh` links | `mobile` (`Mobile`, target `android`) | Requires `ops`. The wire is `packages/mobile/boink_mobile.h`, version 1 |
| `spec` | A test platform, with no release | Zig (`platforms/spec/host/main.zig`) | any | Runs a web app headless with `roc build --replace-dep ./platforms/web/main.roc ./platforms/spec/main.roc`. It provides only `roc_spec_main` |

## 6. Checking a new platform

The render law is the test. After any sequence of events, the live tree must print the same as
`View.render(view, model)`. TestHost (`packages/core/TestHost.roc`) is the pure reference host:

- `start`, `fire_on`, `html` and `lawful` give the expected tree after each step.
- `evals` and `writes` give the number of hole calls and writes.

Drive your host with the same steps and compare. A host with `sets` must also keep the
promises that labels make: the check host reports "broken promise: read set" when a write
changed a hole that its labels missed.
