#!/usr/bin/env bash
# Author-side, not packed. Runs `boink check` in every directory of this plugin that has a
# template app. boink checks the app and leaves a complete copy of it in .boink/app/, with
# the generated modules: nothing generated is beside the sources. The gates of the host read
# that copy (`stage` in plugin.json). .boink/ ignores itself in git, so CI has none and checks
# BUILD-PROOF instead (src/build_proof.ts). Before a commit that changes a template or a pin,
# from the roc-syntax-mcp root:
#   .tmp/heavy-run plugins/boink/scripts/gen-templates.sh
#   roc-syntax-mcp plugin validate plugins/boink --attest
#
# BOINK must be the boink of the release in UPSTREAM: a later boink can emit code that the
# pinned core does not accept, and attest would then record output no release produces.
# The default is the release's own boink, from its archive boink-VERSION-x86_64-linux.tar.gz,
# unpacked into .tmp/boink-rel/VERSION/boink (see UPSTREAM).
set -euo pipefail
cd "$(dirname "$0")/.."
# boink runs in each app directory, so the paths must be absolute.
BOINK=$(realpath -m "${BOINK:-../../.tmp/boink-rel/0.0.7/boink/bin/boink}")
# templates/boink_frontend targets its own `gauge` schema, which a boink build must embed
# (schemas are compiled into boink). BOINK_GAUGE is a boink built with gauge/boink.zon
# registered: scripts/build-gauge-boink.sh builds it.
BOINK_GAUGE=$(realpath -m "${BOINK_GAUGE:-../../.tmp/boink-gauge/zig/boink/zig-out/bin/boink}")
ROC=${ROC:-$(echo "$PWD"/../../roc_nightly-*-0107675/roc)}
fail=0
for app in templates/*/app.roc examples/*/app.roc verify/*/app.roc verify-web/*/app.roc; do
  dir=${app%/app.roc}
  # An app with no template (templates/boink_playwright) has nothing to generate.
  compgen -G "$dir/*.boink" >/dev/null || [ -d "$dir/routes" ] || continue
  bin=$BOINK target=()
  if [ "$dir" = templates/boink_frontend ]; then bin=$BOINK_GAUGE target=(--target=gauge); fi
  if out=$(cd "$dir" && "$bin" check "${target[@]}" --roc="$ROC" app.roc 2>&1); then echo "ok   $dir"
  else echo "FAIL $dir"; sed 's/^/     /' <<<"$out"; fail=1; fi
done
exit $fail
