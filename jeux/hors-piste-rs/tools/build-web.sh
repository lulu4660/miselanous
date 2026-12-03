#!/usr/bin/env bash
# Build the game for the browser: tools/build-web.sh [gl|gpu|both] [--opt]
#   gl  = WebGL2 build (every browser), gpu = WebGPU build (picked when navigator.gpu has an adapter)
#   --opt runs wasm-opt -Oz (slow, ~15 % smaller); output: web/pkg/<gl|gpu>/{hp.js,hpz.wasm (gzip data: the page gunzips it; .wasm because the artifact host only serves standard media types)}
set -euo pipefail
cd "$(dirname "$0")/.."
which=${1:-gl}; opt=${2:-}
build() {
  local name=$1 feature=$2
  cargo build -p hors-piste --release --target wasm32-unknown-unknown --no-default-features --features "$feature"
  local out=web/pkg/$name; rm -rf "$out"; mkdir -p "$out"
  wasm-bindgen --target web --no-typescript --out-dir "$out" --out-name hp target/wasm32-unknown-unknown/release/hors-piste.wasm
  if [ "$opt" = "--opt" ]; then
    node tools/node_modules/binaryen/bin/wasm-opt -Oz --enable-bulk-memory --enable-nontrapping-float-to-int \
      --enable-sign-ext --enable-mutable-globals --enable-reference-types "$out/hp_bg.wasm" -o "$out/hp_bg.wasm"
  fi
  gzip -9 -c "$out/hp_bg.wasm" > "$out/hpz.wasm"; rm "$out/hp_bg.wasm"
  ls -la "$out"
}
case $which in
  gl) build gl webgl2 ;;
  gpu) build gpu webgpu ;;
  both) build gl webgl2; build gpu webgpu ;;
esac
