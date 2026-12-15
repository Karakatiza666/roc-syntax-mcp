## Typed storage (core `Stored`) and the codecs (core `Codec`, `MsgPack`, `FormUrl`), Boink 0.0.4.
## Settings.boink is the template. The `expect`s here and in its script prove the codec
## behavior: run them with `boink test app.roc`. When it stops with "Segmentation fault
## (SIGSEGV) in the Roc compiler ... monotype" after an edit, the compile cache is stale:
## `boink test --no-cache app.roc` passes.
##
## | Need | In a template | In a handler (`ctx`, a reply) | In a task (`io`, direct style) |
## |---|---|---|---|
## | A key | `Stored.local(name, codec)` (kept across starts), `Stored.session(name, codec)` (until quit) | | |
## | Keep a `Str` field in step | `<boink:persist stored={k} bind:value={f} onproblem={\|p\| ...} />` | | |
## | Read | | `ctx.load!(k, \|r\| \|m\| ...)`, `r : Try(a, Stored.ReadErr)` | `io.load!(k)` |
## | Write | | `ctx.store!(k, v, \|r\| \|m\| ...)` | `io.store!(k, v)` |
## | Remove, list, clear an area | | `forget!(k, ..)`, `stored_keys!(Local, ..)`, `clear_stored!(Local, ..)` | the same names on `io` |
## | Ask not to evict | | `durable_storage!(\|r\| ...)` | `io.durable_storage!()` |
##
## The 0.0.4 changelog removes the string calls: `storage_get!` is `load!` of a
## `Stored(Str)` with `Codec.text`, `storage_set!` is `store!`, `storage_remove!` is `forget!`,
## `storage_keys!` is `stored_keys!(Local)`, and each `session_*` call is a `Stored.session` key.
##
## | Codec | Bytes | Use |
## |---|---|---|
## | `Codec.msgpack({})` | MessagePack, no version byte (base64 text in a text store) | records; exact for every number |
## | `Codec.json({})` | JSON text; a tag with no payload is `"Dark"` | a value another tool reads; `NaN` is `Unencodable("NaN")` |
## | `Codec.text` (a value, no `({})`) | the UTF-8 text as it is | a `Str` |
## | `Codec.bytes(media_type)` | the bytes | a blob |
## | `Codec.form({})` | `a=1&b=x` | a flat record: HTTP form bodies, a query |
##
## Where a host keeps the data (per the 0.0.4 changelog, ST4 to ST6): the web uses `localStorage`
## and `sessionStorage` (msgpack bytes as base64 text); Blitz and DVUI share one file,
## `boink-storage.json` (msgpack bytes as base64 text), and a local write replies after the
## file's atomic write; macOS uses the `boink.storage` dictionary of UserDefaults (no `Quota`).
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-core-6K9CeJ11m8SMhoGGPrS7LT6AoXW8FjHWnUsF6frBafCf.tar.zst",
	html: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-html-FvwTRcQpNQFdMLZHa8CioYKD4WXxzheJFJ1DGzcxoSBg.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.4/roc-boink-blitz-Fi8AzUT4ze6sjUYWPS2oJNzbqKYDfUGXTwbGjYGZWgni.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import core.Codec
import core.MsgPack
import core.FormUrl
import Settings

Model : Settings.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Settings.init!(args, ctx)

view : View(Model)
view = Settings.view

# The op list that boink generates; `main` names it, so the platform runs it.
ops : (U32 -> Ctx(Model)), (U32, View(Model) => {}) -> Template(Model)
ops = Settings.ops

# ---- codecs, run by `boink test app.roc` ----

# MessagePack bytes: a record is a map of its field names, a number takes its shortest form.
expect MsgPack.encode({ n: 5.U8 }) == [0x81, 0xA1, 0x6E, 0x05]

expect MsgPack.encode(300.U16) == [0xCD, 0x01, 0x2C] and MsgPack.encode(-1.I64) == [0xFF]

# A tag is an array of its name and its payloads; `Dark` alone is `[0x91, "Dark"]`.
expect MsgPack.encode(Run(3.U64)) == [0x92, 0xA3, 0x52, 0x75, 0x6E, 0x03]

expect MsgPack.encode(Dark) == [0x91, 0xA4, 0x44, 0x61, 0x72, 0x6B]

expect {
	p : Settings.Prefs
	p = { theme: Dark, size: 16, recent: ["a.txt"], zoom: Ok(120) }
	c = Codec.msgpack({})
	c.decode(c.encode(p) ?? []) == Ok(p)
}

# `MsgPack.parse` needs the type: annotate the result. Fields in another order read, and a
# field the type lacks (`b`) is skipped.
expect {
	got : Try({ a : U8 }, MsgPack.Err)
	got = MsgPack.parse([0x82, 0xA1, 0x62, 0x01, 0xA1, 0x61, 0x02])
	got == Ok({ a: 2 })
}

# A required field that is absent is `MissingField` (no name); through a Codec the reason
# is "msgpack: missing field". A `Try(_, [Missing])` field is `Err(Missing)` instead.
expect {
	got : Try({ a : U8, b : U8 }, MsgPack.Err)
	got = MsgPack.parse(MsgPack.encode({ a: 1.U8 }))
	got == Err(MissingField)
}

expect {
	got : Try({ a : U8, b : U8 }, [Invalid(Str)])
	got = Codec.msgpack({}).decode(MsgPack.encode({ a: 1.U8 }))
	got == Err(Invalid("msgpack: missing field"))
}

expect {
	got : Try({ a : U8, b : Try(U8, [Missing]) }, MsgPack.Err)
	got = MsgPack.parse(MsgPack.encode({ a: 1.U8 }))
	got == Ok({ a: 1, b: Err(Missing) })
}

# A number that does not fit the type is refused at its byte; so are trailing bytes.
expect {
	got : Try(U8, MsgPack.Err)
	got = MsgPack.parse(MsgPack.encode(300.U16))
	got == Err(InvalidMsgPack(0))
}

expect {
	got : Try(U8, MsgPack.Err)
	got = MsgPack.parse([0x05, 0x06])
	got == Err(InvalidMsgPack(1))
}

# A renamed or removed tag does not read: use `or_older` (Settings.boink).
expect {
	got : Try([Light, Dark], MsgPack.Err)
	got = MsgPack.parse(MsgPack.encode(Blue))
	got == Err(InvalidMsgPack(0))
}

# JSON: the reason names the field. A U64 above 2^53 is exact here (another reader of the
# text may round it).
expect {
	got : Try({ a : U8, b : U8 }, [Invalid(Str)])
	got = Codec.json({}).decode("{\"a\":1}".to_utf8())
	got == Err(Invalid("Missing field: b"))
}

expect {
	big = 1152921504606846977.U64
	got : Try(U64, [Invalid(Str)])
	got = Codec.json({}).decode(Codec.json({}).encode(big) ?? [])
	got == Ok(big)
}

expect Codec.json({}).encode(F64.nan) == Err(Unencodable("NaN"))

expect Codec.text.decode([0xFF]) == Err(Invalid("not UTF-8"))

# `Codec.bytes` changes nothing; its media type is the `Content-Type` of an HTTP body.
expect {
	png = Codec.bytes("image/png")
	png.encode([1, 2]) == Ok([1, 2]) and png.media_type == "image/png"
}

# Forms: the pairs come in field-name order, a List field repeats its key, a space is `+`.
expect FormUrl.encode({ q: "a b", tags: ["x", "y"] }) == Ok("q=a+b&tags=x&tags=y".to_utf8())

# A nested record (also a tuple or a tag with a payload) has no form. The check is at run
# time: it compiles, then `encode` gives `Unencodable("form: nested")`.
expect FormUrl.encode({ q: "a", page: { n: 1.U8 } }) == Err(Unencodable("form: nested"))

# An optional field must have the type `Try(_, [Missing])`. With no annotation, `n: Ok(2)`
# is a tag with a payload, so it is "form: nested" too.
expect Codec.form({}).encode({ q: "x", n: Ok(2.U8) }) == Err(Unencodable("form: nested"))

expect {
	Query : { q : Str, n : Try(U8, [Missing]), sort : [Asc, Desc] }
	a : Query
	a = { q: "a&b", n: Ok(2), sort: Desc }
	b : Query
	b = { q: "x", n: Err(Missing), sort: Asc }
	Codec.form({}).encode(a) == Ok("n=2&q=a%26b&sort=Desc".to_utf8()) and Codec.form({}).encode(b) == Ok("q=x&sort=Asc".to_utf8())
}

# Reading: `+` and `%20` are spaces, unknown keys are skipped, a scalar that repeats keeps
# the last value, and a required field that is absent names it.
expect {
	got : Try({ q : Str, page : Try(U8, [Missing]) }, FormUrl.Err)
	got = FormUrl.parse("q=a%20b+c&zzz=1".to_utf8())
	got == Ok({ q: "a b c", page: Err(Missing) })
}

expect {
	got : Try({ q : Str }, FormUrl.Err)
	got = FormUrl.parse("q=1&q=2".to_utf8())
	got == Ok({ q: "2" })
}

expect {
	got : Try({ q : Str }, FormUrl.Err)
	got = FormUrl.parse("x=1".to_utf8())
	got == Err(InvalidForm("form: missing field q"))
}
