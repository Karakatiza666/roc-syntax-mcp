#!/usr/bin/env bash
# Author-side, not packed. Writes the Roc module of every .boink file of this plugin, with
# boink's own .gitignore and .roc.map beside it. The modules are build output and not in
# git: CI never runs boink, so it checks BUILD-PROOF instead (src/build_proof.ts). Before a
# commit that changes a template or a pin:
#   plugins/boink/scripts/gen-templates.sh
#   roc-syntax-mcp plugin validate plugins/boink --attest
# --check writes nothing and reports each module that differs from what boink emits now.
#
# BOINK must be the boink of the commit in UPSTREAM: a later boink can emit code that the
# pinned core does not accept, and attest would then record output no release produces.
set -euo pipefail
cd "$(dirname "$0")/.."
BOINK=${BOINK:-../../../roc-shpadoinkle/zig-out/bin/boink}
# templates/boink_frontend targets its own `gauge` schema, which a boink build must embed
# (schemas are compiled into boink). BOINK_GAUGE is a boink built with gauge/boink.zon
# registered: scripts/build-gauge-boink.sh builds it.
BOINK_GAUGE=${BOINK_GAUGE:-../../.tmp/boink-gauge/zig/boink/zig-out/bin/boink}
# `boink gen` runs in each template directory, so both paths must be absolute.
BOINK=$(realpath -m "$BOINK")
BOINK_GAUGE=$(realpath -m "$BOINK_GAUGE")
check=0
[ "${1:-}" = "--check" ] && check=1
fail=0
while IFS= read -r dir; do
  bin=$BOINK target=()
  if [ "$dir" = templates/boink_frontend ]; then bin=$BOINK_GAUGE target=(--target=gauge); fi
  if [ ! -x "$bin" ]; then echo "FAIL $dir: no boink at $bin"; fail=1; continue; fi
  if [ $check = 0 ]; then
    (cd "$dir" && "$bin" gen "${target[@]}" . >/dev/null) && echo "gen  $dir" || { echo "FAIL $dir: boink gen"; fail=1; }
    continue
  fi
  for src in "$dir"/*.boink; do
    gen="${src%.boink}.roc"
    if [ ! -f "$gen" ]; then echo "FAIL $gen: missing"; fail=1
    elif diff -q <("$bin" emit "${target[@]}" "$src") "$gen" >/dev/null; then echo "ok   $gen"
    else echo "FAIL $gen differs from boink emit $src"; fail=1; fi
  done
done < <(find templates examples verify verify-web -name '*.boink' -printf '%h\n' | sort -u)
exit $fail
