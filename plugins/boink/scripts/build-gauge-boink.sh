#!/usr/bin/env bash
# Author-side, not packed. Builds a boink with the `gauge` target of
# templates/boink_frontend, from the Boink checkout's current commit, into .tmp/boink-gauge
# (schemas are compiled into boink, so a new frontend needs its own build; that topic's
# app.roc shows the three lines this script adds). scripts/gen-templates.sh uses it.
#   plugins/boink/scripts/build-gauge-boink.sh     (from the roc-syntax-mcp root)
#   BOINK_SRC  the Boink checkout (default ../roc-boink)
set -euo pipefail
root=$(pwd)
R=$(cd "${BOINK_SRC:-$root/../roc-boink}" && pwd)
G=$root/.tmp/boink-gauge
P=$root/plugins/boink/templates/boink_frontend/gauge/boink.zon
mkdir -p "$G/zig/boink" "$G/hostlib" "$G/packages"/{core,dvui,html,macos,gauge}
rm -rf "$G/zig/boink/src"
cp -r "$R/zig/boink/src" "$G/zig/boink/src"
cp "$R/zig/boink/build.zig" "$G/zig/boink/build.zig"
# boink imports the URL rules of the hosts (build.zig: the module `urls`).
cp "$R/hostlib/urls.zig" "$G/hostlib/urls.zig"
for p in core dvui html macos; do cp "$R/packages/$p/boink.zon" "$G/packages/$p/boink.zon"; done
cp "$P" "$G/packages/gauge/boink.zon"
python3 -I - "$G/zig/boink/build.zig" "$G/zig/boink/src/schema.zig" <<'PY'
import sys, re
b, s = sys.argv[1:]
t = open(b).read()
anchor = re.search(r'\n(\s*)mod\.addAnonymousImport\("[a-z_]+_boink"[^\n]*\n', t)
assert anchor, "no addAnonymousImport in build.zig"
ind = anchor.group(1)
line = f'{ind}mod.addAnonymousImport("gauge_boink", .{{ .root_source_file = b.path("../../packages/gauge/boink.zon") }});\n'
t = t[:anchor.end()] + line + t[anchor.end():]
open(b, "w").write(t)
t = open(s).read()
def rep(old, new):
    global t
    assert t.count(old) == 1, old
    t = t.replace(old, new)
m = re.search(r'\nconst (\w+)_file: Schema = @import\("\w+_boink"\);\n', t)
assert m
t = t[:m.end()] + 'const gauge_file: Schema = @import("gauge_boink");\n' + t[m.end():]
rep('pub const targets = [_]*const Schema{ &html, &dvui, &macos };', 'pub const targets = [_]*const Schema{ &html, &dvui, &macos, &gauge };')
m = re.search(r'\n(\s*)\.\{ \.name = "macos", \.s = macos_file \},\n', t)
assert m
t = t[:m.end()] + m.group(1) + '.{ .name = "gauge", .s = gauge_file },\n' + t[m.end():]
m = re.search(r'\npub const macos: Schema = resolve\(macos_file\);\n', t)
assert m
t = t[:m.end()] + '/// The Gauge schema with core (a frontend outside this repository).\npub const gauge: Schema = resolve(gauge_file);\n' + t[m.end():]
open(s, "w").write(t)
PY
cd "$G/zig/boink"
TMPDIR=$root/.tmp/tmp systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 "$R/tools/zig/zig" build
ls -la zig-out/bin/boink
