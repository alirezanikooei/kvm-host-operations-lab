#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
inventory=${1:?Provide the isolated guest inventory file}
export ANSIBLE_NOCOLOR=1
for run in first second; do
  ansible-playbook -i "$inventory" ansible/site.yml --limit kvm-lab-debian13-test 2>&1 |
    tee "tests/evidence/ansible-$run.txt"
done
grep -E '^kvm-lab-debian13-test +:.*changed=0 .*unreachable=0 .*failed=0' tests/evidence/ansible-second.txt
