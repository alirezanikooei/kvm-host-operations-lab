#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
compose=(docker compose -f monitoring/docker-compose.test.yml --project-name kvm-lab-alert-fixture)
evidence=tests/evidence/simulated-alerts
mkdir -p "$evidence"
cleanup() {
  "${compose[@]}" down --volumes
}
trap cleanup EXIT
"${compose[@]}" up -d
for attempt in {1..30}; do
  if curl -fsS http://127.0.0.1:19090/-/ready >/dev/null &&
     curl -fsS http://127.0.0.1:19093/-/ready >/dev/null; then
    break
  fi
  sleep 2
done
for attempt in {1..65}; do
  if curl -fsS -G --data-urlencode 'query=ALERTS{alertstate="firing",host="simulated-kvm"}' \
      http://127.0.0.1:19090/api/v1/query > "$evidence/prometheus.json" &&
     curl -fsS http://127.0.0.1:19093/api/v2/alerts > "$evidence/alertmanager.json" &&
     python3 - "$evidence" <<'PY'
import json
import sys
from pathlib import Path

directory = Path(sys.argv[1])
prom = json.loads((directory / "prometheus.json").read_text())
am = json.loads((directory / "alertmanager.json").read_text())
expected = {"HostRaidDegraded", "ExpectedVmUnavailable"}
assert prom["status"] == "success"
assert expected <= {item["metric"]["alertname"] for item in prom["data"]["result"]}
assert expected <= {
    item["labels"]["alertname"] for item in am
    if item["labels"].get("host") == "simulated-kvm" and item["status"]["state"] == "active"
}
PY
  then
    date -u '+%FT%TZ' > "$evidence/captured-at.txt"
    exit 0
  fi
  sleep 5
done
"${compose[@]}" logs --no-color > "$evidence/compose.log"
exit 1
