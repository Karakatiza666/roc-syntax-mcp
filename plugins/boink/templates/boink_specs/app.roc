app [Model, init!, view] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-core-8V9AD6huMLa2dmfo67jbZ6KmGLWaTePt1Z9GbYpCvawJ.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-html-47YEuY4gpcbWJDLNdkLyYAcW6RWs9iURUxgZ9XEKNA5U.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-blitz-8uB63S61QrQkhMhPMBmsCuEBtQPjw4Lzcx7j5W7ett1n.tar.zst",
	# boink-spec, packages/spec of the Boink repository as a bundle. NOT RELEASED: upstream
	# does not publish it yet, and this URL resolves only from a Roc cache seeded locally
	# by plugins/boink/scripts/bundle-local.sh.
	spec: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.1/roc-boink-spec-De8mm7pkof6uheJrF91evPLESwErTZYAg8JLwznX97AU.tar.zst",
}

# A `.scm` spec is a test written as data. This app's own `expect` runs it with
# spec.Native.check, and the Boink repository's desktop, DVUI and web runners run the same
# file. With only the released bundles, test with core.TestHost and the desktop harness
# instead (boink_testhost).
import core.View
import core.Ctx
import spec.Native
import Shopping
# The spec is embedded at compile time as a string. The path is relative to this file.
import "specs/list.scm" as list_spec : Str

Model : Shopping.Model

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Shopping.init!(args, ctx)

view : View(Model)
view = Shopping.view

# Run it with `boink test --roc=roc app.roc`, or with `roc test app.roc` once `boink gen .`
# has written Shopping.roc. Native.check(source, view, model) parses the spec and runs it.
# `model` is the start model: Native.check does not call init!.
# Native.check takes a View, never the template's `ops`, so it sees none of the read sets
# and calls every hole after every step, as the plain platform does. The spec's expect-calls
# counts are therefore those of `view`: on the ops flavor of the desktop host the same
# steps make fewer calls, so a spec with expect-calls cannot pass on both.
# On a failure the expect prints the verdict lines, for example:
#   fail 10 expect-calls 10 # 27:5: got 9
expect {
	report = Native.check(list_spec, view, { draft: "", items: [], next_id: 1, note: "" })
	if !report.ok {
		dbg Native.text(report)
	}
	report.ok
}

# Locators: (role R :name "N"); (label "T"), which matches aria-label, aria-labelledby or a
# <label>; (text "T"), the deepest element whose whole text is T; (test-id "T"), which
# matches data-testid; and (css "SEL"). Each takes `:nth K` (0-based). Without :nth, a
# locator must match ONE element.
#   TRAP: `(role listitem)` with no :name does not parse: "error 6:19: a role locator is
#   (role ROLE :name "NAME"), optionally with :nth K". To count, use css.
# Actions: click fill check uncheck select-option press focus blur submit navigate back
# forward pointer-move pointer-down. Checks: expect-text -value -visible -absent -attr
# -no-attr -checked -disabled -focused -current-location -document-title -count, and
# Boink's own: expect-law, expect-calls, expect-writes, expect-blocks, expect-subs,
# expect-tasks, mark-node / expect-same-node. Rendered checks, web and desktop only:
# expect-css, expect-animating, expect-animations, expect-keyframes, expect-frames,
# expect-scroll, expect-entry (and the steps size, scheme, motion, wheel, expect-rect).
# Served checks, web only: expect-status, expect-header, expect-body-has,
# expect-body-lacks, expect-hydrated. Native.check refuses a rendered check before any
# step runs: "expect-css does not run on native: TestHost has no layout, style or
# animation clock ...; put it in (only ...) for the other hosts".
# Setup: app, args, seed, initial-location, file, page (the path the web runner opens,
# for a page of another server), hosts. `(hosts web blitz)` names the only runners
# that run the spec; every other runner prints one line, `skip "NAME" only web blitz`,
# and passes. The full list is packages/spec/specs/every.scm.
#
# What Native.check cannot do:
# - A handler that takes a Ctx fails its step. In a template, an edit statement makes one
#   (Shopping.boink, at the Add button).
# - It refuses an effect step before any step runs: "error 6:5: run-effect does not run on
#   native: Native.check runs no effect (roc test); Native.run! on the spec platform does
#   (zig build spec-native); put it in (only ...) for the other hosts". A `stub-http` alone
#   is accepted, because it only stages a stub.
#
# Verdict lines, the same for every runner: test "NAME" / ok N STEP / fail N STEP # LINE:COL:
# REASON / skip N STEP / passed N of N | failed at step K of N / error LINE:COL: MESSAGE (no
# step ran). A `.verdict` golden is those lines, each cut at " # ", saved next to the spec.
# A spec with `only` steps gives each runner different lines, so it cannot share one golden.
#
# The other runners need a Boink checkout. Run each from the repo root, one capped job at a
# time.
# - Effects natively: `zig build spec-native` runs Native.run! on the test-only platform
#   platforms/spec.
# - Web: `zig build spec-web` runs tests/spec/web.roc, a roc-playwright program, against the
#   CHECK web host.
# - Desktop: `zig build spec-blitz`. By hand:
#     roc build --output=emit tests/spec/emit.roc
#     ./emit --host blitz --driver --out lines specs/list.scm   # the step lines
#     roc build --opt=dev --replace-dep <the desktop URL of the header> \
#       ROOT/platforms/blitz/spec.roc --output=list app.roc       # after boink gen .
#     ./list --boink-spec lines/list.txt --boink-check            # the verdict lines
#   spec.roc and targets/spec/ are the spec host, a test-only cargo build. The released
#   desktop host has no --boink-spec.
