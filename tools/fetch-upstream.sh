#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "$0")/.." && pwd)
cache="$root/.cache/typescript-6.0.3"
compiler_only=false
if [[ ${1:-} == --compiler-only ]]; then
  compiler_only=true
  shift
fi
if (($#)); then
  cache=$1
fi
mkdir -p -- "$cache"

fetch_archive() {
  local url=$1 destination=$2 checksum=$3
  if [[ -f "$destination" ]] &&
    printf '%s  %s\n' "$checksum" "$destination" | sha256sum --check --status; then
    return
  fi
  local partial
  partial=$(mktemp -- "$destination.XXXXXX")
  if curl --fail --location --silent --show-error --retry 2 "$url" --output "$partial" &&
    printf '%s  %s\n' "$checksum" "$partial" | sha256sum --check --status; then
    mv -- "$partial" "$destination"
  else
    rm -f -- "$partial"
    printf 'Failed to retrieve the pinned archive %s\n' "$url" >&2
    return 1
  fi
}

extract_archive() {
  local archive=$1 destination=$2
  shift 2
  if [[ -f "$destination/.extracted-v1" ]]; then
    return
  fi
  mkdir -p -- "$destination"
  tar -xzf "$archive" --strip-components=1 -C "$destination" "$@"
  touch -- "$destination/.extracted-v1"
}

if [[ $compiler_only == false ]]; then
  fetch_archive \
    https://codeload.github.com/microsoft/TypeScript/tar.gz/refs/tags/v6.0.3 \
    "$cache/source.tar.gz" \
    c26953b79c1197e02f5666a0b612d5b9707339557aa9744097e7d5719de1a117
  extract_archive "$cache/source.tar.gz" "$cache/source" --wildcards \
    '*/LICENSE.txt' '*/src/compiler/*' '*/src/harness/*' \
    '*/src/testRunner/unittests/*' '*/tests/cases/*'
fi
fetch_archive \
  https://registry.npmjs.org/typescript/-/typescript-6.0.3.tgz \
  "$cache/compiler.tgz" \
  33cd0ee1beaa8c9e9d15a9da836c62ddea4c34a42d7c2d349dbc80d94165d22a
extract_archive "$cache/compiler.tgz" "$cache/npm"
