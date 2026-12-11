## Animations on the macOS platform (AppKit): `in:`, `out:`, `transition:` and `animate:flip`
## in a .boink template, played by Core Animation from `macos.MacAnim` specs with no Roc call
## at run time. Anims.boink is the template; boink compiles it into the vendored Anims.roc.
##
## | Kind | Where | Options |
## |---|---|---|
## | `fade` | any element | `duration` (400), `delay`, `easing` |
## | `fly`, `slide`, `scale` | any element | `duration`, `delay`, `timing`: `Curve(easing)` or `Spring({ mass, stiffness, damping })` |
## | `animate:flip` | an `{#each}` item | `duration`, `delay`, `easing`: never a spring |
## | `transition:swap` | a `<vstack>`, `<hstack>` or `<form>` around an `{#if}` | `kind`: `Fade`, `Push(edge)`, `MoveIn(edge)`, `Reveal(edge)`; `duration` (250); no easing |
## | `in:disclose`, `out:disclose` | a direct child of a `<vstack>` or `<hstack>` | `duration` (250) |
## | `row_fade`, `row_slide`, `in:row_gap` | the `<row>` of a `<list>` item | `row_slide`: `dir` (`Up`, `Down`, `Left`, `Right`); AppKit fixes duration and curve |
## | your own kind | any element | a script function `{} -> MacAnim`, often `MacAnim.keyframes` |
##
## Modifiers: `|always` plays under Reduce Motion too (otherwise a push, move-in or reveal
## swap is a fade, a row slide or gap is a row fade, and the layer kinds are instant);
## `|global` also plays when an enclosing block mounts or unmounts. `blur`, `css`, `crossfade`,
## `draw` and `fold` are the boink error REFUSED KIND here: a layer animates only opacity and
## transform.
app [Model, main] {
  pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-macos-Dy5Nr2kJHodQaKi4FuWkGhcXfzMPDHiAZfMabg2E47oR.tar.zst",
  core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-core-BXRowEXKLkwqWwqAQW3Cm6zWyb2FL9AptfvBG9v3YHSu.tar.zst",
  macos: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.2/roc-boink-appkit-CCWqnHodkDwDBPHicSMHMxWxAZVYuq7iSe5dvCczwGsQ.tar.zst",
}

# The macOS platform draws from `ops` only, so `main` must name it. An app without `ops`
# stops at the start ("This app has no template"), and `boink build` refuses one whose
# directory has no .boink file (NO TEMPLATE). The platform bundle links on Apple silicon,
# macOS 15 or later (`boink new my-app --platform=macos`, then `boink build app.roc` on the
# Mac); `roc check` and `boink check` also run on Linux.
import core.App
import core.View
import core.Ctx
import core.Template
import Anims

Model : Anims.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Anims.init!(args, ctx)

view : View(Model)
view = Anims.view

ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Anims.ops
