## State shared across components: the model's `shared` field, composables (Cart.roc),
## template components that bind it (CartBadge.boink), and the L3 parts `Html.Shared`,
## `Html.each_with` and `Lift.focus_shared` (Store.boink's script). Store.boink is the
## template; boink compiles it and CartBadge.boink into the modules Store and CartBadge (in .boink/app/).
##
## | Want | In a template | In L3 |
## |---|---|---|
## | State many components use | A field of the model, `shared` by convention | The `shared` field: `Lens.shared({})` |
## | A component that reads and writes it | `<CartBadge bind:cart={shared.cart} />` | A part `Html.Shared(Local, Shared)`, `{ local, shared }` |
## | A list whose items use it | `{#each}` items read and write `shared.x` directly | `Html.each_with(list, key, Lens.shared({}), item)` |
## | One scope that uses it | any element | `Lift.focus_shared(local_lens, view)` |
## | Logic declared once | A composable module: functions on the state, called with the path | The same module: functions on `Cart.In(q, r)` |
app [Model, main] {
  pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
  core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
  html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
}

# What reruns. Measured with `boink build app.roc` and the headless harness
# (`./app --boink-ui steps.txt --boink-check`; see boink_reactivity), hole and key calls of
# each step, in this order:
#   start 21
#   "+" in the template list (`p.qty = ...`, an item write)      2: its item only
#   "buy" in the template list (writes shared.cart)              17: every item of both lists,
#                                                                    the badges, the total
#   typing in the profile note (`.writes("@local")`)             2
#   "+" in the L3 list (`.writes("@local")`)                     4: its row only (18 without
#                                                                    the label: a handler with
#                                                                    no label writes both sides,
#                                                                    so every reader of `shared`)
#   "buy" in the L3 list (writes the shared side)                18
#   EUR (writes shared.currency)                                 10
#   "empty" in the header badge (a component's bind write)       15
# `labels` prints "holes 12, reading all 0". A hole `{Cart.count(model)}`, or a
# `{@render Cart.badge({})}` at the template root, reads all and adds itself to every step:
# typing in an unrelated field went from 1 call to 3 with both.
#
# The steps (SEL is a CSS selector, quoted when it has a space):
#   click "#tpl .more"
#   click "#tpl .buy"
#   expect text "header .badge" "Cart: 1empty"
#   type #note "x"
#   click "#l3 .more"
#   expect calls 4
#   labels
#   expect law
import core.App
import core.View
import core.Ctx
import core.Template
import core.TestHost
import Store

Model : Store.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Store.init!(args, ctx)

view : View(Model)
view = Store.view

ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Store.ops

# `init!` is effectful, so an `expect` cannot call it: the first model as a value.
start : Model
start = {
  shared: { cart: { count: 0, cents: 0 }, currency: "USD" },
  products: [{ id: "p1", name: "Tea", cents: 400, qty: 2 }, { id: "p2", name: "Cake", cents: 250, qty: 0 }],
  extras: [{ id: "x1", name: "Jam", cents: 600, qty: 1 }, { id: "x2", name: "Honey", cents: 900, qty: 0 }],
  profile: { note: "" },
}

# A write of the shared state from one item reaches every reader: the header badge, the
# other item's badge (both bind shared.cart) and the L3 rows. TestHost takes `view` and calls
# every hole (it shows no read sets: the counts above come from the harness).
expect {
  h = TestHost.start(view, start).fire_on("#tpl .buy", 0, "click", "")
  h.model().shared.cart == { count: 2, cents: 800 }
    and h.count("#tpl li") == 2
    and h.html().contains("Cart: 2")
    and h.html().contains("Cake: 2")
    and h.html().contains("cart: 2")
    and h.lawful()
}

# The L3 row writes both sides of its `{ local, shared }` part: the row's qty and the cart.
expect {
  h = TestHost.start(view, start).fire_on("#l3 .buy", 0, "click", "")
  m = h.model()
  m.shared.cart == { count: 1, cents: 600 } and m.extras.map(|x| x.qty) == [0, 0] and h.lawful()
}
