## A card, from a template.
app [main!] { pf: platform "https://github.com/example/frozen-v1/releases/download/1.2.3/AAAA.tar.br" }

import pf.Widget

main! = |_args| Ok(Widget.render!("card"))
