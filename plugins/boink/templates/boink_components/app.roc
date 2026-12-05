app [Model, init!, view, ops] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-core-8V9AD6huMLa2dmfo67jbZ6KmGLWaTePt1Z9GbYpCvawJ.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-html-47YEuY4gpcbWJDLNdkLyYAcW6RWs9iURUxgZ9XEKNA5U.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-blitz-8uB63S61QrQkhMhPMBmsCuEBtQPjw4Lzcx7j5W7ett1n.tar.zst",
}

# Components and snippets: Shop.boink (the app's template) uses the component Stepper.boink,
# a sibling file. boink compiles both (`boink check --roc=roc app.roc` takes every .boink of
# the directory), and app.roc imports only the app template. A component works through a
# scope record that the use site builds (get, over, step, modes), so its generated
# functions carry no type annotations and roc types them at the use site: a wrong `state=`
# shows up as a type error in the use site's generated code.
#
# Reactivity (`boink explain`): inside Stepper.boink every hole reads "all" and every
# handler writes "all", relative to its place. At the use site boink puts a label scope
# around it: `<Stepper state={budget} label={title} ...>` has the labels `title budget`,
# and the one in the item `items items.qty items.name`. So typing in the Note field wakes
# no Stepper hole (1 hole call, measured on the ops flavor), while typing in Title wakes the
# budget Stepper, whose prop reads title (4 calls: the field and the three Stepper holes).
# A snippet has no scope of its own: it is expanded in place, so each render has its own
# holes, and a constant argument ({label} of "Title") reads nothing.
import core.View
import core.Ctx
import core.Template
import Shop

Model : Shop.Model

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Shop.init!(args, ctx)

view : View(Model)
view = Shop.view

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Shop.ops
