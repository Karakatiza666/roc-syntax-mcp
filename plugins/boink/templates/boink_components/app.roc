app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-core-DXNZoNqGkGS2gBwu7WDHnqHtTLdQsRQ4udRBSgFGeYAe.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-html-CGN9UvTpf88u9xZ4CcePzuspN4m7xbYxPWH28jphRc9q.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.3/roc-boink-blitz-3hVnu5EaYi7m4sWQsS6r9PJXudZPhSVJkT4RJCyKEitd.tar.zst",
}

# Components and snippets: Shop.boink (the app's template) uses the component Stepper.boink,
# a sibling file. boink compiles both (`boink check --roc=roc app.roc` takes every .boink of
# the directory), and app.roc imports only the app template. A component works through a
# scope record that the use builds from its `bind:` paths (get, over, step, modes), so a
# bind of the wrong type shows up as roc's type error at the tag of the use.
#
# Reactivity (`boink explain Shop.boink`): at a use boink puts a label scope around the
# component, its binds and what its props read. `<Stepper bind:value={budget.value}
# bind:step={budget.step} label={title} ...>` has the labels `title budget.value
# budget.step`, and the one in the item `items items.qty.value items.qty.step items.name`.
# So typing in Note calls no Stepper hole, typing in Title calls the budget Stepper's, and
# a write through one bind calls only the holes that read that bind's path. A snippet has
# no scope of its own: it is expanded in place, so each render has its own holes, and a
# constant argument ({label} of "Title") reads nothing.
import core.App
import core.View
import core.Ctx
import core.Template
import Shop

Model : Shop.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Shop.init!(args, ctx)

view : View(Model)
view = Shop.view

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Shop.ops
