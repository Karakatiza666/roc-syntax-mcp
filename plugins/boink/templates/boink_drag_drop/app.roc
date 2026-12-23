## Drag and drop: reordering elements with the pointer, and files dropped from the OS.
## Board.boink is the template (this Blitz app); the same template builds on the web platform.
## Its drag was run headless on Blitz (`./app --boink-ui`, the `drag` step):
##   drag li @0 0.5 0.5 0.5 2.5      # alpha, beta, gamma -> beta, gamma, alpha
##
## | Frontend | Element drag | Files from the OS |
## |---|---|---|
## | web, Blitz | pointer events with `|capture` (Board.boink) | a drop on `<input type="file">` |
## | DVUI | `Dvui.reorder` | `Dvui.on_picked` or `Dvui.on_files` on any box |
## | macOS | pointer events with `|capture` (the host sends them since 0.0.4) | `<drop-zone onfiles={...}>` |
app [Model, main] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
}

# TRAP: the HTML drag events (`draggable="true"`, `ondragstart`, `ondragover|prevent`, `ondrop`
# on any element) compile on both platforms, but they are no way to move things. The Blitz host
# never sends them (it sends only a file input's `drop`, platforms/blitz/host/src/ui.rs), and
# on the web the payload carries no DataTransfer, only the target's value or "" (runtime.js).
# Use pointer events, as Board.boink does.
#
# DVUI (roc-boink-dvui-platform and roc-boink-dvui), L3, checked with roc check:
#   Dvui.reorder([], Lens.new(|m| m.order, |m, f| { ..m, order: f(m.order) }), |s| s, Dvui.label([], [Dvui.text_of(|s| s)]))
# a keyed list whose items the user drags by a handle; the host sends the move and the list
# behind the lens is written. Files dropped from the OS go to the innermost node under the
# pointer that has a drop prop, as handles or as paths, and the window takes the rest:
#   Dvui.column([Dvui.on_picked(|got, m| { ..m, files: m.files.concat(got.files) })], [...])
#   Dvui.column([Dvui.on_files(|paths, m| { ..m, paths: m.paths.concat(paths) })], [...])
#   Dvui.on_files_dropped(|paths, m| ...)
#
# macOS (roc-boink-macos and roc-boink-appkit), a template, checked with boink check:
#   <drop-zone padding={All(18)} onfiles={|e| files = files.concat(Ctx.picked(e).files)}>
#     <text>Drop files here</text>
#   </drop-zone>
# A dashed outline around one child; `types` (comma-separated extensions) limits what it takes.
# `Ctx.picked(e)` gives `{ files, refused }`, the same handles as a file button
# (boink_upload). macOS has no element drag.
import core.App
import core.View
import core.Ctx
import core.Template
import Board

Model : Board.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Board.init!(args, ctx)

view : View(Model)
view = Board.view

ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Board.ops
