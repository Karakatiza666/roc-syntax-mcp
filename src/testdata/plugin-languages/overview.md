# tpl-demo

A view is a template:

```tpl
<p>Hello, {name}!</p>
```

And Roc:

```roc
main! = |_args| Ok(Widget.render!("hi"))
```
