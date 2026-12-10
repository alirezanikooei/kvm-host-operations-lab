#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
inventory=${1:?Provide the isolated guest inventory file}
host=${2:?Provide the single inventory host to validate}
evidence=${3:-tests/evidence}
mkdir -p "$evidence"
export ANSIBLE_NOCOLOR=1
for run in first second; do
  ansible-playbook -i "$inventory" ansible/site.yml --limit "$host" 2>&1 |
    tee "$evidence/ansible-$run.txt"
done
awk -v host="$host" '$1 == host && $2 == ":" && /changed=0 +unreachable=0 +failed=0/ { passed=1 } END { exit !passed }' \
  "$evidence/ansible-second.txt"
