## The app under test of templates/boink_playwright: a template app on the web platform
## (boink-signals). Build: boink gen . && roc build --opt=speed --target=wasm32
## --wasm-memory=0 --wasm-stack-size=1048576 --output=site/app.wasm app.roc
app [Model, init!, view] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/signals-CV127ZocpaCoWPRxzzttb5XCwYFA4vUmTy6PoK7AA7yL.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/core-EdJmV8RtBJ6Rf7c29mESDitDXYiPWiX916wDTWEhUTM5.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/html-Cu236p2Trd3wDg6uabutK4eoWaWsbsmNhWCtczALzoNw.tar.zst",
}

import core.View
import core.Ctx
import Counter

Model : Counter.Model

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Counter.init!(args, ctx)

view : View(Model)
view = Counter.view
