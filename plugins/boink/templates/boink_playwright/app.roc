## A browser end-to-end test of a Boink web app with roc-playwright. The app under test is a
## `.boink` template app built for the web platform, roc-boink-web: a counter whose markup
## has #decrement, #count and #increment in one root <div>. In this plugin it is
## verify-web/counter_tpl/ (Counter.boink, and an app.roc that pins roc-boink-web, core and
## html).
##
## The test is NOT a Boink app. It is a basic-cli program that drives Chromium through the
## Playwright driver, while the Boink app runs in the page. So the header pins the basic-cli
## fork and roc-playwright, and never core, html or a Boink platform: those belong to the
## app under test, which is built and served on its own. These two URLs are the ones that
## Boink's own suite pins (tests/e2e/*_test.roc), on the same Roc nightly as Boink.
##
## Before this program can run (none of it is in a Boink bundle):
##   1. Build the template app to wasm, from its directory (roc does not create site/):
##        mkdir -p site
##        boink build --roc=roc --opt=speed --target=wasm32 --wasm-stack-size=1048576 \
##          --output=site/app.wasm app.roc
##      (roc 67e986d refuses --wasm-memory=0: "a multiple of 65536". Without the flag roc
##      sizes the memory from the data segments and the stack.)
##      (or `boink check`, then the same flags to `roc build .boink/app/app.roc`).
##   2. Put next to it the bundle's runtime.js (www/runtime.js inside the roc-boink-web
##      bundle) and an index.html with <div id="app"></div> and a module script that does
##        import { mount } from './runtime.js';
##        window.app = await mount({ wasm: './app.wasm', root: document.getElementById('app'), flags: '', check: false });
##      Writing `window.app = ...` is up to you: nothing can read `app` unless the page sets it.
##      The template's root <div> mounts inside #app, so "#app div" below is that root.
##   3. Serve the directory over HTTP (`python3 -m http.server 8788 -d site`). A file://
##      page cannot fetch app.wasm.
##   4. Put the Node Playwright CLI on PATH (`npm i playwright`, then `npx playwright
##      install chromium`). roc-playwright spawns `playwright run-driver`, and it bundles
##      no browser.
##   5. roc build --output=counter_test app.roc && ./counter_test
##      roc build exits 2 because roc-playwright 0.15.1 itself has one warning, "private
##      type in exposed field" in Playwright.roc, but it writes the binary all the same.
##
## Screenshots: roc-playwright 0.15.1 has no screenshot call (nothing named screenshot in
## Playwright.roc). Take a PNG of the served page with the Node CLI instead:
##   npx playwright screenshot --wait-for-selector "#count" --viewport-size "320,120" \
##     --color-scheme dark http://127.0.0.1:8788/ counter.png
## It loads the page fresh, so it cannot click first. For a PNG after clicks and typing, use
## the desktop harness's `screenshot PATH` step (boink_testhost) on a desktop build.
app [main!] {
	pf: platform "https://github.com/niclas-ahden/basic-cli/releases/download/0.32.0/3MnQnCrtfe6XS5qx58MnAGU6iWk8i1N24MYfoejcWeax.tar.zst",
	playwright: "https://github.com/niclas-ahden/roc-playwright/releases/download/0.15.1/3tP6sNB4zffazkHJkdzQTxcme4m7x2Fk6fzL7zFKj4C6.tar.zst",
	roc: "nightly-2026-11-30-67e986d",
}

import pf.Cmd
import pf.Duration
import pf.Env
import pf.OsStr
import pf.Stdout
import playwright.Playwright exposing [assert!]

main! = |_args| {
	base = Env.var_str!("BOINK_E2E_URL") ?? "http://127.0.0.1:8788"

	# The hooks record is the basic-cli side of roc-playwright: how to spawn the driver.
	# `spawn_leashed!` (this fork's) kills the driver and Chromium if the test dies.
	{ browser, page } = Playwright.launch_page_with!(
		{ new: Cmd.new, os_str: OsStr.from_str, spawn!: Cmd.Command.spawn_leashed!, millis: Duration.millis },
		{ timeout: TimeoutMilliseconds(10000) },
	)?
	page.navigate!("${base}/")?

	# Wait for the mount, not for the load event: the view appears only after
	# runtime.js has fetched and instantiated app.wasm, after `load`.
	assert!(page.find("#increment").is_visible())?

	# `find` is strict: `page.find("#app button").click!()` fails with
	# ClickError("strict mode violation: locator('#app button') resolved to 2 elements")
	# instead of clicking the first. Give each target an id, or use `find_all`.
	page.find("#increment").click!()?
	page.find("#increment").click!()?
	# A claim (`has_text`, `is_visible`, ...) retries until the timeout; run it with
	# assert!. `text!` reads once and does not retry until the text matches.
	assert!(page.find("#count").has_text("2"))?

	page.find("#decrement").click!()?
	assert!(page.find("#app div").has_text("-1+"))?

	# Engine state is not in the DOM: read it with evaluate! on the `app` the page set.
	# `app.stats.ops` is the DOM writes of the last update: one text node per click.
	# A Boink hole updates in place; a re-render would write more.
	ops = page.evaluate!("String(app.stats.ops)")?
	if (ops != "1") {
		Err(OneTextWritePerClick(ops))
	}?

	# The render law (live DOM == static render of the model, `app.law`) needs the CHECK
	# host (roc-boink-web-check, not in this plugin's bundles). On the release host:
	#   check: false -> app.law is { checks: 0, fails: 0 }: nothing was checked.
	#   check: true  -> every update FAILS the law with { want: "", got: "<div>..." }:
	#                   the release host has no static render, so the failure is false.
	# So do not assert `app.law` against a release build; `app.stats` works on both.

	Stdout.line!("counter e2e: ok")?
	browser.close!()?
	Ok({})
}
