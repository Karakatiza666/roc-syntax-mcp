## `.steps` files: a `<script>` block at the top is copied as it is, a `# Title` line becomes
## the heading, and every other line that is not blank becomes one item of a list.
import plugin.BoinkPlugin exposing [Anchor, Config, Diag, Env, Input, Output, Plugin, Run]

Steps :: [].{

	## The options that Build.roc passes to `BoinkPlugin.use`. roc checks them against this type.
	Options : { numbered : Bool, heading : Str }

	plugin : Plugin(Options, Options)
	plugin = {
		name: "steps",
		# boink caches each transform under the plugin's name, version and code: bump the
		# version when the output changes. A plugin with no version is never cached.
		version: "0.1.0",
		configure: configure,
		transform: transform,
	}
}

# `configure` runs once per build. `Err(text)` stops the build with PLUGIN CONFIG at the
# `use` line of Build.roc. `claims` are the extensions this plugin takes over; `virtual`
# names modules that have no file (a `load` hook makes them).
configure : Steps.Options, Env -> Try((Config, Steps.Options), Str)
configure = |opts, _env|
	if ["h1", "h2", "h3"].contains(opts.heading) {
		Ok(({ claims: [".steps"], virtual: [] }, opts))
	} else {
		Err("`heading` is `${opts.heading}`: give \"h1\", \"h2\" or \"h3\".")
	}

# One output line and where it comes from: copied text gets a run (boink maps every column
# of it back), a tag the plugin writes gets an anchor (boink maps it to that input place).
Line : { text : Str, runs : List(Run), anchors : List(Anchor) }

copied : U32, Str -> Line
copied = |src_line, text| { text, runs: [{ out_line: 0, out_col: 1, src_line, src_col: 1, len: text.count_utf8_bytes().to_u32_wrap() }], anchors: [] }

# `<tag>text</tag>`: the text is a run from `src_col`, the open tag an anchor at the line.
wrapped : U32, U32, Str, Str -> Line
wrapped = |src_line, src_col, tag, text| {
	open = "<${tag}>"
	{
		text: "${open}${text}</${tag}>",
		runs: [{ out_line: 0, out_col: open.count_utf8_bytes().to_u32_wrap() + 1, src_line, src_col, len: text.count_utf8_bytes().to_u32_wrap() }],
		anchors: [{ out_line: 0, out_col: 1, src_line, src_col: 1 }],
	}
}

written : U32, Str -> Line
written = |src_line, text| { text, runs: [], anchors: [{ out_line: 0, out_col: 1, src_line, src_col: 1 }] }

# Every hook is pure: boink gives the file's name and bytes (and the bytes of the `deps` the
# last run named), and the plugin gives boink template text. `Err(diags)` is the plugin's own
# error, which boink shows at the line and column of the `.steps` file.
transform : Steps.Options, Input -> Try(Output, List(Diag))
transform = |opts, input| {
	src = input.text.split_on("\n")
	script_end = src.find_first_index(|l| l.trim() == "</script>") ?? 0
	has_script = src.first().map_ok(|l| l.starts_with("<script")) ?? Bool.False
	head_n = if has_script script_end + 1 else 0
	numbered = src.map_with_index(|l, i| (i.to_u32_wrap() + 1, l))
	head = numbered.take_first(head_n).map(|(n, l)| copied(n, l))
	body = numbered.drop_first(head_n).keep_if(|(_, l)| l.trim() != "")
	items = body.keep_if(|(_, l)| !l.starts_with("# "))
	if items.is_empty() {
		Err([{ line: 1, col: 1, title: "NO STEPS", text: "`${input.file}` has no step lines. Write one step per line under the `# Title` line." }])
	} else {
		list = if opts.numbered "ol" else "ul"
		at = (body.first() ?? (1, "")).0
		titles = body.keep_if(|(_, l)| l.starts_with("# ")).map(|(n, l)| wrapped(n, 3, opts.heading, l.drop_prefix("# ")))
		lines =
			head
				.append(written(at, "<section>"))
				.concat(titles)
				.append(written(at, "<${list}>"))
				.concat(items.map(|(n, l)| wrapped(n, 1, "li", l)))
				.append(written(at, "</${list}>"))
				.append(written(at, "</section>"))
		Ok(render(lines))
	}
}

# Joins the lines and puts each run and anchor on its output line (1-based).
render : List(Line) -> Output
render = |lines| {
	placed = lines.map_with_index(|line, i| {
		n = i.to_u32_wrap() + 1
		{
			text: line.text,
			runs: line.runs.map(|r| { ..r, out_line: n }),
			anchors: line.anchors.map(|a| { ..a, out_line: n }),
		}
	})
	{
		kind: Boink,
		# `List(Str)` has no `join_with` method: it is `Str.join_with(list, sep)`.
		text: Str.join_with(placed.map(|l| l.text), "\n"),
		runs: placed.map(|l| l.runs).join().keep_if(|r| r.len > 0),
		anchors: placed.map(|l| l.anchors).join(),
		deps: [],
	}
}

expect configure({ numbered: Bool.True, heading: "h9" }, { boink: "0.0.2", schema: "html" }).is_err()
expect transform({ numbered: Bool.True, heading: "h2" }, { file: "A.steps", text: "# Only a title\n", deps: [] }).is_err()
expect
	match transform({ numbered: Bool.True, heading: "h2" }, { file: "A.steps", text: "# Tea\nBoil\nSteep", deps: [] }) {
		Ok(out) => out.text == "<section>\n<h2>Tea</h2>\n<ol>\n<li>Boil</li>\n<li>Steep</li>\n</ol>\n</section>"
		Err(_) => Bool.False
	}
