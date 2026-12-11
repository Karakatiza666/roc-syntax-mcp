## The app that imports the generated Greet module.
app [main!] { pf: platform "https://github.com/example/frozen-v1/releases/download/1.2.3/AAAA.tar.br" }

import pf.Widget
import Greet

main! = |_args| Ok(Widget.render!(Greet.view("hi")))
