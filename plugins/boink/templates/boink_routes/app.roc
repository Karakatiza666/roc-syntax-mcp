## The file router (web): a tree of `routes/` beside app.roc is the app's URLs. A directory is a
## URL segment, `Page.boink` is the page of that URL, and `Layout.boink` wraps the pages below it.
## boink writes `Route.roc` (the type `Route` with `href` and `parse`) and the router template
## `Routes` from the tree; app.roc only hands `Routes` to `main`. `boink new my-app --routes`
## writes such an app (`--platform=blitz` for a desktop one, which starts at `./app --route=/about`).
##
## | File | URL | `Route` tag | In the page |
## |---|---|---|---|
## | routes/Page.boink | / | `Index` | |
## | routes/about/Page.boink | /about | `About` | |
## | routes/posts/Page.boink | /posts | `Posts` | `posts` (its layout's state) |
## | routes/posts/[id=U64]/Page.boink | /posts/3 | `PostsId({ id: 3 })` | `params.id : U64` |
## | routes/posts/new/Page.boink | /posts/new | `PostsNew` | a `guard` |
## | routes/[[lang]]/docs/Page.boink | /docs, /fr/docs | `LangDocs({ lang })` | `params.lang : Try(Str, [Missing])` |
## | routes/(auth)/login/Page.boink | /login (a group adds no segment) | `Login` | `auth` |
## | routes/[...path]/Page.boink | anything else | `Path({ path })` | `params.path : List(Str)` |
## | routes/Layout.boink, posts/Layout.boink, (auth)/Layout.boink | | | `root`, `posts`, `auth` |
##
## Every page and layout also sees `route` and `nav` (`Router.Nav`). The generated module of
## a route file is named by its path: `RoutesPostsLayout`, `RoutesPostsIdPage`.
## A module of your own named `Route` or `Routes` beside app.roc is refused: "the app has
## `routes/`, which makes the modules `Route` and `Routes`: rename `Route.roc`".
## On Android the system Back goes one entry back, and `<boink:leave>` holds it as any navigation.
## In a page or a layout, a debounced write names its path: `ctx.at(q).debounce!("q", 300, |_| text)`
## (`ctx.debounce!` there is PLACE). Data that must outlive a page goes in a layout's `Query`
## with `<boink:query bind:value={root.users} ... />` (topic boink_query).
## Build.roc gives the web build (topic boink_web_build). Deploy, and what a static host answers
## for each URL: the page roc-syntax://platform/boink/doc/recipes, "Deploy a site".
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-html-EiVHtUFJEwpGyPN1ezJYqgmpHwK5FPVd5NfFvm7tUdu.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-web-2eeGfu6Ti6pj8XHMrrxamuzth99SRvtvniwAmZPQZ2b1.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import core.TestHost
import Route
import Routes

Model : Routes.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |flags, ctx| Routes.init!(flags, ctx)

view : View(Model)
view = Routes.view

ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Routes.ops

# The flags of a routed app are lines: the URL, the history index, then the root layout's
# `init` text. `Routes.start` makes the model for them, without a host.
at : Str, Str -> Model
at = |url, user| Routes.start("${url}\n0\n${user}")

expect Route.href(PostsId({ id: 3 })) == "/posts/3"
expect Route.href(LangDocs({ lang: Err(Missing) })) == "/docs"
expect at("/posts/3", "").route == PostsId({ id: 3 })
expect at("/posts/new", "").route == PostsNew
expect at("/posts/abc", "").route == Path({ path: ["posts", "abc"] })
expect at("/fr/docs", "").route == LangDocs({ lang: Ok("fr") })
expect at("/login", "").route == Login

# The guard: signed out, the page does not render and the verdict is the redirect.
expect {
	m = at("/posts/new", "")
	h = TestHost.start(view, m)
	!h.html().contains("id=\"new-post\"") and Routes.verdict(m) == Redirect(Login)
}

expect TestHost.start(view, at("/posts/new", "ann")).html().contains("id=\"new-post\"")
