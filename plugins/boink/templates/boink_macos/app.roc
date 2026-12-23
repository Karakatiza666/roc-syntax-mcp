## A macOS (AppKit) app from a .boink template: the header, `main`, the `Mac` vocabulary,
## controls with `bind:`, a lazy table, shortcuts, timers, the appearance, HTTP and
## worker threads. Desk.boink is the template; boink compiles it into the module Desk (in .boink/app/).
## Animations are in Anims.boink.
##
## | Element | Is |
## |---|---|
## | `vstack`, `hstack`, `form` | NSStackView; `spacing`, `padding={All(n)}`, `align`, `distribution`. A `form` sends `submit` on Return or its `submit` button |
## | `box`, `scroll`, `overlay`, `divider`, `spacer`, `hover` | a filled and bordered box, a scroll view, two stacked children, a separator, flexible space, a hover sender |
## | `list` and `row` | an NSTableView: each `{#each}` item's `<row>` is one table row; `lazy` on the each mounts only the rows in sight (topic boink_lists) |
## | `text`, `image`, `asset-image`, `progress` | a label (`text-style`, `weight`, `color`, `overflow`), an SF Symbol, an image of the app's assets, a progress bar |
## | `button`, `text-field`, `text-area`, `checkbox`, `slider`, `dropdown`, `segmented` | the controls; `bind:value` (or `bind:checked`) on each that has a value |
## | `file-button`, `drop-zone`, `surface`, `shortcut` | files from a panel or a drop, a drawing surface, window shortcuts |
##
## Every element takes `width`, `height` (`Mac.Length`: `Fill`, `Fixed(n)`, `AtLeast(n)`, ...)
## and `squeeze`. Sizes are `U32` points.
app [Model, main] {
  pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-macos-FqJ1RYoGidqXMqqxwrHZjaUuUTLrFdzxRyXSLwWSXzZW.tar.zst",
  core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
  macos: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-appkit-CeJoRKejpHJJjmr8HuTRjjSBLArqQJRXwHguxLqzycNg.tar.zst",
}

# Start with `boink new my-app --platform=macos`, which writes this shape with the release's
# URLs. `boink build app.roc` links the app on Apple silicon, macOS 15 or later, with no Xcode
# (upstream's release notes); `boink check app.roc` and `roc check` also run on Linux.
#
# TRAP: the macOS platform draws from `ops` only, so `main` must name it. Without `ops` the
# app type-checks, and `boink check` passes when the directory has a .boink file, but it stops
# at the start ("This app has no template", upstream's platforms/macos/main.roc). An L3 app
# with no template lowers its own view: `ops = |ctx_for, _| Template.lower_checked(view, ctx_for)`.
#
# The platform exposes only `pf.Worker`: there is no File, Process, Clipboard or Window
# module, and the app has one window. Effects are core's `Io` tasks (`Http`, timers)
# and `ctx` effects.
import core.App
import core.View
import core.Ctx
import core.Template
import Desk

Model : Desk.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Desk.init!(args, ctx)

view : View(Model)
view = Desk.view

ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Desk.ops
