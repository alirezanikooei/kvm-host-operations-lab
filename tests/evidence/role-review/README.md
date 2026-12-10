# Debian 12 and 13 review validation

The review used fresh official Debian GenericCloud images with verified SHA-512 checksums, separate local QCOW2 overlays, UEFI and SSH keys. NoCloud supplied the bootstrap configuration. The two guests reached the controller via SSH ports bound to localhost. Host-key fingerprints were checked against the serial consoles. During package-mirror delays, retries reused downloaded Debian archives only. APT still verified those archives against its authenticated package metadata.

| Release | First run | Second run | Runtime evidence |
| --- | --- | --- | --- |
| Debian 12 | [changed=37, failed=0](debian12/ansible-first.txt) | [changed=0, failed=0](debian12/ansible-second.txt) | [Guest smoke test](debian12/guest-smoke.txt), [boot check](debian12/reboot.txt) |
| Debian 13 | [changed=37, failed=0](debian13/ansible-first.txt) | [changed=0, failed=0](debian13/ansible-second.txt) | [Guest smoke test](debian13/guest-smoke.txt), [boot check](debian13/reboot.txt) |

Both releases passed hardware acceleration and ran a transient KVM-accelerated guest. Each libvirt exporter reported the running domain and the exporter account's attempt to suspend the guest via the read-only socket was refused. Both Node Exporters could read the textfile collector. Chrony synchronized and the scheduled ICMP probe reported zero observed loss to the guest gateway. Debian 12 had an inactive packaged NAT definition with autostart off. Debian 13 had an empty libvirt network list. The [Debian 13 firewall negative test](debian13/firewall-negative.txt) reached the host via ICMP from a source outside the configured allowlists, while SSH and both metrics ports timed out.

One Debian 12 image ignored the optical NoCloud drive and booted without the intended account. A fresh guest with the seed attached as a read-only VirtIO disk picked up the correct settings. A Debian package-mirror download also timed out and was retried. The Debian 13 reboot check exposed a firewall unit ordering cycle that dropped libvirt socket jobs. The firewall unit now runs before network initialization with explicit dependencies. Both releases passed a subsequent reboot with SSH, the firewall, the libvirt sockets and both dedicated exporter services active. Both also passed the post-fix zero-change run ([Debian 12](debian12/ansible-after-firewall-fix-second.txt), [Debian 13](debian13/ansible-after-firewall-fix-second.txt)).

[Static checks](static-checks.txt) cover Ansible syntax and lint, Yamllint, shell syntax, ICMP unit tests, Prometheus config and rules, the RAID telemetry regression and Alertmanager config.

## Simulated alert delivery

The isolated fixture used the repository's production rules and durations. `HostRaidDegraded` fired through the `nonpaging-test` route and `ExpectedVmUnavailable` through `paging-test`. Both were active in [Prometheus](alerts/prometheus.json) and [Alertmanager](alerts/alertmanager.json). The [Alertmanager UI](alerts/alertmanager.png) and [capture time](alerts/captured-at.txt) are preserved. The test stack was removed after capture.

The hardware test guests used virtualization available on the controller. Production network integration, physical storage and NIC failures, and Ceph failover were outside the lab scope. The IOMMU and secure guest advisories are retained in the smoke-test output.
