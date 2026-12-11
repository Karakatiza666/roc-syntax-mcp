## The app `roc_check` wraps bare code in when the caller names the boink scope
## and the code carries no header of its own.
##
## Everything above `@user-code` is the prelude. `roc_check` appends each
## `@default` block below it only when the submitted code does not define that
## name. core and html are Boink's own layers (the platform pins the same core),
## not third-party packages.
app [Model, main] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-blitz-6V8zuEYL7do1MYbW1rQ9VrpqYS3KQZGV5NSh9J8GMhRq.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-core-BXRowEXKLkwqWwqAQW3Cm6zWyb2FL9AptfvBG9v3YHSu.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-html-RHgdgDPMCEpqZahSZkYMz6koTdqrfYXko4VwJwW1Gnk.tar.zst",
}

# Every exposed module, qualified, so a snippet that uses any of them compiles
# as submitted.
import core.App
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

# @default main
main = App.{ init!, view }

# @default init!
init! : Str, Ctx(Model) => Model
init! = |_args, _ctx| {}

# @default view
view : View(Model)
view = Html.text("")
