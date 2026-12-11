import core.View
import core.Attr
import core.Ctx
import core.Lens
import core.Lift

## A vocabulary is a namespace of functions, `X :: [].{ ... }` with no data. The `View` type
## and its methods stay in core, so the app, the vocabulary and the platform share one
## nominal `View`. A vocabulary draws nothing: its tags, hole names and event names are a
## contract with a platform's applier, and boink.zon must list the same names.
Gauge :: [].{

	## A look type with its encoder, which the schema's `.typed` entry names. The words the
	## encoder returns are the schema's `.words`, so `color="red"` and `color={Red}` agree.
	Color : [Green, Amber, Red]

	color_word : Color -> Str
	color_word = |c|
		match c {
			Green => "green"
			Amber => "amber"
			Red => "red"
		}

	# Elements: `View.node`, never `View.el`. `View.el` applies an HTML rule: it puts the rows
	# of a "table" in a "tbody". `View.node` builds the element as you give it.
	panel : List(Attr(s)), List(View(s)) -> View(s)
	panel = |attrs, kids| View.node("panel", attrs, kids)

	dial : List(Attr(s)) -> View(s)
	dial = |attrs| View.node("dial", attrs, [])

	meter : List(Attr(s)) -> View(s)
	meter = |attrs| View.node("meter", attrs, [])

	label : List(Attr(s)), List(View(s)) -> View(s)
	label = |attrs, kids| View.node("label", attrs, kids)

	# Static attributes are `Static(name, value)`. They are free: they are not a hole.
	title : Str -> Attr(s)
	title = |t| Static("title", t)

	# A hole is `Hole(kind, name, text fn)`. Kinds: 11 attribute, 12 live state (a value the
	# user edits, written only when it differs from the widget's), 13 flag ("" is false,
	# "1" true), 14 style. `View.str_fn`/`View.flag_fn` lift `s -> Str`/`s -> Bool` to the
	# `(s, env, depth)` shape. The kinds must be the schema's `.holes` and `.live_value`, or
	# a template and an L3 view of the same widget send different ops.
	value_of : (s -> U64) -> Attr(s)
	value_of = |f| Hole(12, "value", View.str_fn(|s| f(s).to_str()))

	enabled_of : (s -> Bool) -> Attr(s)
	enabled_of = |f| Hole(13, "enabled", View.flag_fn(f))

	color_of : (s -> Color) -> Attr(s)
	color_of = |f| Hole(11, "color", View.str_fn(|s| color_word(f(s))))

	# A handler: `On(event, mode, Pure(|s, env, depth, ev| ...))`. Mode 0 is a plain write.
	# The platform sends the event name, and the format of the event data string is this
	# frontend's contract: for `turn`, the new value in digits.
	on_turn : (U64, s -> s) -> Attr(s)
	on_turn = |k| On("turn", 0, Pure(|s, _, _, ev| k(U64.from_str(ev) ?? 0, s)))

	# `With` gets a `Ctx` (timers, tasks). The platform runs it with the block's Ctx.
	on_turn_with : (U64, s, Ctx(s) => s) -> Attr(s)
	on_turn_with = |h!| On("turn", 0, With(|s, _, _, ev, ctx| h!(U64.from_str(ev) ?? 0, s, ctx)))

	# A subscription is a `View` node, not an `Attr`: `Sub(kind, arg, handler)`. The kind and
	# the arg are a contract with the host. Html uses "every", "window", "key", "port", "url",
	# "media" and "frame". The kind "task" is reserved for task nodes.
	on_tick : U64, (s -> s) -> View(s)
	on_tick = |ms, k| Sub("every", ms.to_str(), On("every", 0, Pure(|s, _, _, _| k(s))))

	# The structure comes from core. Re-export it (Html does) instead of rewriting lifting.
	focus : Lens(s, a), View(a) -> View(s)
	focus = |lens, child| Lift.focus(lens, child)

	each : Lens(s, List(a)), (a -> Str), View(a) -> View(s)
	each = |lens, key, item| Lift.each(lens, key, item)

	show : (s -> Bool), View(s) -> View(s)
	show = |f, child| View.show(f, child)
}
