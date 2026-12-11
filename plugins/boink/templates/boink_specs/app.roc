app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-core-BXRowEXKLkwqWwqAQW3Cm6zWyb2FL9AptfvBG9v3YHSu.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-html-RHgdgDPMCEpqZahSZkYMz6koTdqrfYXko4VwJwW1Gnk.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-blitz-6V8zuEYL7do1MYbW1rQ9VrpqYS3KQZGV5NSh9J8GMhRq.tar.zst",
}

# A `.scm` spec is a test written as data: one file that the Boink repository's runners
# run on the desktop, DVUI, web and native (TestHost) hosts alike. Release 0.0.2 ships no
# spec package, so an app that names only the release URLs cannot run one: the runners
# below need a Boink checkout. With only the release, test with core.TestHost and the
# desktop harness instead (boink_testhost). This app is the app under test of
# specs/list.scm; it keeps the spec beside it, as the repository's examples do.
import core.App
import core.View
import core.Ctx
import Shopping

Model : Shopping.Model

main = App.{ init!, view }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Shopping.init!(args, ctx)

view : View(Model)
view = Shopping.view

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
# What the native runner (spec.Native.check, pure, under `roc test`) cannot do:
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
# The runners need a Boink checkout. Run each from the repo root, one capped job at a time.
# - Native: an app that imports spec.Native and calls Native.check in an `expect`, under
#   `roc test`; the spec package is in packages/spec of the checkout only.
# - Effects natively: `zig build spec-native` runs Native.run! on the test-only platform
#   platforms/spec (each spec's app built with `--replace-dep` of its platform).
# - Web: `zig build spec-web` runs tests/spec/web.roc, a roc-playwright program, against the
#   CHECK web host.
# - Desktop: `zig build spec-blitz` (scripts/spec-driver.sh blitz) builds each app on the
#   test-only spec host and runs it with `--boink-spec`. The released desktop host has no
#   --boink-spec.
