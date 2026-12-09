#!/usr/bin/env bash
# Runs xcodebuild with the given args, keeps the full log, and turns compiler
# errors into GitHub annotations so they show up on the Actions summary.
set -uo pipefail
LOG="${RUNNER_TEMP:-/tmp}/xcodebuild-$(date +%s).log"
xcodebuild "$@" > "$LOG" 2>&1
STATUS=$?
if [ $STATUS -ne 0 ]; then
  grep -E "^/.*:[0-9]+:[0-9]+: error: " "$LOG" | sort -u | head -n 60 | while IFS= read -r line; do
    file="${line%%:*}"; rest="${line#*:}"; lineno="${rest%%:*}"; msg="${line#*: error: }"
    echo "::error file=${file#${GITHUB_WORKSPACE:-}/},line=${lineno}::${msg}"
  done
  grep -E "error:|BUILD FAILED|ARCHIVE FAILED|EXPORT FAILED" "$LOG" | grep -v "^/.*: error: " | sort -u | head -n 30 | while IFS= read -r line; do
    echo "::error::${line}"
  done
  echo "------ last 120 lines ------"
  tail -n 120 "$LOG"
  exit $STATUS
fi
tail -n 25 "$LOG"
