# Validation record

The [role review](role-review/README.md) includes the release matrix, updated alert evidence and firewall checks for the Debian 12/13 revision. The original Debian 13 captures are retained below.

These captures come from the original validation run. Host, service, volume and metric identifiers were normalized for this public edition. Outcomes, timings and alert states were preserved. The renamed role was syntax-checked separately.

Validation ran on December 8, 2026 on a Debian 13.8 GenericCloud guest named `kvm-lab-debian13-test`. The guest has 4 vCPUs, 8 GiB RAM and a new 40 GiB LVM volume. SSH used an existing private libvirt NAT network through a bastion. The verified official image build, filesystem headroom and boot correction are recorded in [discovery.txt](discovery.txt). The physical host and existing VMs retained their configuration.

| Check | Observed result |
| --- | --- |
| Ansible initial run | `ok=47 changed=38 unreachable=0 failed=0` on the fresh VM. [First run](ansible-first.txt) |
| Ansible repeat | `ok=39 changed=0 unreachable=0 failed=0`. [Second run](ansible-second.txt) |
| Host configuration | Both bootstrap and ops accounts established fresh key-authenticated SSH sessions and used sudo. Host firewall and Chrony were active, and Chrony synchronized. [Guest smoke test](guest-smoke.txt) |
| KVM and exporters | `virt-host-validate qemu` exited 0 with advisory warnings about IOMMU and secure guest capabilities. A transient nested domain ran with `kvm support: enabled`. Node Exporter and libvirt metrics were readable on loopback, and libvirt's read-only socket refused a suspend request. The domain was stopped and removed by the test. [Guest smoke test](guest-smoke.txt) |
| ICMP probe | The scheduled service published a fresh sample with zero observed loss to the lab gateway. Four local tests also exercised simulated fping outputs. [Guest smoke test](guest-smoke.txt) · [Local checks](local-checks.txt) |
| Static tests | Ansible syntax, Ansible Lint, Yamllint, Bash syntax, Compose syntax, Promtool config and rules, and Alertmanager config passed. [Local checks](local-checks.txt) · [Monitoring checks](monitoring-checks.txt) |
| Simulated alert delivery | `HostRaidDegraded` fired and reached `nonpaging-test`. `ExpectedVmUnavailable` fired and reached `paging-test`. Both were active in Alertmanager. The isolated containers and network were removed after evidence capture. [Prometheus query](simulated-alerts/prometheus.json) · [Alertmanager API](simulated-alerts/alertmanager.json) · [UTC capture time](simulated-alerts/captured-at.txt) · [Alertmanager screenshot](simulated-alerts/alertmanager.png) |
| Documents | Both pages of each PDF and the architecture diagram were rendered and visually inspected. |

Two monitoring issues surfaced while validating. Promtool caught an unmatched parenthesis in the memory warning. Live evaluation caught a label-matching error in the RAID degradation rule after a comparison dropped the `state` label. Both were corrected and rules were revalidated without reducing the alert durations. The Docker Hub mirror returned HTTP 502 for the Python fixture tag. The same pinned Docker Official Image tag was pulled through Public ECR and tagged locally for Compose.

The nested test exercised KVM acceleration and firmware in a diskless and networkless domain. The scope excludes a nested guest OS boot, physical NVMe and NIC fault injection, production paging delivery, and Ceph/LINSTOR failover or recovery benchmarks. The journal excerpt is a scenario analysis. RPO/RTO values are design targets.
