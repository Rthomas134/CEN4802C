#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# watch-rollout.sh -- polls the app through the Kubernetes Service and shows
# which version and which pod answered each request. Run it during a
# deployment, scaling or rollback to see traffic shift between pods and
# versions, and whether any request failed.
#
# Usage:  scripts/watch-rollout.sh [seconds] [url]
#         defaults: 120 s, http://localhost:30080
# ---------------------------------------------------------------------------
set -u

DURATION="${1:-120}"
URL="${2:-http://localhost:30080}"
ok=0; fail=0
end=$((SECONDS + DURATION))

printf "%-9s %-6s %-10s %s\n" "time" "http" "version" "served by"
while (( SECONDS < end )); do
  body=$(curl -s --max-time 2 -w '\n%{http_code}' "$URL/health")
  code=$(echo "$body" | tail -1)
  json=$(echo "$body" | head -1)
  version=$(echo "$json" | grep -o '"version":"[^"]*"' | cut -d'"' -f4)
  pod=$(echo "$json" | grep -o '"served_by":"[^"]*"' | cut -d'"' -f4)
  if [[ "$code" == "200" ]]; then ok=$((ok + 1)); else fail=$((fail + 1)); fi
  printf "%-9s %-6s %-10s %s\n" "$(date +%H:%M:%S)" "$code" "${version:--}" "${pod:--}"
  sleep 0.5
done
echo
echo "Requests: $((ok + fail)), OK: $ok, failed: $fail"
