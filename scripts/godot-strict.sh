#!/usr/bin/env bash
# Godot can report script/runtime errors and still exit successfully.
set -euo pipefail
label="$1"
shift
mkdir -p testing-artifacts/godot-logs
log="testing-artifacts/godot-logs/$label.log"
set +e
# A runtime script error can leave SceneTree alive without ever calling quit().
# Bound headless tests so CI cannot hang until its global job timeout.
if [[ "$label" =~ ^(smoke|campaign|combat|neutral|editor|escort|deployment|table|audio|ai|selftest-timeout)$ ]]; then
  timeout --kill-after=5s "${GODOT_TEST_TIMEOUT:-120s}" "$@" 2>&1 | tee "$log"
  codes=("${PIPESTATUS[@]}")
else
  "$@" 2>&1 | tee "$log"
  codes=("${PIPESTATUS[@]}")
fi
set -e
if (( codes[0] != 0 || codes[1] != 0 )); then
  echo "::error title=Godot $label::Command or log capture failed (exit ${codes[*]})"
  exit 1
fi
if grep -Ein '(^|[[:space:]])(SCRIPT ERROR:|ERROR:|Parse Error:)' "$log"; then
  echo "::error title=Godot $label::Engine logged errors despite a successful exit; inspect $log"
  exit 1
fi
