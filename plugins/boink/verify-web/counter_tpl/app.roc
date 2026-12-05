## The app under test of templates/boink_playwright: a template app on the web platform
## (roc-boink-web). Build: boink gen . && roc build --opt=speed --target=wasm32
## --wasm-memory=0 --wasm-stack-size=1048576 --output=site/app.wasm app.roc
app [Model, init!, view] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-web-EDqfmbW88TyuTZ2NfvvYMPDzKzw5dPfqDCcnLGf1Pm9k.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-core-8V9AD6huMLa2dmfo67jbZ6KmGLWaTePt1Z9GbYpCvawJ.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-html-47YEuY4gpcbWJDLNdkLyYAcW6RWs9iURUxgZ9XEKNA5U.tar.zst",
}

import core.View
import core.Ctx
import Counter

Model : Counter.Model

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Counter.init!(args, ctx)

view : View(Model)
view = Counter.view
