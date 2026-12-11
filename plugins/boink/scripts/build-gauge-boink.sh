#!/usr/bin/env bash
# Author-side, not packed. Builds a boink with the `gauge` target of
# templates/boink_frontend, from the Boink sources at a tag, into .tmp/boink-gauge
# (schemas are compiled into boink, so a new frontend needs its own build; that topic's
# app.roc shows the three lines this script adds). scripts/gen-templates.sh uses it.
#   plugins/boink/scripts/build-gauge-boink.sh [TAG]   (from the roc-syntax-mcp root;
#                                                       TAG default 0.0.2)
#   BOINK_SRC  the Boink checkout (default ../roc-shpadoinkle), read with git archive and
#              for its tools/zig; nothing there changes
set -euo pipefail
root=$(pwd)
tag=${1:-0.0.2}
R=$(cd "${BOINK_SRC:-$root/../roc-shpadoinkle}" && pwd)
G=$root/.tmp/boink-gauge
P=$root/plugins/boink/templates/boink_frontend/gauge/boink.zon
rm -rf "$G/zig" "$G/hostlib" "$G/packages" "$G/templates"
mkdir -p "$G"
# boink imports the URL rules of the hosts (build.zig: the module `urls`), and embeds
# templates/new, the apps of `boink new`.
git -C "$R" archive "$tag" zig/boink hostlib/urls.zig packages/core/boink.zon packages/dvui/boink.zon \
  packages/html/boink.zon packages/macos/boink.zon templates/new | tar -x -C "$G"
mkdir -p "$G/packages/gauge"
cp "$P" "$G/packages/gauge/boink.zon"
python3 -I - "$G/zig/boink/build.zig" "$G/zig/boink/src/schema.zig" <<'PY'
import sys, re
b, s = sys.argv[1:]
t = open(b).read()
# addModules in build.zig is the one list of the modules boink imports by name.
anchor = re.search(r'\n(\s*)\.\{ "macos_boink", "packages/macos/boink\.zon" \},\n', t)
assert anchor, "no macos_boink entry in build.zig addModules"
line = anchor.group(1) + '.{ "gauge_boink", "packages/gauge/boink.zon" },\n'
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
# The target list grows with each release (0.0.2 adds &blitz), so append to whatever it holds.
m = re.search(r'pub const targets = \[_\]\*const Schema\{ ([^}]*) \};', t)
assert m, "no targets list in schema.zig"
t = t[:m.end(1)] + ', &gauge' + t[m.end(1):]
m = re.search(r'\n(\s*)\.\{ \.name = "macos", \.s = macos_file \},\n', t)
assert m
t = t[:m.end()] + m.group(1) + '.{ .name = "gauge", .s = gauge_file },\n' + t[m.end():]
m = re.search(r'\npub const macos: Schema = resolve\(macos_file\);\n', t)
assert m
t = t[:m.end()] + '/// The Gauge schema with core (a frontend outside this repository).\npub const gauge: Schema = resolve(gauge_file);\n' + t[m.end():]
open(s, "w").write(t)
PY
cd "$G/zig/boink"
TMPDIR=$root/.tmp/tmp systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 "$R/tools/zig/zig" build -Dversion="$tag"
ls -la zig-out/bin/boink
