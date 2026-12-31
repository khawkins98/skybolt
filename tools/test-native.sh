#!/usr/bin/env bash
# Run the project's SceneTree tests without starting a normal play session.
set -euo pipefail
cd "$(dirname "$0")/.."
engine="${GODOT:-godot}"
if [[ $# -gt 1 || ( $# -eq 1 && $1 != --full ) ]]; then
  echo "Usage: $0 [--full]" >&2
  exit 2
fi
if ! command -v "$engine" >/dev/null 2>&1; then
  echo "Cannot find $engine. Set GODOT to the Godot 4.8 stable editor executable." >&2
  exit 1
fi
case "$("$engine" --version)" in
  4.8.stable.*) ;;
  *) echo "Use Godot 4.8 stable for the desktop tests." >&2; exit 1 ;;
esac

work=$(mktemp -d "${TMPDIR:-/tmp}/skybolt-check.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
# Tests that need a save use scratch filenames on every platform.
export XDG_DATA_HOME="$work/data"
log="$work/output.log"
run_godot() {
  echo "Checking $*"
  # A failed import or GDScript error can still return status zero.
  if ! "$engine" --headless --path godot --log-file "$work/godot.log" "$@" >"$log" 2>&1 ||
     grep -q 'ERROR:' "$log"; then
    echo "Godot failed while checking $*" >&2
    cat "$log" >&2
    exit 1
  fi
}

bash tools/build-rust.sh
run_godot --import
for suite in profile journey halls_plan halls halls_shifts halls_battle halls_finds visual actor terrain_native spatial_native world harvest_world warm_up flag_ai field_cover race workshop match route home; do
  # Bound a run that never reaches quit(). A frame limit alone is not success.
  args=(--script "tests/${suite}_test.gd" --quit-after 10000)
  if [[ ( $suite == match || $suite == route || $suite == home ) && $# -gt 0 ]]; then args+=(-- "$@"); fi
  run_godot "${args[@]}"
  if ! grep -E '^Skybolt .* 0 failures\.[[:space:]]*$' "$log"; then
    echo "Missing success summary from ${suite}_test.gd" >&2
    cat "$log" >&2
    exit 1
  fi
done
