#!/usr/bin/env bash
# Export the shared Godot game with its single-threaded WebAssembly extension.
set -euo pipefail
cd "$(dirname "$0")/.."
engine=$(realpath "$(command -v "${GODOT:-godot}")")
case "$("$engine" --version)" in
  4.8.stable.*) ;;
  *) echo "Use Godot 4.8 stable with matching Web export templates." >&2; exit 1 ;;
esac
if ! command -v cargo >/dev/null && [[ -f "$HOME/.cargo/env" ]]; then
  source "$HOME/.cargo/env"
fi

target_dir="${CARGO_TARGET_DIR:-native/target}"
target=wasm32-unknown-emscripten
toolchain="${SKYBOLT_WEB_RUST:-nightly-2026-12-29}"
emcc --version
bash tools/build-rust.sh

# Godot loads the Rust library as an Emscripten side module. Match the
# single-threaded Godot templates and their exception handling ABI.
CARGO_TARGET_WASM32_UNKNOWN_EMSCRIPTEN_RUSTFLAGS="-C link-args=-sSIDE_MODULE=2 -C panic=abort -Z default-visibility=hidden -Z link-native-libraries=no" \
  cargo "+$toolchain" build --manifest-path native/Cargo.toml --target-dir "$target_dir" \
    --package skybolt-godot --locked --release --target "$target" -Zbuild-std
install -m 644 "$target_dir/$target/release/skybolt_godot.wasm" godot/native/bin/skybolt_godot.wasm

mkdir -p build/web
node tools/sync-bank.mjs --check --release
for step in import export; do
  if [[ "$step" == import ]]; then
    args=(--import)
  else
    args=(--export-release Web ../build/web/index.html)
  fi
  log="build/web-$step.log"
  if ! "$engine" --headless --path godot "${args[@]}" >"$log" 2>&1 ||
     grep -qE 'SCRIPT ERROR:|^ERROR:' "$log"; then
    tail -60 "$log" >&2
    exit 1
  fi
done
for file in index.html index.pck index.wasm index.side.wasm skybolt_godot.wasm; do
  test -s "build/web/$file" || { echo "Missing build/web/$file" >&2; exit 1; }
done
node tools/guard-web-profile.mjs build/web/index.html
cp godot/assets/credits.txt build/web/Third-party-notices.txt
