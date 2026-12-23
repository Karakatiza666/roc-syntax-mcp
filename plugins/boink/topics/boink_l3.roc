## Every L3 construct of Boink in one desktop app: the view written with `Html` (boink-html)
## and `View` (core) directly, with no `.boink` template. L3 and a template lower to the same
## `View`, but only the template compiler derives read and write sets: in L3 every hole reads
## all and every handler writes all (its scope) unless you add `Html.scope` and `.writes`.
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
}

import core.App
import html.Html exposing [attr, class, el, focus, on_click, scope, show, text, text_of]
import html.Anim
import core.View
import core.Attr
import core.Await
import core.Ctx
import core.Io
import core.Lazy
import core.Http
import core.Lens
import core.Lift
import core.Motion
import core.Query
import core.Remote
import core.TestHost

Todo : { id : U64, title : Str, done : Bool }

# HTTP is `core.Http`: a request value sent from a task (`io.get_text!` is gone in 0.0.4).
LoadErr : Http.Error

Model : {
	draft : Str,
	todos : List(Todo),
	next_id : U64,
	sel : Str,
	page : [Home, Rows],
	shared : { theme : Str },
	profile : { note : Str },
	rows : List(Str),
	user : Str,
	bio : Remote(Str, LoadErr),
	bios : Query(Str, LoadErr),
	bar : Motion,
	ticks : U64,
	dark : Bool,
}

main = App.{ init!, view }

init! : Str, Ctx(Model) => Model
init! = |_args, _ctx| {
	draft: "",
	todos: [],
	next_id: 0,
	sel: "",
	page: Home,
	shared: { theme: "light" },
	profile: { note: "" },
	rows: (0.U64..<10_000).iter().map(|i| "row ${i.to_str()}").collect(),
	user: "ann",
	bio: Idle,
	bios: Query.empty(20),
	bar: Motion.tween({ duration: 300 }),
	ticks: 0,
	dark: Bool.False,
}

# A lens is `Lens.new(get, over)`; there is no `set`, and the getter must read a stored
# field for `each` (a `Ctx` item handler takes its item out of the list while it runs).
todos : Lens(Model, List(Todo))
todos = Lens.new(|m| m.todos, |m, f| { ..m, todos: f(m.todos) })

# `Lens.filtered` gives a computed list: show it with `each_computed`, never `each`.
open_todos : Lens(Model, List(Todo))
open_todos = todos.filtered(|_, t| !t.done, |t| t.id.to_str())

rows : Lens(Model, List(Str))
rows = Lens.new(|m| m.rows, |m, f| { ..m, rows: f(m.rows) })

bios : Lens(Model, Query(Str, LoadErr))
bios = Lens.new(|m| m.bios, |m, f| { ..m, bios: f(m.bios) })

sel : Lens(Model, Str)
sel = Lens.new(|m| m.sel, |m, f| { ..m, sel: f(m.sel) })

profile : Lens(Model, { note : Str })
profile = Lens.new(|m| m.profile, |m, f| { ..m, profile: f(m.profile) })

bio : Lens(Model, Remote(Str, LoadErr))
bio = Lens.new(|m| m.bio, |m, f| { ..m, bio: f(m.bio) })

# ---- holes: text_of and the attribute holes; each takes a `s -> Str` (bool_of `s -> Bool`).
header : View(Model)
header =
	el(
		"header",
		[
			class("p-2"),
			Html.class_of(|m| if (m.dark) "dark" else ""),
			# All `style_of`s of an element merge into one `style` attribute.
			Html.style_of("opacity", |m| if (m.todos.is_empty()) "0.5" else "1"),
			Html.attr_of("data-count", |m| m.todos.len().to_str()),
		],
		[
			# `text` is static: `text("${m.x}")` cannot see the model. A hole is `text_of`.
			text("Todos: "),
			text_of(|m| m.todos.len().to_str()),
			# A field's `value` is a DOM property: `prop_of` (the static render prints it as an attribute).
			# `on_key` gets an `Html.KeyEvent` (`key`, `code`, `mods`, `repeat`), not a `Str`:
			# `e == "Enter"` is a type error. `Html.on("keydown", ...)` crashes the build of the view.
			el("input", [Html.prop_of("value", |m| m.draft), Html.on_input(|v, m| { ..m, draft: v }), Html.on_key(add_on_enter)], []),
			el("input", [attr("type", "checkbox"), Html.bool_of("checked", |m| m.dark), Html.on("change", |v, m| { ..m, dark: v == "true" })], []),
		],
	)

# `e.key` is the DOM's key name ("Enter"); every other event handler is `Str, s -> s`.
add_on_enter : Html.KeyEvent, Model -> Model
add_on_enter = |e, m|
	if e.key == "Enter" and m.draft != "" {
		{ ..m, draft: "", next_id: m.next_id + 1, todos: m.todos.append({ id: m.next_id, title: m.draft, done: Bool.False }) }
	} else {
		m
	}

# ---- each with keys. The item view is `View(Todo)`: it sees its item only. A `View(Model)` row
# is "first and third arguments ... conflict" at the `each`; the key must give a `Str`
# (`|t| t.id` is "Item -> U64, needs Item -> Str").
todo_row : View(Todo)
todo_row =
	el(
		"li",
		[Html.animate(Anim.flip({})), Html.attr_of("data-id", |t| t.id.to_str())],
		[
			el("input", [attr("type", "checkbox"), Html.bool_of("checked", |t| t.done), on_click(|t| { ..t, done: !t.done })], []),
			text_of(|t| t.title),
			# Remove this item from its `each`; outside an `each` it does nothing.
			el("button", [Html.on_click_remove({})], [text("x")]),
			Html.on_dblclick(|t| { ..t, title: "${t.title}!" }) |> on_span,
			# The whole list from an item: an `on_list` handler gets (index, list). Not in a `focus`.
			el("button", [Html.on_click_list(|i, xs| xs.drop_at(i).prepend(xs.get(i) ?? { id: 0, title: "", done: Bool.False }))], [text("top")]),
		],
	)

on_span : Attr(Todo) -> View(Todo)
on_span = |h| el("span", [h, Html.on_blur(|t| t)], [text("edit")])

list_part : View(Model)
list_part =
	el(
		"section",
		[],
		[
			# The key function must be unique and stable; it is a `Str`.
			# `scope("todos", ...)`: a host with read sets skips these holes after writes elsewhere.
			scope("todos", el("ul", [], [Html.each(todos, |t| t.id.to_str(), todo_row)])),
			el("ul", [], [Html.each_computed(open_todos, |t| t.id.to_str(), todo_row)]),
			# `on_edit` reports a list edit so only the named items mount; name the list with `=`.
			el("button", [Html.on_edit(todos, "click", |_, m| Clear(m)).writes("=todos")], [text("clear")]),
			# `.keeps_items()` (or `on_click_shape`) promises no kept item changes.
			el("button", [Html.on_click(|m| { ..m, todos: m.todos.rev() }).keeps_items()], [text("reverse")]),
			# Selection: an item reads `Html.Sel(Todo)`; `on_click_select` writes `sel`.
			el("ul", [], [Html.each_sel(todos, |t| t.id.to_str(), sel, sel_row)]),
		],
	)

# An each_sel item is `Html.Sel(Todo)` (opaque): read `w.item()`, change it with `w.map(f)`.
sel_row : View(Html.Sel(Todo))
sel_row = el("li", [Html.class_of(|w| if (w.selected()) "on" else ""), Html.on_click_select({})], [text_of(|w| w.item().title)])

# ---- show, switch, switch_on, focus, focus_try, focus_policy.
pages : View(Model)
pages =
	el(
		"main",
		[],
		[
			# `show` takes `s -> Bool`, never a `Bool`: `show(Bool.True, ...)` is a type error.
			show(|m| !m.todos.is_empty(), text("not empty")),
			# `switch` keys are strings; a typo is silent. `switch_on` checks the tag.
			Html.switch_on(|m| m.page, [Home, Rows], page_view),
			Html.switch(|m| m.user, |u| text("hi ${u}")),
			# `View.remount`: the child restarts (inputs, tasks) on a new key.
			View.remount(|m| m.user, el("input", [], [])),
			# A view of a part is typed on the part: `View({ note : Str })`.
			focus(profile, el("input", [Html.prop_of("value", |p| p.note), Html.on_input(|v, _| { note: v })], [])),
			# The parent decides after each child write (clamp, derive, veto).
			Html.focus_policy(profile, |m| if (m.profile.note.count_utf8_bytes() > 80) { ..m, profile: { note: "" } } else m, text_of(|p| p.note)),
			# `focus_try` needs a lens to a `Try`: a `Remote` is not one. `Lens.case` is a prism into one tag.
			Html.focus_try(
				Lens.case(
					|r| match r {
						Ready(v) => Is(v)
						other => Isnt(other)
					},
					|v| Ready(v),
				)
					|> under_bio,
				text_of(|s| s),
			),
		],
	)

under_bio : Lens(Remote(Str, LoadErr), Try(Str, [Other])) -> Lens(Model, Try(Str, [Other]))
under_bio = |inner| bio.compose(inner)

page_view : [Home, Rows] -> View(Model)
page_view = |p|
	match p {
		Home => text("home")
		# `each_lazy` mounts only the rows in view. The app gives the scroll box (a height and
		# `overflow-y: auto`); the host measures the rows and keeps the range, so no model field
		# holds it. `Lazy.{ on_range: |r, m| ... }` gets the rows in view (`Lazy.Shown`).
		Rows => el("div", [attr("style", "height: 400px; overflow-y: auto")], [Html.each_lazy(rows, |r| r, Lazy.{}, el("p", [], [text_of(|r| r)]))])
	}

# ---- shared state: a part `{ local, shared }` (`Html.Shared`) under a pair scope.
shared_part : View(Model)
shared_part =
	el(
		"aside",
		[],
		[
			scope("profile|shared", focus(profile.with_shared(Lens.shared({})), card)),
			# `Lift.focus_shared(local)` is the same; the Model must have a `shared` field.
			scope("profile|shared", Lift.focus_shared(profile, card)),
			# Items read `p.local` and `p.shared`; `.writes("@local")` refreshes only that row.
			scope("todos|shared", el("ul", [], [Html.each_with(todos, |t| t.id.to_str(), Lens.shared({}), shared_row)])),
		],
	)

card : View(Html.Shared({ note : Str }, { theme : Str }))
# `Shared(a, b)` is a structural alias: `p.map_shared(f)` is "missing method". Call it qualified.
card = el("p", [Html.on_click(|p| Lens.map_shared(p, |s| { theme: if (s.theme == "dark") "light" else "dark" }))], [text_of(|p| "${p.local.note} ${p.shared.theme}")])

shared_row : View(Html.Shared(Todo, { theme : Str }))
shared_row = el("li", [Html.on_click(|p| Lens.map_local(p, |t| { ..t, done: !t.done })).writes("@local")], [text_of(|p| "${p.local.title} (${p.shared.theme})")])

# ---- tasks. A task is `Io(s) => Try({}, [Canceled, ..e])`; it writes with `io.write!`. A body
# that ends in `io.write!(...)` returns `{}`: end it with `Ok({})`. A plain `on_click` takes one
# argument; a handler with a `Ctx` is `on_click_with` (`|m, ctx|` in `on_click` is a type error).
tasks_part : View(Model)
tasks_part =
	el(
		"section",
		[],
		[
			# Runs while mounted; canceled when its `show` hides or its item goes.
			show(|m| m.ticks < 3, Html.task("tick", tick!)),
			# Restarted when the key changes; the old one sees `Err(Canceled)`.
			# A value that follows a key is an effect that writes a `Remote`: the old load is
			# canceled, so it never writes.
			scope("user", Html.effect(|m| m.user, load_bio!)),
			# `View.query` keeps loaded values by key in a `Query` of the model, so a key seen before
			# shows at once. It loads when the key is missing, failed or older than the max age (ms).
			View.query(|m| m.user, bios, 60_000, |u, io| fetch_bio!(u, io)),
			text_of(|m| m.bios.last(m.user) ?? "..."),
			# The await task gets `Io({})`: `io.read!(|m| m.user)` is "a record with no fields". Pass
			# what it needs through the key (its first argument). The parts read all
			# in L3: wrap the `then` part in a `scope` to narrow it (templates do it for you).
			Html.await(|m| m.user, |u, io| Http.get("https://example.com/u").path(u).send!(io, Http.as_text), text("loading"), |b| scope("user", text_of(|m| "${m.user}: ${b}")), |e| text(Http.message(e))),
			# User-started work: write `pending` now, then run; `_latest` cancels the previous run.
			el("button", [Html.on_click_run(|m| { ..m, user: "..." }, |io| io.write!(|m| { ..m, user: "bob" }) |> ok)], [text("run")]),
			el("button", [Html.on_click_latest("save", |m| m, save!)], [text("save")]),
			el("input", [Html.on_input_latest("q", |v, m| { ..m, draft: v }, |_v, io| save!(io))], []),
			el("form", [Html.on_submit_run(|v, m| { ..m, draft: v }, |_v, io| save!(io))], [el("input", [], [])]),
			# The escape hatch: a handler with a `Ctx` (timers, focus, HTTP replies).
			el("button", [Html.on_click_with(later!)], [text("later")]),
		],
	)

fetch_bio! : Str, Io(_) => Try(Str, LoadErr)
fetch_bio! = |u, io| Http.get("https://example.com/u").path(u).send!(io, Http.as_text)

load_bio! : Str, Io(Model) => Try({}, [Canceled])
load_bio! = |u, io| {
	io.write!(|m| { ..m, bio: Loading })
	match fetch_bio!(u, io) {
		Ok(s) => io.write!(|m| { ..m, bio: Ready(s) })
		Err(Canceled) => return Err(Canceled)
		Err(e) => io.write!(|m| { ..m, bio: Failed(e) })
	}
	Ok({})
}

later! : Model, Ctx(Model) => Model
later! = |m, ctx| {
	ctx.after!(500, |s| { ..s, ticks: 0 })
	ctx.focus!("#q")
	m
}

ok : {} -> Try({}, [Canceled])
ok = |{}| Ok({})

tick! : Io(Model) => Try({}, [Canceled])
tick! = |io| {
	io.sleep!(1000)?
	io.write!(|m| { ..m, ticks: m.ticks + 1 })
	Ok({})
}

save! : Io(Model) => Try({}, [Canceled])
save! = |io| {
	io.sleep!(300)?
	n = io.read!(|m| m.draft.count_utf8_bytes())
	io.print!("saved ${n.to_str()} bytes")
	Ok({})
}

# ---- subscriptions: view nodes, alive while mounted. Put each in a `scope` of what it writes.
subs_part : View(Model)
subs_part =
	el(
		"div",
		[],
		[
			# `every` gives the time as I64 (epoch ms); `on_frame` as F64: `Motion.step` wants F64.
			scope("ticks", Html.every(1000, |_ms, m| { ..m, ticks: m.ticks + 1 })),
			Html.on_window("resize", |_, m| m),
			Html.keyboard("keydown", ["Escape"], Bool.True, |_k, m| { ..m, draft: "" }),
			# Modifiers are `k.mods` (no `ctrl`/`meta`): `primary` is Cmd on Apple and Ctrl elsewhere.
			# Compare the whole set, so Ctrl+Shift+Z is not Ctrl+Z.
			Html.on_key_down(|k, m| if (k.key == "z" and k.mods == { ..Html.no_mods, primary: Bool.True }) { ..m, todos: m.todos.drop_last(1) } else m),
			Html.on_scheme(|s, m| { ..m, dark: s == Dark }),
			Html.on_reduced_motion(|_reduce, m| m),
			el("input", [attr("type", "file"), Html.on_file(|f, m| { ..m, draft: f.name })], []),
			# `on_port` and `on_port_with` take any name on the web; Blitz has only `boink.nav`, the
			# history (`core.Router`). `on_url_change` is gone (0.0.4): use `Router`.
			# Mount a frame subscription only while something moves, so the host idles.
			scope("bar", show(|m| m.bar.moving(), Html.on_frame(|t, m| { ..m, bar: m.bar.step(t) }))),
			el("div", [Html.style_of("width", |m| "${(m.bar.value() * 100).to_str()}%")], []),
			el("button", [on_click(|m| { ..m, bar: m.bar.to(1.0) })], [text("grow")]),
		],
	)

# ---- derived values, Anim.
derived_part : View(Model)
derived_part =
	el(
		"div",
		[],
		[
			# `computed`: the child's holes read the value only, and none runs while it is `==`.
			# A static `text` of the value would change the child's shape: a remount per value. A hole
			# there that reads the model must sit in its own `scope`.
			scope("todos", Html.computed(|m| m.todos.count_if(|t| !t.done), |n| text_of(|_| "${n.to_str()} left"))),
			# `Lift.memo`: a read-only part (no handlers: one crashes the build of the view).
			Lift.memo(|m| m.todos.len(), text_of(|n| n.to_str())),
			show(|m| m.dark, el("div", [Html.transition(Anim.fade({ duration: 150 }))], [text("dark")])),
			show(|m| m.dark, el("div", [Html.intro(Anim.fly({ y: -8 })), Html.outro(Anim.slide({}).global())], [])),
			show(|m| m.dark, el("div", [Html.transition(Anim.scale({ start: 0.9 }).always())], [])),
			# Gates: after a full write, refresh only parts that are not `==` to the old (needs `is_eq`).
			el("ul", [], [Lift.each_eq(todos, |t| t.id.to_str(), todo_row)]),
			Lift.focus_eq(profile, text_of(|p| p.note)),
			# Experimental direct style: the task waits in place, then returns the write.
			el("button", [Html.on_click_await(stamp!)], [text("now")]),
			el("form", [Html.on_submit(|v, m| { ..m, draft: v }), Html.on_key_with(logged!)], []),
			# The Tailwind kind: the host sets data-closed/data-enter; your classes do the motion.
			show(|m| m.dark, el("div", [Html.transition(Anim.css({})), class("transition duration-200 data-closed:opacity-0")], [])),
		],
	)

# An `Await` task returns the write (`s -> s`) instead of calling `io.write!`.
stamp! : Await => (Model -> Model)
stamp! = |aw| {
	t = aw.now!()
	|m| { ..m, ticks: t.to_u64_wrap() }
}

logged! : Html.KeyEvent, Model, Ctx(Model) => Model
logged! = |e, m, ctx| {
	ctx.log!(e.key)
	m
}

view : View(Model)
view = el("div", [], [header, list_part, pages, shared_part, tasks_part, subs_part, derived_part])

# The reference meaning: `Html.render` is the static page; TestHost runs handlers by selector.
expect Html.render(el("p", [class("a")], [text_of(|m| m)]), "x") == "<p class=\"a\">x</p>"

expect {
	h = TestHost.start(el("button", [attr("id", "b"), on_click(|n| n + 1)], [text_of(|n| n.to_str())]), 1.U64)
	h2 = TestHost.fire_on(h, "#b", 0, "click", "")
	h2.html() == "<button id=\"b\">2</button>" and h2.lawful()
}
