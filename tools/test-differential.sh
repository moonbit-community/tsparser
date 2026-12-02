#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "$0")/.." && pwd)
upstream="$root/tests/upstream/typescript-6.0.3"
cache="$root/.cache/typescript-6.0.3"
if [[ -v TSPARSER_CACHE_DIR && -n "$TSPARSER_CACHE_DIR" ]]; then
  cache=$TSPARSER_CACHE_DIR
fi
cd -- "$root"
bash tools/fetch-upstream.sh --compiler-only "$cache"
moon build tools/bridge --target wasm-gc --release
compare=(node --expose-gc --max-old-space-size=112 --max-semi-space-size=4
  tools/differential.mjs --bridge "$root/_build/wasm-gc/release/build/tools/bridge/bridge.wasm" \
  --upstream "$upstream" --typescript "$cache/npm")
if [[ $# -eq 1 && $1 == --matrix ]]; then
  status=0
  for jsdoc in all none type-errors type-info; do
    "${compare[@]}" --target fixture --jsdoc "$jsdoc" || status=1
    "${compare[@]}" --target fixture --jsdoc "$jsdoc" --parents || status=1
  done
  "${compare[@]}" --target Latest --parents || status=1
  "${compare[@]}" --mode scan --target fixture || status=1
  exit "$status"
fi
exec "${compare[@]}" "$@"
