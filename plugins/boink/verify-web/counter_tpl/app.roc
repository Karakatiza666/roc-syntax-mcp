## The app under test of templates/boink_playwright: a template app on the web platform
## (roc-boink-web). Build: boink build --opt=speed --target=wasm32
## --wasm-stack-size=1048576 --output=site/app.wasm app.roc
app [Model, main] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-web-A5QqRbdRUpsgAToPbNgZLj9KcEFUX4qXotgghrmScewg.tar.zst",
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-core-6K9CeJ11m8SMhoGGPrS7LT6AoXW8FjHWnUsF6frBafCf.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-html-FvwTRcQpNQFdMLZHa8CioYKD4WXxzheJFJ1DGzcxoSBg.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Counter

Model : Counter.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Counter.init!(args, ctx)

view : View(Model)
view = Counter.view

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Counter.ops
