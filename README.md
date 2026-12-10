# KVM Host Operations Lab

An Ansible role for a fresh Debian amd64 KVM host, a Prometheus and Alertmanager configuration, and an operational design for regional VPS availability. The [validation record](tests/evidence/README.md) distinguishes observed runtime results from planned recovery targets.

## Provision an isolated Debian host

1. Follow the [lab provisioning guide](docs/lab.md). Start with a fresh Debian 12 or Debian 13 server, a verified SSH host key, an accessible KVM device, and a non-root bootstrap user with key-based SSH and sudo. A physical host uses its CPU virtualization directly. A VM needs nested virtualization only when used for testing. Confirm the console works and keep an existing SSH session open.
2. Install the controller dependencies and copy the sample inventory. Set `ansible_host`, `ansible_user` and `ansible_ssh_common_args` if needed. Populate `kvm_host_admin_keys` with public keys only. For `kvm_host_management_cidrs`, enter the SSH peer as the guest sees it, including the jump host's egress IP when applicable. Verify the inventory points to the new guest before setting `kvm_host_provision_approved: true`.

   ```bash
   ansible-galaxy collection install -r ansible/requirements.yml
   cp ansible/inventory/hosts.example.yml ansible/inventory/hosts.local.yml
   ansible-playbook -i ansible/inventory/hosts.local.yml ansible/site.yml --syntax-check
   tests/ansible/repeat.sh ansible/inventory/hosts.local.yml debian-kvm-host
   ```

3. Verify a fresh key-based login for the bootstrap and operator before closing the existing session. The new operator has a locked password and gains passwordless sudo only when `kvm_host_admin_passwordless_sudo` is explicitly enabled. Run `tests/ansible/guest-smoke.sh debian-kvm-host` as root, substituting the actual hostname on an isolated test system. Capture its output in `tests/evidence/` and record any `virt-host-validate` warnings and whether a KVM-backed transient domain ran. The transient domain uses no disks or network. An OS boot and guest networking are separate tests.

The role proves a fresh public-key-only bootstrap connection before changing SSH and verifies another after the firewall is active. It checks the source address observed by the server, validates the effective SSH policy, and reloads the service only after a successful validation. Keep console access during provisioning.

The firewall defaults to drop for traffic addressed to the host. It permits loopback, established traffic, necessary address configuration and ICMP, SSH from the management CIDRs, and metrics from optional scrape CIDRs. An atomic nftables transaction replaces only the role-owned input table. Its systemd unit loads the rules before network setup, including after a reboot. The role rejects enabled or active competing firewall services and leaves guest forwarding to the site network configuration.

The role selects Debian 12 or 13 libvirt and Node Exporter packages. Both releases use local socket-activated `libvirtd`, a root-only write socket, and a restricted exporter read-only socket. TCP and TLS libvirt sockets are masked. Debian 12 installs a packaged default NAT definition and the role keeps it from autostarting by default. Debian 13 selects the split QEMU, network, storage, log and lock driver packages without installing the default NAT definition. Persistent journald keeps a bounded local history, Chrony synchronizes the host clock, and the single sysctl `kernel.kptr_restrict=2` limits kernel pointer exposure. [Debian 12 libvirt packages](https://packages.debian.org/bookworm/libvirt-daemon-system) · [Debian 13 release notes](https://www.debian.org/releases/trixie/release-notes/issues.en.html#significant-changes-to-libvirt-packaging) · [Libvirt daemon docs](https://libvirt.org/daemons.html)

## Monitoring setup

Default exporter listeners are loopback. For the lab, tunnel both ports via SSH and run the example Prometheus and Alertmanager locally. For a central scrape service, bind to a specific management IPv4 address, allow its source in `kvm_host_scrape_cidrs`, and update the scrape targets and port numbers. Configure one stable `host` label, unique per compute node and shared between its two jobs. Treat metrics as internal operational data. Remove sensitive guest metadata families before ingest if required.

```bash
promtool check rules monitoring/prometheus/rules/kvm-host.yml
promtool check config monitoring/prometheus/prometheus.yml
promtool test rules tests/monitoring/raid.test.yml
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
