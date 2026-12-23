## What `boink build app.roc` writes for a web app. Build.roc, beside app.roc, gives one value
## `build : Build` (package `plugin`); its `web` field is the output, and the optional `plugins`
## field is topic boink_plugins. boink builds Build.roc with roc and asks it for `web`.
##
## | `web:` | Output | URLs | Use it for |
## |---|---|---|---|
## | `Web.site("dist")` (the default, also with no Build.roc) | a directory: shells, `_boink/`, host configs | `/posts/3` | any HTTP host |
## | `Web.site("dist").base("/docs")` | the same; every URL starts with `/docs` | `/docs/posts/3` | an app under a path of a domain |
## | `Web.site("dist").urls(Hash)` | `index.html` and `404.html` only, no rewrite rule | `#/posts/3` | a file server with no rewrites |
## | `Web.single("app.html")` | one file: the wasm (base64), runtime, add-ons, CSS, a CSP | `/posts/3`, `#/...` from disk | an attachment, an offline demo |
##
## The site of this app (`Web.site("dist")`), as boink 0.0.7 built it:
##   dist/index.html, 404.html          the shell (your www/index.html, or boink's own)
##   dist/about.html, about/index.html  one pair for each static route (also docs, login, posts,
##                                      posts/new); none for a route with a parameter
##   dist/_boink/boot.js                the boot (the one name that is not hashed)
##   dist/_boink/{runtime,app,router,pointer,stream,locks}.<hash>.{js,wasm}
##   dist/favicon.svg, favicon.ico      the Boink logo, only when the app has no icon: your own is
##                                      www/favicon.svg, www/favicon.ico or a `<link rel="icon">`
##   dist/_redirects, _headers, staticwebapp.config.json, .htaccess, .nojekyll
##   .boink/app/hosts/{vercel.json,firebase.json,nginx.conf,Caddyfile}   (to merge into yours)
## and its summary:
##   site: dist/ (index.html, 5 static pages, 404.html; 200 rewrites for posts/[id=U64], [[lang]]/docs)
##   note: Azure cannot rewrite [[lang]]/docs (a parameter before a static segment, ...): 404 there
##
## Dynamic pages on a static host. A static route has its own shell (200). A route with a
## parameter (`/posts/7`) has no file: the host must answer it with the shell, and the router
## shows the page. boink writes that rule for each host: `/posts/:id  /  200` in `_redirects`
## (Netlify, Cloudflare Pages, GitLab Pages), a `try_files ... /index.html` location in nginx.conf,
## and so on. An unknown URL gets 404.html with status 404 (a root `[...path]` page gets no rule,
## so it stays 404). GitHub Pages has no rewrites: a parameter URL shows the right page with
## status 404. S3 and GCS: set the error document to 404.html. A host with no rule at all:
## `.urls(Hash)`. A page that must have its exact status, or be indexed: render it on a server
## (SSR with hydration, recipe 3). The per-host tables: roc-syntax://platform/boink/doc/recipes,
## "Deploy a site"; one file: "One HTML file".
##
## Also: `boink dev app.roc` serves the same site with unhashed names under the base, with the
## history fallback, and builds again on a change. `boink site --wasm=app.wasm app.roc` writes the
## site of a wasm built already. `boink build --output=x.wasm` writes only the wasm.
app [build] {
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-plugin-CbZskMf1GRkWTmoDAyLU8hNncVkT1Ugj5dfUwqpZZ42p.tar.zst",
	plugin: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-plugin-api-2dzQuHNumUX257EpVyZkcW3MVm6MdsaAgibFHMiQCSQJ.tar.zst",
}

import plugin.Build
import plugin.Web

# Errors, each at this line:
# - `.base("docs/")`: WEB BASE, "does not start with `/`". A base has no `/` at its end either.
# - `Web.site("../out")`: WEB PATH, "outside the app directory". `.boink`, `www`, `routes` are
#   refused too.
# - `.base("/docs").urls(Hash)`: a warning, "The base `/docs` of `Web` is ignored with
#   `urls(Hash)`". Hash URLs live in the document's own path.
# With `.base("/docs")`, `Route.href(About)` is "/docs/about", every rule has the base
# (`/docs/posts/:id  /docs/  200`), the files stay at the root of dist/, and the summary says
# "note: base /docs: move _redirects and _headers to the published root".
build : Build
build = Build.{ web: Web.site("dist") }

# www/ beside app.roc is copied into the site as it is (subdirectories too, no dot files).
# - www/index.html is your shell: it needs one `id="app"` element and no script that loads the
#   runtime. `<script type=module src="./runtime.js">` is WEB SHELL ("This page loads
#   runtime.js. boink writes the boot of a site"). boink adds the CSP meta, the preloads and
#   `<script type="module" src="/_boink/boot.js">` to it; your `<link rel="stylesheet">` stays.
# - www/_redirects (or _headers, .htaccess, staticwebapp.config.json) is WEB CLASH: "one of the
#   two rule sets would silently win". Put your own rules in www/hosts/_redirects: boink writes
#   them first in dist/_redirects, before its own.
