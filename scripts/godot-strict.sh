#!/usr/bin/env bash
# Godot can report script/runtime errors and still exit successfully.
set -euo pipefail
label="$1"
shift
mkdir -p testing-artifacts/godot-logs
log="testing-artifacts/godot-logs/$label.log"
set +e
"$@" 2>&1 | tee "$log"
codes=("${PIPESTATUS[@]}")
set -e
if (( codes[0] != 0 || codes[1] != 0 )); then
  echo "::error title=Godot $label::Command or log capture failed (exit ${codes[*]})"
  exit 1
fi
if grep -Ein '(^|[[:space:]])(SCRIPT ERROR:|ERROR:|Parse Error:)' "$log"; then
  echo "::error title=Godot $label::Engine logged errors despite a successful exit; inspect $log"
  exit 1
fi
