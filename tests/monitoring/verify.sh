#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
compose=(docker compose -f monitoring/docker-compose.test.yml --project-name kvm-lab-alert-fixture)
evidence=${KVM_LAB_ALERT_EVIDENCE_DIR:-tests/evidence/simulated-alerts}
mkdir -p "$evidence"
samples=$(mktemp -d)
cleanup() {
  rm -rf -- "$samples"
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
      http://127.0.0.1:19090/api/v1/query > "$samples/prometheus.json" &&
     curl -fsS http://127.0.0.1:19093/api/v2/alerts > "$samples/alertmanager.json" &&
     python3 - "$samples" <<'PY'
import json
import sys
from pathlib import Path

directory = Path(sys.argv[1])
prom = json.loads((directory / "prometheus.json").read_text())
am = json.loads((directory / "alertmanager.json").read_text())
expected = {"HostRaidDegraded", "ExpectedVmUnavailable"}
firing = {item["metric"]["alertname"] for item in prom["data"]["result"]}
active = {
    item["labels"]["alertname"] for item in am
    if item["labels"].get("host") == "simulated-kvm" and item["status"]["state"] == "active"
}
sys.exit(not (prom["status"] == "success" and expected <= firing and expected <= active))
PY
  then
    cp "$samples/prometheus.json" "$samples/alertmanager.json" "$evidence/"
    printf '%s\n' "Both synthetic alerts are firing in Prometheus and active in Alertmanager."
    date -u '+%FT%TZ' > "$evidence/captured-at.txt"
    if [[ ${KVM_LAB_CAPTURE_SCREENSHOT:-0} == 1 ]]; then
      if ! timeout 40s python3 tests/monitoring/screenshot.py "$evidence/alertmanager.png"; then
        printf '%s\n' "Screenshot failed. The API evidence is available." >&2
      fi
    fi
    exit 0
  fi
  sleep 5
done
"${compose[@]}" logs --no-color > "$evidence/compose.log"
exit 1
