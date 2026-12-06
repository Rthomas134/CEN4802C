#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# perf-gate.sh -- automated performance gate used by CI (Final Project).
#
# Reads the running app's own metrics from GET /health (Assignment 8) after
# a load test and fails (exit 1) if the build is too slow or produced errors.
#
# Usage:  scripts/perf-gate.sh [load-test-output.txt]
# Thresholds (environment variables):
#   MAX_AVG_MS=50       average request time must be below this (ms)
#   MAX_5XX=0           server errors allowed
#   MIN_REQUESTS=200    the load test must actually have exercised the app
#   BASE_URL=http://localhost:8080
# ---------------------------------------------------------------------------
set -u

BASE_URL="${BASE_URL:-http://localhost:8080}"
MAX_AVG_MS="${MAX_AVG_MS:-50}"
MAX_5XX="${MAX_5XX:-0}"
MIN_REQUESTS="${MIN_REQUESTS:-200}"
LOAD_OUTPUT="${1:-}"

health=$(curl -s --max-time 5 "$BASE_URL/health")
if [[ -z "$health" ]]; then
  echo "FAIL: no response from $BASE_URL/health" >&2
  exit 1
fi
echo "$health" > health.json

num() { echo "$health" | grep -o "\"$1\":[-0-9.]*" | head -1 | cut -d: -f2; }
requests=$(echo "$health" | grep -o '"requests":{"total":[0-9]*' | grep -o '[0-9]*$')
errors_5xx=$(num server_errors_5xx)
avg_ms=$(num avg_ms)
max_ms=$(num max_ms)
heap=$(num heap_used_mib)
gcs=$(num gc_collections)
failed="n/a"
if [[ -n "$LOAD_OUTPUT" && -f "$LOAD_OUTPUT" ]]; then
  failed=$(grep -o '[0-9]* failed' "$LOAD_OUTPUT" | tail -1 | cut -d' ' -f1)
fi

result=PASS
check() {  # check <name> <value> <op> <limit>
  if awk -v v="$2" -v l="$4" "BEGIN { exit !(v $3 l) }"; then
    printf "  %-24s %-10s (limit %s %s)  ok\n" "$1" "$2" "$3" "$4"
  else
    printf "  %-24s %-10s (limit %s %s)  FAILED\n" "$1" "$2" "$3" "$4"
    result=FAIL
  fi
}

echo "Performance gate against $BASE_URL"
check "requests served"      "$requests"   ">=" "$MIN_REQUESTS"
check "server errors (5xx)"  "$errors_5xx" "<=" "$MAX_5XX"
check "avg request time (ms)" "$avg_ms"    "<"  "$MAX_AVG_MS"
if [[ "$failed" != "n/a" ]]; then
  check "load-test failures"  "$failed"     "<=" "0"
fi
echo "  (max request ${max_ms} ms, heap used ${heap} MiB, ${gcs} GCs)"
echo "Result: $result"

if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  {
    echo "### Performance gate: $result"
    echo ""
    echo "| Metric | Value | Limit |"
    echo "|---|---|---|"
    echo "| Requests served | $requests | >= $MIN_REQUESTS |"
    echo "| Server errors (5xx) | $errors_5xx | <= $MAX_5XX |"
    echo "| Avg request time (ms) | $avg_ms | < $MAX_AVG_MS |"
    echo "| Max request time (ms) | $max_ms | |"
    echo "| Load-test failures | $failed | 0 |"
    echo "| Heap used (MiB) / GCs | $heap / $gcs | |"
  } >> "$GITHUB_STEP_SUMMARY"
fi

[[ "$result" == "PASS" ]]
