app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	gauge: "gauge/main.roc",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-blitz-HvwiRVGmkNiF2qhWp2GfcvrnCf4ssiL4HWNe4A65fmV5.tar.zst",
}

# A Boink frontend is three parts, laid out as packages/html, macos and dvui are:
#   gauge/Gauge.roc   the vocabulary: View.node builders, hole kinds, handlers, encoders
#   gauge/boink.zon   the schema: the same names, so that .boink templates can target it. With no
#                   `lazy` entry, as here, `{#each ... lazy}` is LAZY TARGET
#   a platform        the applier of the ops: roc-syntax://platform/boink/doc/platforms
# A vocabulary draws nothing. This app pins the desktop platform only so that it
# type-checks: Blitz draws HTML, so `panel`, `dial` and `meter` are unknown elements there.
# Run a vocabulary on its own platform.
#
# TRAP: boink never reads a boink.zon at run time. Every schema is compiled into boink, and
# the released boink knows only its own targets: `boink emit --target=gauge` prints "boink: no
# target `gauge`: the targets are `html`, `dvui`, `macos`, `blitz`, `android` and `ios`".
# To target a new schema, build your own boink from the Boink source with these changes:
#   zig/boink/build.zig, in the list of addModules (the root build.zig calls it too):
#     .{ "gauge_boink", "<dir>/boink.zon" },
#   zig/boink/src/schema.zig:
#     const gauge_file: Schema = @import("gauge_boink");
#     pub const gauge: Schema = resolve(gauge_file);
#     pub const targets = [_]*const Schema{ &html, &dvui, &macos, &blitz, &android, &ios, &gauge };
#     // and `.{ .name = "gauge", .s = gauge_file }` in `files` if another schema includes it
# The schema can be in any directory that build.zig names. Keeping it beside the package
# is only a convention. An error in the schema is a compile error of boink, not of the app.
#
# TRAP: a `.boink` file has no target line. Without `--target`, boink takes the platform
# line of the nearest app.roc: a platform path in a directory listed in `.platforms`, or a
# URL of Boink's own release, by the bundle's name (roc-boink-web-HASH: html; -blitz-,
# -macos-, -dvui-platform-). A schema of your own can claim no URL, so for this header the
# target is blitz, the desktop's HTML, and `boink check` and `boink emit` judge Panel.boink by
# blitz's schema: "UNKNOWN EVENT `onpress`: the blitz target sends no event `press`". An error
# that names another target is the sign. So this app is checked with
#   boink check --target=gauge app.roc
import core.App
import core.View
import core.Ctx
import core.Lens
import core.Template
import core.TestHost
import gauge.Gauge
import Panel

Model : Panel.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Panel.init!(args, ctx)

view : View(Model)
view = Panel.view

ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Panel.ops

# `init!` is effectful, so an `expect` cannot call it: keep the first model as a plain value.
start : Model
start = { knobs: [{ id: "a", level: 1 }, { id: "b", level: 2 }], on: Bool.True, alarm: Green, ticks: 0 }

# The static meaning: `View.render` prints any vocabulary as markup (holes filled, a flag
# as a bare name, handlers and subscriptions dropped). The render law compares the live
# tree with it.
expect View.render(view, start) == "<panel title=\"mixer\"><dial id=\"k\" max=\"100\" enabled value=\"1\"></dial><dial id=\"k\" max=\"100\" enabled value=\"2\"></dial><meter id=\"m\" level=\"0\" color=\"green\"></meter><label>0</label></panel>"

# The live meaning: TestHost is a pure model of a block host. `fire_on(selector, nth, event,
# data)` runs a handler and refreshes what it reaches. The data string is what your host
# would send. `lawful` checks the live tree against `View.render`. TestHost takes `view`,
# never `ops`, so it has no read sets: it calls every hole after each handler.
expect {
	h = TestHost.start(view, start).fire_on("#k", 1, "turn", "9").fire_on("label", 0, "press", "")
	h.model().knobs.map(|k| k.level) == [1, 9] and !h.model().on and h.count("dial") == 0 and h.lawful()
}

# The same widgets without a template. The output is the same because Gauge.roc and
# boink.zon use the same names and hole kinds.
knobs : Lens(Model, List(Panel.Knob))
knobs = Lens.new(|m| m.knobs, |m, f| { ..m, knobs: f(m.knobs) })

by_hand : View(Model)
by_hand = Gauge.panel([Gauge.title("mixer")], [Gauge.show(|m| m.on, Gauge.each(knobs, |k| k.id, Gauge.dial([Static("id", "k"), Gauge.value_of(|k| k.level), Gauge.on_turn(|v, k| { ..k, level: v })])))])

expect {
	h = TestHost.start(by_hand, start).fire_on("#k", 0, "turn", "7")
	h.html() == "<panel title=\"mixer\"><dial id=\"k\" value=\"7\"></dial><dial id=\"k\" value=\"2\"></dial></panel>" and h.lawful()
}

# What a platform receives. `Template.lower(view, ctx_for)` flattens a view into ops: 1
# element, 2 static text, 3 text hole, 4 each, 5 show, 6 switch, 7 scope, 8 subscription,
# 9 each with a watched hole, 10 static attribute, 11-14 hole kinds, 16 derive, 17 await,
# 20-27 handlers (20 + mode). Each platform calls a variant in `view_for_host`: web
# `lower_await`, desktop and dvui `lower_await_checked`. The each is a 9 here because an
# item reads `on`, a field outside the item.
codes : Template(Model) -> List(U8)
codes = |t| t.ops_of().map(|o| o.code)

expect codes(Template.lower(view, |_| Ctx.none({}))) == [1, 10, 5, 9, 1, 10, 10, 13, 12, 20, 1, 10, 11, 11, 1, 20, 3, 8]

# When `main` has `ops` (`main = App.{ init!, view, ops }`; macOS requires it), the platform
# takes `ops` instead of lowering `view`, and boink writes it with read and write sets. Two ops are added. The first op is
# a label table (7 with `n` 2) whose `a` names the mask bits. An each over a root list gets
# a stored mark (7 with `n` 1, `a` "="). Each hole's or handler's `b` is a mask over the
# label table: the turn handler writes "8", which is `knobs[].level`. A schema with
# `.lowering = .view` (dvui) writes no op list. It puts the labels into `view` instead.
expect {
	t = ops(|_| Ctx.none({}), |_, _| {}).ops_of()
	label_table = t.first().map_ok(|o| (o.code, o.n, o.a))
	turn = t.find_first(|o| o.code == 20 and o.a == "turn").map_ok(|o| o.b)
	codes(ops(|_| Ctx.none({}), |_, _| {})) == [7, 1, 10, 5, 7, 9, 1, 10, 10, 13, 12, 20, 1, 10, 11, 11, 1, 20, 3, 8]
		and label_table == Ok((7, 2, "on knobs knobs.level knobs[].level ticks alarm"))
		and turn == Ok("8")
}
