# Validation record

| Check | Observed status |
| --- | --- |
| Bare-metal discovery | SSH alias resolution worked using the user's SSH config. The TCP socket was blocked before login. The sandbox rejected the escalated SSH attempt. Hypervisor, network, disk, existing VMs and capacity could not be inventoried. |
| Debian 13 VM | No host changes. Proposed name is `kvm-lab-debian13-test` with 4 vCPU, 8 GiB RAM and a 40 GiB independent disk, conditional on real host discovery. Image download/checksum verification, creation and reachability remain pending. |
| First/second Ansible run | Pending. No guest recap or zero-change claim. |
| Ansible syntax | Passed. |
| YAML and shell | 18 YAML files parsed with duplicate-key rejection, and Bash scripts passed syntax checks. Standalone Yamllint and Ansible Lint were unavailable. |
| Prometheus and Alertmanager config checks | Compose rendered successfully. Promtool and amtool were unavailable. |
| ICMP collector | Four local tests with simulated fping outputs passed. Real ICMP and systemd timer remain untested. |
| Simulated alert delivery | The Compose launcher failed before starting services because the Docker socket was inaccessible. Neither `HostRaidDegraded` nor `ExpectedVmUnavailable` has been verified as firing. No API evidence or screenshots exist for these tests. |
| KVM and exporters | Controller `virt-host-validate qemu` failed because `/dev/kvm` and `/dev/net/tun` are unavailable inside the sandbox. The controller result says nothing about the remote hypervisor. Live exporter health, read-only access and nested KVM remain pending. |
| Documents | All pages of both A4 PDFs and the PNG architecture diagram rendered and were visually reviewed. |
| GitHub | `gh auth status` and repository lookup failed at the network boundary. The CLI's credential warning did not follow a completed API authentication request. Direct access also failed. No remote repository creation or push took place. |

[Discovery output](discovery.txt) · [Local checks](local-checks.txt)

The alert fixture exercises the same rules as production against synthetic metric inputs. The journal excerpt and HA documents are scenario analysis and design respectively. Ceph and LINSTOR were not deployed or benchmarked.
