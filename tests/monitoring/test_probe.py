"""Exercise the collector using simulated fping output, without raw sockets."""

import importlib.util
import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[2]
PROBE = ROOT / "ansible/roles/kvm_host/files/icmp-probe.py"
SPEC = importlib.util.spec_from_file_location("icmp_probe", PROBE)
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class ProbeTest(unittest.TestCase):
    def test_partial_loss(self):
        sample = subprocess.CompletedProcess([], 1, "", "192.0.2.1 : xmt/rcv/%loss = 10/7/30%")
        with patch.object(MODULE.subprocess, "run", return_value=sample):
            self.assertIn('kvm_lab_icmp_loss_ratio{target="192.0.2.1"} 0.3', MODULE.probe("192.0.2.1"))

    def test_unreachable(self):
        sample = subprocess.CompletedProcess([], 1, "", "192.0.2.1 : xmt/rcv/%loss = 10/0/100%")
        with patch.object(MODULE.subprocess, "run", return_value=sample):
            self.assertIn('kvm_lab_icmp_loss_ratio{target="192.0.2.1"} 1.0', MODULE.probe("192.0.2.1"))

    def test_incomplete_probe_is_an_error(self):
        sample = subprocess.CompletedProcess([], 1, "", "192.0.2.1 : xmt/rcv/%loss = 4/0/100%")
        with patch.object(MODULE.subprocess, "run", return_value=sample):
            with self.assertRaises(RuntimeError):
                MODULE.probe("192.0.2.1")

    def test_failed_target_is_not_published_as_packet_loss(self):
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / "icmp.prom"
            output.write_text("old sample")
            config = Path(tmp) / "targets.json"
            config.write_text(json.dumps(["192.0.2.1"]))
            with patch.object(MODULE, "probe", side_effect=RuntimeError("simulated fping error")):
                self.assertEqual(MODULE.main(config, output), 1)
            self.assertEqual(output.read_text(), "")
            self.assertEqual(output.stat().st_mode & 0o777, 0o644)


if __name__ == "__main__":
    unittest.main()
