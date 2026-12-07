#!/usr/bin/env python3
"""Publish fping sample counts with an atomic textfile replacement."""

import concurrent.futures
import ipaddress
import json
import os
import re
import subprocess
import sys
import tempfile
import time
from pathlib import Path


def probe(target):
    result = subprocess.run(
        ["/usr/bin/fping", "-q", "-c", "10", "-p", "200", "-t", "500", "--", target],
        capture_output=True, text=True, check=False, timeout=7,
    )
    summary = re.search(r"xmt/rcv/%loss\s*=\s*(\d+)/(\d+)/\d+%", result.stderr)
    if result.returncode not in (0, 1) or summary is None:
        raise RuntimeError(f"fping failed for {target} (exit {result.returncode}): {result.stderr.strip()}")
    sent, received = map(int, summary.groups())
    if not 0 <= received <= sent or sent != 10:
        raise RuntimeError(f"Incomplete ICMP sample for {target}")
    return (
        f'kvm_lab_icmp_loss_ratio{{target="{target}"}} {(sent - received) / sent}\n'
        f'kvm_lab_icmp_sample_unixtime{{target="{target}"}} {int(time.time())}\n'
    )


def main(target_file, output):
    targets = json.loads(Path(target_file).read_text())
    for target in targets:
        ipaddress.ip_address(target)
    lines, errors = [], []
    with concurrent.futures.ThreadPoolExecutor(max_workers=10) as pool:
        futures = [pool.submit(probe, target) for target in targets]
        for future in futures:
            try:
                lines.append(future.result())
            except (RuntimeError, subprocess.TimeoutExpired, OSError) as exc:
                errors.append(str(exc))

    with tempfile.NamedTemporaryFile(mode="w", dir=output.parent, delete=False) as pending:
        pending.write("".join(lines))
        os.fchmod(pending.fileno(), 0o644)
    os.replace(pending.name, output)
    for error in errors:
        print(error, file=sys.stderr)
    return int(bool(errors))


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], Path(sys.argv[2])))
