#!/usr/bin/env bash
# Run with a display. The project already supports the GL compatibility renderer.
set -euo pipefail
cd "$(dirname "$0")/.."
engine="${GODOT:-godot}"
mkdir -p build
work=$(mktemp -d build/bank.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
node tools/sync-bank.mjs --check
bash tools/build-rust.sh
"$engine" --headless --path godot --import >"$work/import.log" 2>&1 || { cat "$work/import.log"; exit 1; }
if grep -E 'SCRIPT ERROR:|^ERROR:' "$work/import.log"; then exit 1; fi
"$engine" --path godot --audio-driver Dummy --resolution 320x180 --disable-vsync \
  --script tests/export_boards.gd -- --out="$PWD/$work/boards" >"$work/export.log" 2>&1 || { cat "$work/export.log"; exit 1; }
if grep -E 'SCRIPT ERROR:|^ERROR:' "$work/export.log"; then exit 1; fi
node tools/package-bank.mjs "$work/boards" "$work"
python3 - "$work" <<'PY'
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
import sys
root = Path(sys.argv[1])
archive = root / 'Question-bank.zip'
with ZipFile(archive, 'w', ZIP_DEFLATED) as out:
    for file in sorted((root / 'Question-bank').rglob('*')):
        if file.is_file():
            out.write(file, file.relative_to(root))
with ZipFile(archive) as check:
    assert check.testzip() is None
archive.replace('build/Question-bank.zip')
(root / 'Question-library.html').replace('build/Question-library.html')
PY
