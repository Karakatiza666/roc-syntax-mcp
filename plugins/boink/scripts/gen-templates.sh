#!/usr/bin/env bash
# Author-side, not packed. Writes the Roc module of every .boink file of this plugin, with
# its .roc.map, beside it (`boink emit --out=.`, which gives the module that `boink check`
# writes into .boink/; each directory's .gitignore lists them). The modules are build output and not in
# git: CI never runs boink, so it checks BUILD-PROOF instead (src/build_proof.ts). Before a
# commit that changes a template or a pin:
#   plugins/boink/scripts/gen-templates.sh
#   roc-syntax-mcp plugin validate plugins/boink --attest
# --check writes nothing and reports each module that differs from what boink emits now.
#
# BOINK must be the boink of the release in UPSTREAM: a later boink can emit code that the
# pinned core does not accept, and attest would then record output no release produces.
# The default is the release's own boink, from its archive boink-VERSION-x86_64-linux.tar.gz,
# unpacked into .tmp/boink-rel/VERSION/boink (see UPSTREAM).
set -euo pipefail
cd "$(dirname "$0")/.."
BOINK=${BOINK:-../../.tmp/boink-rel/0.0.3/boink/bin/boink}
# templates/boink_frontend targets its own `gauge` schema, which a boink build must embed
# (schemas are compiled into boink). BOINK_GAUGE is a boink built with gauge/boink.zon
# registered: scripts/build-gauge-boink.sh builds it.
BOINK_GAUGE=${BOINK_GAUGE:-../../.tmp/boink-gauge/zig/boink/zig-out/bin/boink}
# boink runs in each template directory, so both paths must be absolute.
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
    (cd "$dir" && "$bin" emit "${target[@]}" --out=. *.boink >/dev/null) && echo "emit $dir" || { echo "FAIL $dir: boink emit"; fail=1; }
    continue
  fi
  for src in "$dir"/*.boink; do
    gen="${src%.boink}.roc"
    if [ ! -f "$gen" ]; then echo "FAIL $gen: missing"; fail=1
    elif diff -q <(cd "$dir" && "$bin" emit "${target[@]}" "$(basename "$src")") "$gen" >/dev/null; then echo "ok   $gen"
    else echo "FAIL $gen differs from boink emit $src"; fail=1; fi
  done
done < <(find templates examples verify verify-web -name '*.boink' -printf '%h\n' | sort -u)

# A directory with a Build.roc has files that a boink plugin claims (templates/boink_plugins:
# Tea.steps). `boink emit --out` writes no module for them, so write each with `boink emit --app=`,
# which builds the plugin runner with roc (ROC, default the release's nightly) and runs the
# plugin. Every file at the top of the directory that is not Roc, a template, a map or a
# dotfile is taken as claimed.
ROC=${ROC:-$(echo "$PWD"/../../roc_nightly-*-67e986d/roc)}
while IFS= read -r dir; do
  for src in "$dir"/*; do
    case "$src" in *.roc|*.boink|*.map|*/plugins|*/app) continue;; esac
    [ -f "$src" ] || continue
    gen="${src%.*}.roc"
    out=$(cd "$dir" && "$BOINK" emit --app=app.roc --roc="$ROC" "$(basename "$src")" 2>&1) || { echo "FAIL $src: boink emit --app"; echo "$out" | head -5; fail=1; continue; }
    if [ $check = 0 ]; then printf '%s\n' "$out" > "$gen" && echo "emit $gen"
    elif diff -q <(printf '%s\n' "$out") "$gen" >/dev/null; then echo "ok   $gen"
    else echo "FAIL $gen differs from boink emit --app $src"; fail=1; fi
  done
done < <(find templates examples verify verify-web -name Build.roc -printf '%h\n' | sort -u)
exit $fail
