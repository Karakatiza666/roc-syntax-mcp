## Choosing and reading files: a file input in a template, the picked file as a handle,
## and reads, hashes, saves and uploads through `ctx` and `Io`. Upload.boink is the template
## (this Blitz app); the same template builds unchanged on the web platform. DVUI and macOS
## pick files with their own elements, below.
##
## | Frontend | Pick | Drop | Payload |
## |---|---|---|---|
## | web, Blitz | `<input type="file" onchange={...}>` | a drop on the input picks the file | one file: `Ctx.picked(e)` |
## | DVUI | `Dvui.file_button(caption, [Dvui.on_picked(...)])` | `Dvui.on_picked` on any box | many: `{ files, refused }` |
## | macOS | `<file-button multiple="true" onfiles={...}>` | `<drop-zone onfiles={...}>` | many: `Ctx.picked(e)` |
##
## Every frontend gives the same handle, `Ctx.FileInfo`, and the same reads: `ctx.read_file!`,
## `read_file_text!`, `read_file_range!`, `digest_file!`, `save_copy!`, `file_url!` (web
## `blob:`, desktop `file://`) and `release_file!`, or their `Io` twins in a task
## (`io.read_file!` and the rest).
app [Model, main] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
}

# The web (roc-boink-web): this template as it is. To send the file to a server with no read
# into Roc (web and macOS), a handler starts the request as a task (`ctx.post_file!` is gone):
#   ctx.run!(Http.post("/upload").header("x-file-name", file.name).file_body(file.id).task(Http.response, |r| |m| ...))
# Upload progress: `req.open!(io)` and `t.collect!(want, report!)` (web and Blitz; macOS and
# DVUI answer a network error, `Http.open!` is not there yet).
# L3 (no template) reads a file input with `Html.on_file(|info, m| ...)` or `Html.on_file_with`.
#
# A path on disk instead of a handle (Blitz): `File.pick_open!(io, title, filters)` in a task
# gives `Picked(path)` for `File.read!` (boink_desktop_effects). Use it for files the app reads
# again later by path; use the file input for a file the user hands over once.
#
# DVUI (roc-boink-dvui-platform and roc-boink-dvui), L3, checked with roc check:
#   Dvui.file_button("Choose files…", [Dvui.on_picked(|got, m| { ..m, files: m.files.concat(got.files) })])
#   Dvui.column([Dvui.on_picked(|got, m| ...)], [...])     # a box that takes dropped files
#   Dvui.on_files(|paths, m| ...)                          # the same drop, as OS paths
# The chooser picks several files. A drop goes to the innermost node with `on_picked` or
# `on_files` under the pointer; `Dvui.on_files_dropped(|paths, m| ...)` takes the rest.
#
# macOS (roc-boink-macos and roc-boink-appkit), a template, checked with boink check:
#   <file-button multiple="true" types="txt,md" onfiles={|e| {
#     got = Ctx.picked(e)
#     files = files.concat(got.files)
#     refused = refused + got.refused
#   }}>Choose Files…</file-button>
#   <drop-zone padding={All(18)} onfiles={|e| files = files.concat(Ctx.picked(e).files)}>
#     <text>Drop files here</text>
#   </drop-zone>
# `types` is comma-separated extensions. `refused` counts the files past the host's 64.
import core.App
import core.View
import core.Ctx
import core.Template
import Upload

Model : Upload.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Upload.init!(args, ctx)

view : View(Model)
view = Upload.view

ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Upload.ops
