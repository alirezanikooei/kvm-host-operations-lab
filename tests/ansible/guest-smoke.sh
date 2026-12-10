#!/usr/bin/env bash
# Execute as root only inside the isolated Debian VM after provisioning.
set -euo pipefail
expected_host=${1:?Provide the isolated test host name}
test "$(hostname -s)" = "$expected_host"
grep -q '^ID=debian$' /etc/os-release
grep -E '^VERSION_ID="(12|13)"$' /etc/os-release
virt-host-validate qemu || validation_status=$?
printf 'virt-host-validate status: %s\n' "${validation_status:-0}"
systemctl is-active chrony kvm-lab-firewall kvm-lab-node-exporter kvm-lab-libvirt-exporter libvirtd-ro.socket
chronyc tracking
nft list table inet kvm_lab_host
sshd -T | grep -E '^(permitrootlogin|authenticationmethods|passwordauthentication|kbdinteractiveauthentication) '
uri='qemu+unix:///system?socket=/run/libvirt/libvirt-sock-ro'
runuser -u kvm-lab-libvirt -- virsh -r -c "$uri" list --all
address=${KVM_LAB_METRICS_ADDRESS:-127.0.0.1}
node_port=${KVM_LAB_NODE_PORT:-9100}
libvirt_port=${KVM_LAB_LIBVIRT_PORT:-9177}
work=$(mktemp -d)
domain="kvm-lab-kvm-smoke-$(cat /proc/sys/kernel/random/uuid)"
cleanup() {
  if virsh -c qemu:///system dominfo "$domain" >/dev/null 2>&1; then
    virsh -c qemu:///system destroy "$domain"
  fi
  rm -rf -- "$work"
}
trap cleanup EXIT
curl -fsS "http://$address:$node_port/metrics" > "$work/node"
grep -E '^(node_exporter_build_info|node_textfile_scrape_error)\b' "$work/node"
curl -fsS "http://$address:$libvirt_port/health" -o /dev/null
test -c /dev/kvm
cat > "$work/domain.xml" <<XML
<domain type='kvm'>
  <name>$domain</name>
  <memory unit='MiB'>128</memory>
  <vcpu>1</vcpu>
  <os><type arch='x86_64'>hvm</type><boot dev='hd'/></os>
  <devices><graphics type='vnc' listen='127.0.0.1' autoport='yes'/></devices>
</domain>
XML
virsh -c qemu:///system create "$work/domain.xml"
virsh -c qemu:///system domstate "$domain"
virsh -c qemu:///system qemu-monitor-command "$domain" --hmp 'info kvm' | tee "$work/kvm"
grep -F 'kvm support: enabled' "$work/kvm"
curl -fsS "http://$address:$libvirt_port/metrics" > "$work/libvirt"
grep -Fx 'libvirt_up 1' "$work/libvirt"
grep -F "libvirt_domain_info_state{domain=\"$domain\"," "$work/libvirt"
if runuser -u kvm-lab-libvirt -- virsh -r -c "$uri" suspend "$domain"; then
  echo 'Unexpected write access over read-only socket' >&2
  exit 1
fi
virsh -c qemu:///system domstate "$domain"
