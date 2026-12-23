## The widgets of the DVUI platform in a .boink template: layout, buttons, text entry,
## checkboxes and toggles, sliders, selects, radio groups, tabs, scrolling lists and a file
## chooser. Widgets.boink is the template; boink compiles it into the module Widgets (in .boink/app/).
## DVUI is frozen upstream: bug fixes only, and Blitz replaces it. New desktop apps use Blitz.
##
## | Element | Binds | Note |
## |---|---|---|
## | `window` | | `title`, `size="W H"`; the root |
## | `column`, `row`, `flow`, `grid`, `stack`, `scroll` | | `pad`, `gap`, `align`, `width="fill"`; `scroll axis="y"` |
## | `label`, `button` | | text in the element; `fg` (not `color`) colors text |
## | `text_input`, `text_area` | `bind:value` (Str) | `onsubmit` on Enter, `placeholder` |
## | `checkbox`, `toggle` | `bind:checked` (Bool) | |
## | `slider`, `range` | `bind:value` (F64) | `min`, `max`, `step` |
## | `select`, `radio_group` | `bind:selected` (Str) | children `<option key="k">Caption</option>` |
## | `tabs` | `bind:selected` (Str) | children `<tab key="k">Title</tab>` |
## | also | | `dialog`, `popover`, `menu_bar`, `menu`, `menu_item`, `expander`, `split`, `table`, `tree_view`, `progress`, `image`, `icon`, `toasts`, `color_picker` |
##
## Build: `boink new my-app --platform=dvui` writes a starter. `boink build app.roc` makes the
## window app (13 MB, SDL inside); `boink build --headless app.roc` makes a command-line app
## with no window (2.5 MB). Both run a step script with no display:
##   ./app --boink-test steps.txt
## with lines such as `type #new "milk"`, `key enter`, `toggle checkbox`, `pick tabs settings`,
## `slide slider 0.25`, `pick select kiwi`, `fire #pick picked "7\t12\ttext/plain\tnotes.txt"`,
## `expect count checkbox 1`, `expect attr window title "Widgets (0 left)"` and
## `expect model "files: [\"notes.txt\"]"`. The render law is checked after each event.
app [Model, main] {
  pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-dvui-platform-DR6hNKGi23u8gpLx5qqVVqQD5L2GP49CdH3tAai5WriP.tar.zst",
  core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
  dvui: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-dvui-GPoeTVFmZuyFWW2H4x1mzrPGb4mzC8WM28XgLou9n8Cb.tar.zst",
}

import core.App
import core.View
import core.Ctx
import Widgets

Model : Widgets.Model

# No `ops`: the DVUI target lowers the template into `view` (its schema's `.lowering = .view`),
# with the read and write labels inside, and the platform reads no optional field of `main`.
main = App.{ init!, view }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Widgets.init!(args, ctx)

view : View(Model)
view = Widgets.view
