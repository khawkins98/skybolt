#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
engine="${GODOT:-godot}"
mkdir -p build/{linux,windows}
case "$("$engine" --version)" in
  4.8.stable.*) ;;
  *) echo "Use Godot 4.8 stable with matching export templates" >&2; exit 1 ;;
esac
node --input-type=module -e "import {questions} from './src/questions.ts'; console.log(JSON.stringify(questions))" >godot/assets/bank.json
cp public/art/*.webp godot/assets/
cp public/audio/*.mp3 godot/assets/audio/
"$engine" --headless --path godot --import >build/import.log 2>&1
if grep -E 'SCRIPT ERROR:|^ERROR:' build/import.log; then exit 1; fi
touch build/start-export
for target in Windows macOS Linux; do
  echo "Exporting $target"
  "$engine" --headless --path godot --export-release "$target" >"build/$target.log" 2>&1 || { tail -40 "build/$target.log"; exit 1; }
  if grep -E 'SCRIPT ERROR:|^ERROR:' "build/$target.log"; then exit 1; fi
done
python3 - <<'PY'
from zipfile import ZipFile, ZIP_DEFLATED
from pathlib import Path
for artifact in ['windows/Skybolt.exe','linux/Skybolt.x86_64','Skybolt-macOS.zip']:
 assert (Path('build')/artifact).stat().st_mtime_ns >= Path('build/start-export').stat().st_mtime_ns,artifact
with ZipFile('build/Skybolt-macOS.zip','a',ZIP_DEFLATED) as z:
 z.write('godot/assets/credits.txt','credits.txt')
 z.write('docs/desktop.md','Play guide.txt')
 assert any(i.filename.endswith('.pck') and i.file_size > 1000000 for i in z.infolist())
for label,path in [('Windows','windows/Skybolt.exe'),('Linux','linux/Skybolt.x86_64')]:
 file=Path('build')/path
 with ZipFile(f'build/Skybolt-{label}.zip','w',ZIP_DEFLATED) as z:
  z.write(file,file.name)
  z.write('godot/assets/credits.txt','credits.txt')
  z.write('docs/desktop.md','Play guide.txt')
for label in ['macOS','Windows','Linux']:
 with ZipFile('build/Skybolt-'+label+'.zip') as z:
  assert not z.testzip() and any(i.file_size>20000000 for i in z.infolist())
PY
