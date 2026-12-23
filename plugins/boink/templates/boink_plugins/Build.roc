## Boink build plugins: a plugin turns a file of another format into a template (or makes a
## module that has no file), and boink compiles its output as a `.boink` file. This
## Build.roc, beside app.roc, gives one value `build : Build`: its plugins, and for a web
## app what `boink build` writes (`web`); boink builds it into a plugin runner
## (`.boink/<app>/runner/`) and runs the plugins before it compiles the templates, in
## `boink build`, `check`, `test`, `run` and `dev`. plugins/steps/Steps.roc is a
## plugin written for this topic; Tea.steps is a file it claims, used in Site.boink as a
## component.
##
## What the release holds: the plugin platform `roc-boink-plugin` and the API package
## `roc-boink-plugin-api` (urls.txt), for x86_64 Linux: the runner is a static x64musl
## executable. The markdown plugin is not a release bundle. It is plain Roc on that API
## (plugins/markdown of the Boink repository), so to use it, copy that directory into your
## project and change the `plugin:` line of its main.roc to the roc-boink-plugin-api URL
## below; it then works with nothing else from a checkout.
app [build] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-plugin-CbZskMf1GRkWTmoDAyLU8hNncVkT1Ugj5dfUwqpZZ42p.tar.zst",
	plugin: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-plugin-api-2dzQuHNumUX257EpVyZkcW3MVm6MdsaAgibFHMiQCSQJ.tar.zst",
	steps: "plugins/steps/main.roc",
}

import plugin.BoinkPlugin
import plugin.Build
import plugin.Web
import steps.Steps

# The markdown plugin, as examples/docs_md of the Boink repository names it (its own copy
# repinned as above, so `md: "plugins/markdown/main.roc"` in the header):
#   import md.Markdown
#   build = Build.{ plugins: [BoinkPlugin.use(Markdown.plugin, { holes: Bool.True })] }
# Each `.md` file is then a template. A page with no instance `<script>` is a component
# (`<Intro />`); its front matter is the record `meta` of its module (`Intro.meta.title`):
#   ---
#   title: Guide
#   draft: false
#   ---
#   # Guide {#guide}
#   | Form | Gives | Note |
#   |:-----|:-----:|-----:|
#   | `{e}` | a hole | prose |
# gives `<h1 id="guide">`, a `<table>` with `<th style="text-align: center">`, and a heading
# whose slug was used before gets `-1` (`id="code-1"`). `{e}` in prose is a hole; a line that
# starts with `{#`, `{:`, `{/` or `{@` is a block line; `\{` is a brace. A nested map in
# the front matter (`nav:` then `  order: 1`) is the plugin's error FRONT MATTER at its line,
# and `Hi {page` with no `}` is UNCLOSED HOLE at its column of the `.md` file.
# `plugins : List(Use)` (0.0.3) is gone: boink then says "The platform expects your app
# module to expose a definition named build". Both fields of `Build` are optional:
# `plugins` (none) and `web` (`Web.site("dist")`). `web` is for a web app only: `Web.site(dir)`
# or `Web.single("app.html")` (one HTML file), `.base("/docs")` (the URL path the app is
# served under) and `.urls(Hash)`. A base without a leading `/` is WEB BASE; an output path
# outside the app directory is WEB PATH.
build : Build
build = Build.{ web: Web.site("dist"), plugins: [
	# `BoinkPlugin.use(plugin, options)`: roc checks the options against the plugin's own
	# `Options` type, so `numbered: "yes"` is a roc type error here, at Build.roc, and boink
	# says "the plugin runner did not build from ./Build.roc". Options that type-check but
	# that the plugin's `configure` refuses (`heading: "h9"`) are PLUGIN CONFIG at this line:
	#   The plugin `steps` refused its options:
	#       `heading` is `h9`: give "h1", "h2" or "h3".
	BoinkPlugin.use(Steps.plugin, { numbered: Bool.True, heading: "h2" }),
	# An Exe plugin is any program of the project that answers one JSON object per line
	# (`configure`, `transform`, `load`, `update`, `finish`), with the options as text:
	#   Exe({ name: "banner", path: "tools/banner", sha256: "", options: [Str("banner", "hello")] }),
	# With no hash, or after any change of the file, it is PLUGIN PIN at its line ("does not
	# have its pinned `sha256` ... boink does not run it"). `boink plugin pin app.roc` writes
	# the file's hash into this line. It runs in `.boink/<app>/` with only PATH and BOINK_* in
	# its environment. A Roc plugin, by contrast, is pure: it reads no file, network or process.
] }

# Other errors, each at the place that boink names:
# - PLUGIN CRASH at the claimed file: "The plugin `steps` crashed in `transform`:" and the
#   crash text.
# - PLUGIN LIMIT: a request that does not answer within its time (10 s;
#   BOINK_PLUGIN_TIMEOUT_MS) stops the runner. Each request also has a memory and an output
#   limit.
# - Two files that make one module (Tea.steps and Tea.boink): "boink: Tea.boink and
#   Tea.steps both make the module `Tea`: rename one of them".
# Flags: `--no-plugins` runs no plugin, and a claimed file stops the build ("the plugin
# `steps` claims this file, and --no-plugins runs no plugin"). `--verify-plugins` runs each
# transform twice with no cache and fails when the outputs differ. The outputs are cached in
# `.boink/<app>/plugins/<name>/`, keyed by the plugin's name, version and code, its options,
# the file and its deps; a plugin with no `version` is never cached.
#
# The module of a claimed file: `boink check` writes it into .boink/app/ with the rest.
# `boink emit --app=app.roc Tea.steps` prints the module of Tea.steps through its plugin, and
# `boink explain --app=app.roc Tea.steps` its read and write sets at the lines of Tea.steps.
