#!/usr/bin/env bash
# Godot can report script/load errors while still exiting successfully.
set -euo pipefail
log=$1
shift
status=0
timeout 120 "$@" >"$log" 2>&1 || status=$?
cat "$log"
if grep -Eq '(^|[[:space:]])(SCRIPT ERROR|ERROR|FATAL):' "$log"; then
  grep -E '(^|[[:space:]])(SCRIPT ERROR|ERROR|FATAL):|^Leaked instance:|^Resource still in use:' "$log" | sort -u | sed -n '1,20s/^/::error::/p'
  exit 1
fi
exit "$status"
