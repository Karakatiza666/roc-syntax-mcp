import core.View
import html.Html

# The data of the tree. `is_eq : _` derives `==`: `{@render e}` keeps the values it reads and builds
# the view again only when one differs. Without it roc says "missing method" at the `{@render}`
# ("a method named is_eq"). `{@render e key={k}}`, with a Str that changes with the data, needs no `==`.
Tree := [Leaf(Str), Dir(Str, List(Tree))].{
	is_eq : _

	view : Tree -> View({})
	view = |t|
		match t {
			Leaf(name) => Html.el("li", [], [Html.text(name)])
			Dir(name, kids) => Html.el("li", [Html.class("dir")], [Html.text(name), Html.el("ul", [], kids.map(view))])
		}
}
