## The app `roc_check` wraps bare code in when the caller names the boink scope
## and the code carries no header of its own.
##
## Everything above `@user-code` is the prelude. `roc_check` appends each
## `@default` block below it only when the submitted code does not define that
## name. core and html are Boink's own layers (the platform pins the same core),
## not third-party packages.
app [Model, init!, view] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-blitz-8uB63S61QrQkhMhPMBmsCuEBtQPjw4Lzcx7j5W7ett1n.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-core-8V9AD6huMLa2dmfo67jbZ6KmGLWaTePt1Z9GbYpCvawJ.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-html-47YEuY4gpcbWJDLNdkLyYAcW6RWs9iURUxgZ9XEKNA5U.tar.zst",
}

# Every exposed module, qualified, so a snippet that uses any of them compiles
# as submitted.
import html.Html
import html.Anim
import core.View
import core.Ctx
import core.Lens
import core.Lift
import core.Io
import core.Await
import core.Attr
import core.Out
import core.Remote
import core.Template
import core.Writer
import core.Motion
import core.AnimSpec
import pf.Args
import pf.Clipboard
import pf.Desktop
import pf.File
import pf.Process
import pf.Task
import pf.Timer
import pf.WebSocket
import pf.Window

# @user-code

# @default Model
Model : {}

# @default init!
init! : Str, Ctx(Model) => Model
init! = |_args, _ctx| {}

# @default view
view : View(Model)
view = Html.text("")
