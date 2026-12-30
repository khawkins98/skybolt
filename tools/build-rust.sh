#!/usr/bin/env bash
# Build the editor's library by default. Release packaging also needs target
# libraries. Keep the Cargo output outside res:// so Godot only sees the result.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $# -gt 1 || ( $# -eq 1 && "$1" != --all && "$1" != --macos ) ]]; then
  echo "Usage: $0 [--all | --macos]" >&2
  exit 2
fi
if ! command -v cargo >/dev/null && [[ -f "$HOME/.cargo/env" ]]; then
  # shellcheck source=/dev/null
  source "$HOME/.cargo/env"
fi
if ! command -v cargo >/dev/null || ! command -v rustc >/dev/null; then
  echo "Skybolt needs Rust. Install stable Rust with rustup and restart your shell." >&2
  exit 1
fi

host=$(rustc -vV | sed -n 's/^host: //p')
target_dir="${CARGO_TARGET_DIR:-native/target}"
args=(--manifest-path native/Cargo.toml --locked --release --package skybolt-godot --target-dir "$target_dir")
out=godot/native/bin
mkdir -p "$out"
# Replace atomically. An editor may still have the previous library mapped.
work=$(mktemp -d "$out/.stage.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
stage() {
  local lib="$1" dest="$out/${1##*/}"
  if ! cmp -s "$lib" "$dest"; then
    cp "$lib" "$work/staged"
    mv -f "$work/staged" "$dest"
  fi
  echo "Ready: $dest"
}

build_macos() {
  local name=libskybolt_godot.dylib
  if [[ "$host" == *-apple-darwin ]]; then
    cargo build "${args[@]}" --target x86_64-apple-darwin --target aarch64-apple-darwin
    xcrun lipo -create "$target_dir"/{x86_64,aarch64}-apple-darwin/release/"$name" -output "$work/$name"
    stage "$work/$name"
  else
    MACOSX_DEPLOYMENT_TARGET="${MACOSX_DEPLOYMENT_TARGET:-11.0}" \
      cargo zigbuild "${args[@]}" --target universal2-apple-darwin
    stage "$target_dir/universal2-apple-darwin/release/$name"
  fi
}

case "${1:-}" in
  --all)
    if [[ "$host" != x86_64-unknown-linux-gnu ]]; then
      echo "Use Linux x86_64 to cross-build all platforms, or tools/build-native.sh --host for this platform." >&2
      exit 1
    fi
    # The GNU/MSVCRT DLL failed to initialise on Windows before Godot could
    # register the game classes. Use LLVM-MinGW with the Universal CRT.
    if ! command -v x86_64-w64-mingw32-clang >/dev/null; then
      echo "Install the LLVM-MinGW UCRT toolchain from docs/maintenance.md and add its bin directory to PATH." >&2
      exit 1
    fi
    CARGO_TARGET_X86_64_PC_WINDOWS_GNULLVM_LINKER=x86_64-w64-mingw32-clang \
      cargo build "${args[@]}" --target x86_64-pc-windows-gnullvm
    stage "$target_dir/x86_64-pc-windows-gnullvm/release/skybolt_godot.dll"
    build_macos
    ;;
  --macos) build_macos; exit ;;
esac
case "$host" in
  x86_64-unknown-linux-gnu) library=libskybolt_godot.so ;;
  x86_64-pc-windows-*) library=skybolt_godot.dll ;;
  aarch64-apple-darwin|x86_64-apple-darwin) library=libskybolt_godot.dylib ;;
  *) echo "Unsupported Skybolt host: $host" >&2; exit 1 ;;
esac
cargo build "${args[@]}" --target "$host"
stage "$target_dir/$host/release/$library"
