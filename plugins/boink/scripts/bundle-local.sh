#!/usr/bin/env bash
# Local Boink release bundles for this plugin, before Boink has a public release.
#
# Not part of the plugin (package.json `files` leaves it out). It rebuilds the four
# bundles the plugin pins and puts them into the Roc package cache by hash, so that
# `roc check`, `plugin index` and `plugin validate` work offline against URLs that
# do not exist yet:
#
#   https://github.com/Karakatiza666/roc-boink/releases/download/$VERSION/<layer>-<hash>.tar.zst
#
#   core-<hash>     boink           packages/core
#   html-<hash>     boink-html      packages/html (pins core)
#   desktop-<hash>  boink-desktop   platforms/desktop, x64glibc target, the SDK's dist host
#   signals-<hash>  boink-signals   platforms/web, release flavor, release host (wasm32)
#   spec-<hash>     boink-spec      packages/spec (pins core), the .scm spec runner
#
# Why the `<layer>-` prefix: the Roc nightly identifies a URL package by its URL with
# the version segment and the hash removed (src/compile/package_resolution.zig,
# urlGroupKey). Four bundles named `<hash>.tar.zst` in one release are then one
# package served with four hashes, and `roc check` fails with "conflicting package
# contents". The prefix is part of the identity, so each layer is its own package.
# upstream scripts/release.sh names them `<hash>.tar.zst`, which this nightly refuses
# in any app that pins two of them. See ../UPSTREAM.
#
# Inputs (build them first, each capped; see ../UPSTREAM for the commands):
#   $BOINK/platforms/web/targets/release/wasm32/host.wasm   tools/zig/zig build host boink
#   $BOINK/zig-out/bin/boink                                 (same)
#   $BOINK/.tmp/desktop-release/boink-desktop-sdk-$VERSION-x86_64-linux/
#                                                            scripts/package-desktop.sh sdk $VERSION
#
# Usage: plugins/boink/scripts/bundle-local.sh [VERSION]   (from the roc-syntax-mcp root)
#   BOINK  the Boink checkout (default ../roc-shpadoinkle)
#   ROC    the compiler (default the f25da45 nightly at the repo root)
#   OUT    output directory (default .tmp/boink-dist/$VERSION)
#   PORT   local port for the cache seed (default 8798)
# Writes nothing in the Boink checkout except its gitignored .tmp/.
set -euo pipefail
version=${1:-0.0.1}
root=$(pwd)
boink=$(cd "${BOINK:-$root/../roc-shpadoinkle}" && pwd)
roc=${ROC:-$root/roc_nightly-linux_x86_64-2026-11-15-f25da45/roc}
out=${OUT:-$root/.tmp/boink-dist/$version}
port=${PORT:-8798}
base=https://github.com/Karakatiza666/roc-boink/releases/download/$version
stage=$root/.tmp/boink-stage/$version
export TMPDIR=$root/.tmp/tmp
mkdir -p "$TMPDIR"
cap() { systemd-run --user --scope --quiet -p MemoryMax=16G -p MemorySwapMax=0 timeout 600 "$@"; }

sdk=$boink/.tmp/desktop-release/boink-desktop-sdk-$version-x86_64-linux
[ -f "$boink/platforms/web/targets/release/wasm32/host.wasm" ] || { echo "no web release host: run tools/zig/zig build host boink in $boink" >&2; exit 1; }
[ -x "$boink/zig-out/bin/boink" ] || { echo "no zig-out/bin/boink in $boink" >&2; exit 1; }
[ -f "$sdk/platforms/desktop/targets/x64glibc/libhost.a" ] || { echo "no desktop SDK stage $sdk: run scripts/package-desktop.sh sdk $version in $boink" >&2; exit 1; }

rm -rf "$stage" "$out"
mkdir -p "$stage" "$out"
(cd "$out" && exec python3 -m http.server "$port" --bind 127.0.0.1 > /dev/null 2>&1) &
server=$!
trap 'kill $server 2> /dev/null || true' EXIT
for _ in $(seq 50); do curl -s -o /dev/null "http://localhost:$port/" && break; sleep 0.1; done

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

# Bundle directory $1 (main.roc first) as $out/$2-<hash>.tar.zst; print that name.
bundle() {
	local dir=$1 layer=$2
	shift 2
	local tmp=$stage/out-$layer log name
	rm -rf "$tmp"
	mkdir -p "$tmp"
	log=$(cd "$dir" && cap "$roc" bundle --output-dir "$tmp" --compression 19 main.roc "$@" 2>&1) || true
	name=$(ls "$tmp" | grep '\.tar\.zst$' || true)
	if [ -z "$name" ] || [ "$(printf '%s\n' "$name" | wc -l)" -ne 1 ]; then
		printf '%s\n' "$log" >&2
		echo "bundle of $dir failed" >&2
		exit 1
	fi
	mv "$tmp/$name" "$out/$layer-$name"
	printf '%s\n' "$layer-$name"
}

# Put bundle $1 into the Roc cache (keyed by its hash) through the local server.
# A platform stub fetches a package too: `roc deps` unpacks it before it says
# "does not have a platform header".
seed() {
	local dir=$stage/seed
	mkdir -p "$dir"
	printf 'app [main!] {\n    pf: platform "http://localhost:%s/%s",\n}\n\nmain! = |_| Ok({})\n' "$port" "$1" > "$dir/main.roc"
	cap "$roc" deps "$dir/main.roc" > /dev/null 2>&1 || true
	local h=${1#*-}
	h=${h%.tar.zst}
	[ -d "$HOME/.cache/roc/packages/$h" ] || { echo "cannot seed $1 into the Roc cache" >&2; exit 1; }
}

# boink (packages/core).
mkdir -p "$stage/core"
cp "$boink"/packages/core/*.roc "$stage/core/"
core=$(bundle "$stage/core" core $(cd "$stage/core" && ls *.roc | grep -v '^main\.roc$'))
seed "$core"
core_url=$base/$core

# boink-html (packages/html).
mkdir -p "$stage/html"
cp "$boink"/packages/html/*.roc "$stage/html/"
replace "$stage/html/main.roc" 'core: "../core/main.roc"' "core: \"$core_url\""
html=$(bundle "$stage/html" html $(cd "$stage/html" && ls *.roc | grep -v '^main\.roc$'))
seed "$html"

# boink-desktop (platforms/desktop): main.roc and the modules it imports, the x64glibc
# target from the SDK stage (dist host, debug info stripped, hermetic C runtime).
# Not the flavors (ops.roc, keep.roc, ops_dev.roc, ...): each is another platform root,
# so a URL release would need a bundle per flavor. spec.roc and edits_mutant.roc are tests.
d=$stage/desktop
mkdir -p "$d/targets/x64glibc"
for m in main Args Clipboard Desktop File Host Process Task Timer WebSocket Window; do cp "$sdk/platforms/desktop/$m.roc" "$d/"; done
cp "$sdk"/platforms/desktop/targets/x64glibc/* "$d/targets/x64glibc/"
replace "$d/main.roc" 'core: "../../packages/core/main.roc"' "core: \"$core_url\""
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
desktop=$(bundle "$d" desktop Args.roc Clipboard.roc Desktop.roc File.roc Host.roc Process.roc Task.roc Timer.roc WebSocket.roc Window.roc $(cd "$d" && ls targets/x64glibc/* | grep -v '/\.'))
seed "$desktop"

# boink-signals (platforms/web), the release flavor: as scripts/release.sh `platform boink-signals`.
w=$stage/signals
mkdir -p "$w/targets/wasm32" "$w/www"
cp "$boink"/platforms/web/{Host,Task,WebSocket}.roc "$w/"
(cd "$boink" && zig-out/bin/boink flavor --platform=web --axes=release platforms/web/main.roc) | tail -n +2 > "$w/main.roc"
replace "$w/main.roc" 'inputs_dir: "targets/release/"' 'inputs_dir: "targets/"'
replace "$w/main.roc" 'core: "../../packages/core/main.roc"' "core: \"$core_url\""
replace "$w/main.roc" "		# The static render for the render law check. A release build replaces
		# it with ./law/release/main.roc (scripts/roc-build-app.sh).
		law: \"./law/release/main.roc\",
" ''
replace "$w/main.roc" 'import law.Law' 'import Law'
cp "$boink/platforms/web/law/release/Law.roc" "$w/"
cp "$boink/platforms/web/targets/release/wasm32/host.wasm" "$w/targets/wasm32/"
cp "$boink/platforms/web/www/runtime.js" "$w/www/"
signals=$(bundle "$w" signals Host.roc Task.roc WebSocket.roc Law.roc targets/wasm32/host.wasm www/runtime.js)
seed "$signals"

# boink-spec (packages/spec): the `.scm` spec runner (Native.check). Not in upstream's
# release.sh yet. Emit.roc embeds specs/every.scm, so that file goes in the bundle too.
s=$stage/spec
mkdir -p "$s/specs"
cp "$boink"/packages/spec/*.roc "$s/"
cp "$boink"/packages/spec/specs/every.scm "$s/specs/"
replace "$s/main.roc" 'core: "../core/main.roc"' "core: \"$core_url\""
spec=$(bundle "$s" spec $(cd "$s" && ls *.roc | grep -v '^main\.roc$') specs/every.scm)
seed "$spec"

cat > "$out/urls.txt" << EOF
boink $base/$core
boink-html $base/$html
boink-desktop $base/$desktop
boink-signals $base/$signals
boink-spec $base/$spec
EOF
ls -l "$out" >&2
cat "$out/urls.txt"
