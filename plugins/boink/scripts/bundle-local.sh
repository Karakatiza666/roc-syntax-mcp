#!/usr/bin/env bash
# Local Boink release bundles for this plugin, before Boink has a public release.
#
# Not part of the plugin (package.json `files` leaves it out). It puts the bundles the
# plugin pins into the Roc package cache by hash, so that `roc check`, `plugin index` and
# `plugin validate` work offline against URLs that do not exist yet:
#
#   https://github.com/Karakatiza666/roc-boink/releases/download/$VERSION/<name>-<hash>.tar.zst
#
# From upstream's own release directory ($BOINK/dist/$VERSION, scripts/release.sh), copied
# byte for byte:
#   roc-boink-core          packages/core
#   roc-boink-html          packages/html (pins core)
#   roc-boink-html-widgets  packages/ui (pins core and html)
#   roc-boink-web           platforms/web, release flavor, release host (wasm32)
# Made here, because upstream's release.sh has no such bundle (see ../UPSTREAM):
#   roc-boink-blitz         platforms/blitz as a URL platform, x64glibc target, the SDK's
#                           dist host (upstream ships Blitz as an SDK archive only)
#   roc-boink-spec          packages/spec (pins core), the .scm spec runner
#
# The names follow upstream's rule. The Roc nightly identifies a URL package by its URL with
# the version segment and the hash removed (src/compile/package_resolution.zig,
# urlGroupKey), so each bundle of one release has its own `<name>-` before the hash.
#
# Inputs (build them first; see ../UPSTREAM for the commands):
#   $BOINK/dist/$VERSION/urls.txt                            scripts/release.sh $VERSION
#   $BOINK/.tmp/blitz-release/roc-boink-blitz-$VERSION-x86_64-linux/
#                                                            scripts/package-blitz.sh sdk $VERSION
#
# Usage: plugins/boink/scripts/bundle-local.sh [VERSION]   (from the roc-syntax-mcp root)
#   BOINK  the Boink checkout (default ../roc-boink)
#   ROC    the compiler (default $BOINK/tools/roc/roc, the pinned nightly)
#   OUT    output directory (default .tmp/boink-dist/$VERSION)
# Writes nothing in the Boink checkout.
set -euo pipefail
version=${1:-0.0.1}
root=$(pwd)
boink=$(cd "${BOINK:-$root/../roc-boink}" && pwd)
roc=${ROC:-$boink/tools/roc/roc}
out=${OUT:-$root/.tmp/boink-dist/$version}
base=https://github.com/Karakatiza666/roc-boink/releases/download/$version
stage=$root/.tmp/boink-stage/$version
export TMPDIR=$root/.tmp/tmp
mkdir -p "$TMPDIR"

dist=$boink/dist/$version
sdk=$boink/.tmp/blitz-release/roc-boink-blitz-$version-x86_64-linux
[ -f "$dist/urls.txt" ] || { echo "no release directory $dist: run scripts/release.sh $version in $boink" >&2; exit 1; }
[ -f "$sdk/platforms/blitz/targets/x64glibc/libhost.a" ] || { echo "no Blitz SDK stage $sdk: run scripts/package-blitz.sh sdk $version in $boink" >&2; exit 1; }

rm -rf "$stage" "$out"
mkdir -p "$stage" "$out"
# The server binds port 0 and writes the port it got, so no other run can take it.
python3 -I -c '
import functools, http.server, os, sys
handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=sys.argv[1])
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
with open(sys.argv[2] + ".new", "w") as f:
    f.write(str(server.server_port))
os.rename(sys.argv[2] + ".new", sys.argv[2])
server.serve_forever()
' "$out" "$stage/port" > "$stage/server.log" 2>&1 &
server=$!
trap 'kill $server 2> /dev/null || true' EXIT
for _ in $(seq 100); do [ -f "$stage/port" ] && break; sleep 0.1; done
port=$(cat "$stage/port")

replace() { # file old new
	python3 -I - "$1" "$2" "$3" << 'EOF'
import sys
path, old, new = sys.argv[1:]
s = open(path).read()
if old not in s:
    sys.exit(f"{path}: text not found: {old!r}")
open(path, "w").write(s.replace(old, new))
EOF
}

# Bundle directory $1 (main.roc first, then every other file in it) as
# $out/$2-<hash>.tar.zst; print that name.
bundle() {
	local dir=$1 name=$2 tmp=$stage/out-$2 log got files
	rm -rf "$tmp"
	mkdir -p "$tmp"
	mapfile -t files < <(cd "$dir" && find . -type f ! -path ./main.roc | sed 's#^\./##' | LC_ALL=C sort)
	log=$(cd "$dir" && "$roc" bundle --output-dir "$tmp" --compression 19 main.roc "${files[@]}" 2>&1) || true
	got=$(ls "$tmp" | grep '\.tar\.zst$' || true)
	if [ -z "$got" ] || [ "$(printf '%s\n' "$got" | wc -l)" -ne 1 ]; then
		printf '%s\n' "$log" >&2
		echo "bundle of $dir failed" >&2
		exit 1
	fi
	mv "$tmp/$got" "$out/$name-$got"
	printf '%s\n' "$name-$got"
}

# Put bundle $1 (a package or a platform, $2) into the Roc cache, keyed by its hash, through
# the local server: an app that names the bundle's release URL then finds it there.
seed() {
	local dir=$stage/seed h=${1##*-}
	h=${h%.tar.zst}
	mkdir -p "$dir"
	if [ "$2" = platform ]; then
		printf 'app [] {\n\tpf: platform "http://127.0.0.1:%s/%s",\n}\n' "$port" "$1" > "$dir/main.roc"
	else
		printf 'package [] {\n\tdep: "http://127.0.0.1:%s/%s",\n}\n' "$port" "$1" > "$dir/main.roc"
	fi
	"$roc" deps "$dir/main.roc" > /dev/null 2>&1 || true
	[ -d "$HOME/.cache/roc/packages/$h" ] || { echo "cannot seed $1 into the Roc cache" >&2; exit 1; }
}

# Upstream's bundles, by name from its urls.txt. Core first: the others pin it.
upstream() { # name package|platform
	local url file
	url=$(awk -v n="$1" '$1 == n { print $2 }' "$dist/urls.txt")
	[ -n "$url" ] || { echo "$dist/urls.txt names no $1" >&2; exit 1; }
	file=${url##*/}
	[ "$url" = "$base/$file" ] || { echo "$1 is at $url, not under $base" >&2; exit 1; }
	cp "$dist/$file" "$out/$file"
	seed "$file" "$2"
	printf '%s\n' "$file"
}
core=$(upstream roc-boink-core package)
html=$(upstream roc-boink-html package)
widgets=$(upstream roc-boink-html-widgets package)
web=$(upstream roc-boink-web platform)
core_url=$base/$core

# roc-boink-blitz (platforms/blitz): main.roc and the modules it imports, the x64glibc
# target from the SDK stage (dist host, debug info stripped, hermetic C runtime), and the
# SDK's license files, which cover the host. The SDK's main.roc names core by the release
# URL already. Not the flavors (ops.roc, keep.roc, ops_dev.roc, ...): each is another
# platform root, so a URL release needs one bundle for each flavor.
d=$stage/blitz
mkdir -p "$d/targets/x64glibc"
for m in main Args Clipboard Desktop File Host Process Task Timer WebSocket Window; do cp "$sdk/platforms/blitz/$m.roc" "$d/"; done
cp "$sdk"/platforms/blitz/targets/x64glibc/* "$d/targets/x64glibc/"
grep -qF "core: \"$core_url\"" "$d/main.roc" || { echo "the SDK's platforms/blitz/main.roc does not name $core_url" >&2; exit 1; }
# `roc bundle` refuses a target whose files are missing, and only x64glibc is built here:
# drop the other targets (arm64glibc, x64mingw, arm64mac, x64mac) and their comments.
python3 -I - "$d/main.roc" << 'EOF'
import re, sys
path = sys.argv[1]
s = open(path).read()
for t in ("arm64glibc", "x64mingw", "arm64mac", "x64mac"):
    s, n = re.subn(r"(\t\t#[^\n]*\n)*\t\t%s: \{\n.*?\n\t\t\},\n" % t, "", s, count=1, flags=re.S)
    if n != 1:
        sys.exit(f"{path}: target {t} not found")
open(path, "w").write(s)
EOF
(cd "$sdk" && find LICENSE THIRD_PARTY_NOTICES.md THIRD_PARTY_LICENSES.md licenses -type f 2> /dev/null) | while IFS= read -r f; do
	mkdir -p "$d/$(dirname "$f")"
	cp "$sdk/$f" "$d/$f"
done
blitz=$(bundle "$d" roc-boink-blitz)
seed "$blitz" platform

# roc-boink-spec (packages/spec): the `.scm` spec runner (Native.check). Emit.roc embeds
# specs/every.scm, so that file goes in the bundle too.
s=$stage/spec
mkdir -p "$s/specs"
cp "$boink"/packages/spec/*.roc "$s/"
cp "$boink"/packages/spec/specs/every.scm "$s/specs/"
replace "$s/main.roc" 'core: "../core/main.roc"' "core: \"$core_url\""
cp "$boink/LICENSE" "$s/"
spec=$(bundle "$s" roc-boink-spec)
seed "$spec" package

cat > "$out/urls.txt" << EOF
roc-boink-core $base/$core
roc-boink-html $base/$html
roc-boink-html-widgets $base/$widgets
roc-boink-web $base/$web
roc-boink-blitz $base/$blitz
roc-boink-spec $base/$spec
EOF
ls -l "$out" >&2
cat "$out/urls.txt"
