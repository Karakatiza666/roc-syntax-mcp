import core.View
import html.Html exposing [attr, el, text_of]

## A composable: the cart's state, its actions and its views, declared once and used by
## every component that needs it; no parent passes it down. It lives in the model's
## `shared` field. Two kinds of function, for the two ways of using it:
##
## - On the state (`Cart.State -> ...`): for a template. Call it with the path,
##   `{Cart.total(shared.cart)}`, so the hole reads `shared.cart` only. Called with `model`
##   (`{Cart.count(model)}`) the hole reads all: boink cannot follow a function of
##   another module, so that hole runs after every handler.
## - On any record with `shared.cart` (`Cart.In(q, r)`, an open record): for an L3 view,
##   which works at the root and in any `Html.Shared` part, since both have `shared`.
Cart :: [].{
  State : { count : U64, cents : U64 }

  In(q, r) : { shared : { cart : Cart.State, ..q }, ..r }

  init : Cart.State
  init = { count: 0, cents: 0 }

  add : U64, U64, Cart.State -> Cart.State
  add = |n, cents, c| { count: c.count + n, cents: c.cents + n * cents }

  total : Cart.State -> Str
  total = |c| "${c.count.to_str()} for ${(c.cents // 100).to_str()}.${(c.cents % 100).to_str()}"

  count : Cart.In(q, r) -> U64
  count = |m| m.shared.cart.count

  ## A value with a type variable must be a function, so a view is `badge({})`.
  badge : {} -> View(Cart.In(q, r))
  badge = |{}| el("span", [attr("class", "cart")], [text_of(|m| "cart: ${Cart.count(m).to_str()}")])
}

expect Cart.count({ shared: { cart: Cart.add(2, 150, Cart.init), other: 1 } }) == 2
