#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
engine="${GODOT:-godot}"
mkdir -p build/{linux,windows}
case "$("$engine" --version)" in
  4.8.stable.*) ;;
  *) echo "Use Godot 4.8 stable with matching export templates" >&2; exit 1 ;;
esac
if [[ $# -eq 0 ]]; then
  targets=(Windows macOS Linux)
  bash tools/build-rust.sh --all
elif [[ $# -eq 1 && "$1" == --host ]]; then
  case "$(uname -s)" in
    Linux) targets=(Linux) ;;
    Darwin) targets=(macOS) ;;
    MINGW*|MSYS*|CYGWIN*) targets=(Windows) ;;
    *) echo "Unsupported desktop host" >&2; exit 1 ;;
  esac
  if [[ "${targets[0]}" == macOS ]]; then
    bash tools/build-rust.sh --macos
  else
    bash tools/build-rust.sh
  fi
else
  echo "Usage: $0 [--host]" >&2
  exit 2
fi
node tools/sync-bank.mjs --release
"$engine" --headless --path godot --import >build/import.log 2>&1 || { tail -40 build/import.log; exit 1; }
if grep -E 'SCRIPT ERROR:|^ERROR:' build/import.log; then exit 1; fi
touch build/start-export
for target in "${targets[@]}"; do
  echo "Exporting $target"
  "$engine" --headless --path godot --export-release "$target" >"build/$target.log" 2>&1 || { tail -40 "build/$target.log"; exit 1; }
  if grep -E 'SCRIPT ERROR:|^ERROR:' "build/$target.log"; then exit 1; fi
done
python3 tools/check-packages.py --package "${targets[@]}"
