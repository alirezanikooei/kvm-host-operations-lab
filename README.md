# KVM Host Operations Lab

An Ansible role for a fresh Debian 13 amd64 KVM host, a Prometheus and Alertmanager configuration, and an operational design for regional VPS availability. The [validation record](tests/evidence/README.md) distinguishes local checks, blocked runtime tests and planned recovery targets.

## Provision an isolated Debian host

1. Follow the [lab provisioning guide](docs/lab.md). Start with a clean Debian 13 guest, a verified SSH host key, and a non-root bootstrap user that authenticates by public key and has sudo. Confirm the console works and keep an existing SSH session open.
2. Install the controller dependencies and copy the sample inventory. Set `ansible_host`, `ansible_user` and `ansible_ssh_common_args` if needed. Populate `kvm_host_admin_keys` with public keys only. For `kvm_host_management_cidrs`, enter the SSH peer as the guest sees it, including the jump host's egress IP when applicable. Verify the inventory points to the new guest before setting `kvm_host_provision_approved: true`.

   ```bash
   ansible-galaxy collection install -r ansible/requirements.yml
   cp ansible/inventory/hosts.example.yml ansible/inventory/hosts.local.yml
   ansible-playbook -i ansible/inventory/hosts.local.yml ansible/site.yml --syntax-check
   tests/ansible/repeat.sh ansible/inventory/hosts.local.yml
   ```

3. Verify a fresh bootstrap and new operator login with public-key auth and run `sudo -n true` as the operator before closing the existing session. Use `tests/ansible/guest-smoke.sh` as root on the isolated guest. Capture its output in `tests/evidence/` and record any `virt-host-validate` warnings and whether a KVM-backed transient domain ran. The transient domain uses no disks or network. An OS boot and guest networking are separate tests.

The role uses Debian's socket-activated, local `libvirtd` with split Debian 13 packages. It explicitly masks TCP/TLS sockets, restricts the read-write socket to root and installs the storage driver, and omits the `libvirt-daemon-system` metapackage, which pulls in a default guest network. It changes neither physical interfaces nor storage partitioning. `kernel.kptr_restrict=2` limits kernel address disclosure even to ordinary diagnostic output. Obtain symbols via the authorized debugging workflow when needed. The default nftables input policy is drop. Established connections, loopback, DHCP replies, ICMP/ICMPv6, and explicitly allowed TCP sources are supported. Review host policy before enabling any additional VM network or service. [Debian release notes](https://www.debian.org/releases/trixie/release-notes/issues.en.html#significant-changes-to-libvirt-packaging) · [Trixie libvirt unit file list](https://packages.debian.org/trixie/amd64/libvirt-daemon/filelist) · [Libvirt daemon docs](https://libvirt.org/daemons.html)

For Debian 12, resolve its older node exporter and its libvirt packaging separately. Recheck unit ownership and dependencies, nft syntax and Debian's older OpenSSH and systemd behavior. The role's Debian 13 guard keeps this untested package and ruleset combination explicit.

## Monitoring setup

Default exporter listeners are loopback. For the lab, tunnel both ports via SSH and run the example Prometheus and Alertmanager locally. For a central scrape service, bind to a specific management IPv4 address, allow its source in `kvm_host_scrape_cidrs`, and update the scrape targets and port numbers. Configure one stable `host` label, unique per compute node and shared between its two jobs. Treat metrics as internal operational data. Remove sensitive guest metadata families before ingest if required.

```bash
promtool check rules monitoring/prometheus/rules/kvm-host.yml
promtool check config monitoring/prometheus/prometheus.yml
amtool check-config monitoring/alertmanager/alertmanager.yml
yamllint .
ansible-lint ansible/site.yml
tests/monitoring/verify.sh
```

The isolated test stack shares the actual production rules file and holds the same alert durations. Simulated metrics describe one degraded array and one intentionally simulated unexpectedly stopped guest. The script queries both APIs and tears down the test containers and dedicated volumes. To capture the running Alertmanager UI as well, install Selenium, Firefox and geckodriver, then set `KVM_LAB_CAPTURE_SCREENSHOT=1`. Separate test and production labels and targets. [Exporter contracts and alert policy](monitoring/exporters/README.md)

## Reports and evidence

- [HA design](docs/architecture.md) and [architecture diagram](submission/architecture.png)
- [Incident response](docs/incident-response.md) and [PDF](submission/incident-response.pdf)
- [Storage failure log analysis](docs/log-analysis.md) and [PDF](submission/log-analysis.pdf)
- [Assumptions and trade-offs](submission/assumptions-and-tradeoffs.md)

Graphviz source is in `diagrams/architecture.dot`. Regenerate with `dot -Tsvg` and `dot -Gdpi=170 -Tpng`. Generate both PDFs from their Markdown sources with `submission/render.sh` using LuaLaTeX, the TeX Markdown package and Liberation fonts.
