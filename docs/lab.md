# Isolated Debian validation

## Discovery and go/no-go

Read-only through `ssh lab-hypervisor`: identify the OS, CPU allocation and current load (`lscpu`, `uptime`), available RAM (`free -h`), storage capacity and backing filesystem (`df -hT`, `lsblk`), network (`ip -br address`, bridge and hypervisor network inventory), and all VM names and allocations. Identify the installed platform before using its CLI. For libvirt, use `virsh list --all`, `virsh net-list --all`, `virsh pool-list --all`, `virsh domcapabilities` and read the chosen network/pool details. For Proxmox, use `qm list`, `pvesm status` and the existing network configuration. Check reported KVM availability and read the Intel or AMD nested module parameter where exposed. Confirm the new name and disk path are free, and choose an existing network with private reachability and an existing suitable storage location. Reduce requested resources when operational headroom is insufficient. Host networking, kernel, bridges, firewalls and hypervisor configuration require separate authorization before any change.

## Verified image and boot

Use an official Debian GenericCloud amd64 QCOW2 from the Debian Cloud Team's Bookworm or Trixie directory. Select a versioned build where available. Download the exact matching `SHA512SUMS` over TLS and verify the selected filename before importing. If the build publishes a detached signature, verify it with the Debian Cloud team's independently trusted signing key. Keep the build URL and matching hash in sanitized test evidence. [Official cloud images and verification guidance](https://cdimage.debian.org/cdimage/cloud/)

```bash
# Run in the new guest's private staging directory using the selected versioned build URL.
base=${DEBIAN_CLOUD_BUILD_URL:?Select a versioned official build}
image=${DEBIAN_CLOUD_IMAGE:?Set the exact GenericCloud amd64 qcow2 filename}
curl -fLO "$base/$image"
curl -fLO "$base/SHA512SUMS"
awk -v name="$image" '$2 == name || $2 == "*" name {print; found=1} END {exit !found}' SHA512SUMS > image.sha512
sha512sum --check image.sha512
```

Use a new independent copy or import owned by the new guest. Use the existing platform's supported VM create operation, with VM name `kvm-lab-debian13-test`, disk `kvm-lab-debian13-test.qcow2` or a separate equivalent volume, 4 vCPU, 8 GiB RAM and 40 GiB disk. Pass through the host CPU only when nesting is already supported. Use the existing network with no new bridge, NAT rule or port forward. Do not run the KVM role on the physical host.

Use OVMF UEFI if available. On the test hypervisor, the legacy firmware looped in GRUB and UEFI started the verified image. Use a NoCloud seed, for example `cloud-localds kvm-lab-debian13-test-seed.iso user-data meta-data` on a controller with the tool available, or the installed VM platform's Cloud-Init support. Set metadata `instance-id` and `local-hostname` to the unique guest name. Example user-data, with the public key substituted locally.

```yaml
#cloud-config
users:
  - default
ssh_authorized_keys:
  - <operator SSH public key>
disable_root: true
ssh_pwauth: false
```

Boot the guest and obtain the address via the console, lease table or guest agent already supported by the platform. Verify the VM's SSH host key via the guest console. Use the existing private path or `ProxyJump lab-hypervisor` and retain strict host key checking. Record the guest OS, resource configuration, approved path and redacted connection evidence. On the guest, inspect the VMX/SVM flags and /dev/kvm, then use the transient KVM smoke test. A CPU flag or module parameter alone does not prove nested acceleration.

For a headless QEMU lab, use a fresh QCOW2 overlay with the verified image as its backing file. The NoCloud ISO may also be attached as a read-only VirtIO disk. This is useful when an older cloud kernel does not expose the emulated optical drive. An SSH forward bound to localhost is enough for a local controller.

## Original validation deployment

The test used firmware already installed on the hypervisor, a 40 GiB raw LVM volume created solely for this VM, and the existing libvirt NAT network. The verified QCOW2 was converted to the freshly zeroed volume while the VM was stopped. The first attempt used legacy firmware and looped at GRUB. Switching the guest definition to OVMF UEFI resolved the boot issue. The role ran inside the resulting guest. The trusted serial console supplied its public SSH host-key fingerprint, which was matched against the key fetched through the bastion.
