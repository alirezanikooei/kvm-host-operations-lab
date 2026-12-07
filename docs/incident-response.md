# Incident response | Compute outage

*Scenario exercise · 300 VPS instances · Local NVMe*

## 1. First 15 minutes

**00–03 min | Declare and contain.** Declare SEV-1 on a suspected 300-VM blast radius. Assign an incident commander, compute/storage lead, network lead, and communications owner or scribe. Start a timestamped incident channel and ticket. Disable new placement and unattended recovery targeting the host. Freeze unrelated changes. Preserve both alert history and the last known VM placement and desired state.

**03–07 min | Confirm scope and customer impact.** Compare host loss with peer nodes, rack and region. Test management reachability from two viewpoints, guest egress and ingress from independent probes, and BMC access. Check last scrape and control-plane heartbeats, libvirt status, VM lifecycle history, recent changes and the PostgreSQL/MongoDB dependencies. Distinguish 300 resident VMs from confirmed affected VMs. Publish initial status while investigation continues.

**07–12 min | Use out-of-band access.** If SSH fails, open BMC serial/console, check power and SEL, and collect a minimal timestamped snapshot. Export logs to a separate collector or capture the console rather than writing to distressed storage. Check switch port history and peer health in parallel. Keep each storage query bounded. A timeout cannot reliably kill a task in uninterruptible sleep, so abandon a hung diagnostic session and avoid repeated probes.

**12–15 min | Classify and choose recovery path.** Identify the earliest common symptom, inspect available copies and backup ages, and estimate how many guests can safely recover. If sufficient evidence says guests are still serving and the fault is confined to management, keep them running. If the host is unsafe to keep active and a known recoverable copy exists, prepare the fence and restart canary. Record the decision and customer update cadence. Silence only incident duplicates with an expiry.

## 2. Parallel diagnosis

**Network.** Use `ip -s link` for errors and drops, `ethtool -S <nic>` and `ethtool -i <nic>` for ring counters and driver/firmware, and `ss -s` for socket pressure if console is responsive. Compare switch link/LACP events, CRCs, discards, forwarding changes and neighbor state against multiple path probes. Separate management and guest paths. A responsive console plus normal guest probes strongly favors a management-path incident. A TX watchdog is a driver/queue symptom and warrants independent diagnosis.

**Storage.** Read `journalctl -k` and `dmesg` for first error and timeout/reset/AER sequence, for example `dmesg | grep -iE 'nvme|I/O error|reset|timeout|AER'`. Use `cat /proc/mdstat`, `mdadm --detail /dev/md0` and `iostat -xz 1 3` for mirror state, per-device latency, queue depth and I/O progress. If devices respond, use `nvme list`, `nvme smart-log /dev/nvmeX` and `smartctl -x /dev/nvmeX` to capture serial, firmware, wear, media and error counters. Map `dm-*` and physical backing with `lsblk`, `lvs -a -o +devices,data_percent,metadata_percent`, `pvs` and `vgs` only when the stack is responsive. Capture thin data and metadata fullness and journal state.

**Kernel and hardware.** Check hung-task stacks, `ps -eo pid,stat,wchan:32,comm`, `/proc/pressure/{io,memory,cpu}`, memory and cgroup OOM evidence, and kernel taint/version. Preserve prior boot, crash dump or pstore if available. Check BMC SEL for PSU, thermal, ECC, watchdog and PCIe events, and compare timestamps with kernel AER and switch events. Use PCI topology to test a shared-root-port or backplane hypothesis. Compare sibling hosts and maintenance history. Treat a quiet BMC log as inconclusive.

## 3. Reboot and fencing decision

Preserve volatile evidence and verify the boot path, volume layout, backup age and rollback plan before rebooting. A controlled reboot is acceptable if the incident commander approves, console access works, evidence is captured, writes are quiesced or the crash-consistency consequences are understood, and either storage is safe to recover or the node stays isolated with guest autostart blocked. A reboot that restores the NIC or causes an NVMe device to reappear still leaves integrity and recurrence unresolved.

Avoid rebooting a host with healthy running guests just to restore SSH. Defer booting into an uncertain array or damaged thin pool with automatic recovery or guest start enabled. Avoid repeated power cycles or forced array assembly. If the source is hung and another host will assume VM identity, positively fence via BMC power-off or a verified independent power control path. Confirm the intended chassis is off and will stay off on power return. When fencing cannot be confirmed, hold takeover and escalate to datacenter staff. Preserve evidence before power-off whenever feasible without extending material customer harm.

## 4. Recover the 300 VMs

1. Build a per-VM list of intended power state, tier, disk location and freshness, IP/MAC identity, backup status and upstream dependencies. Keep the source quarantined. Use a single writer and record resume decisions.
2. **Local NVMe branch.** Local disk images cannot be attached from another compute node by default. Verify surviving mirror members, PV/thin metadata and filesystem health offline where possible. Image damaged media or clone recoverable volumes before repair and mount the copy read-only where appropriate. If local data is verified, transfer it to clean storage or recover on the isolated repaired host with explicit ownership. Restore unavailable or suspect disks from a validated backup, report the restore point and any uncertainty. Escalate irrecoverable data rather than silently creating empty guests.
3. **Replicated-storage branch.** Verify control-plane and storage quorum, image-level PG availability, capacity and exclusive disk ownership. Confirm fencing and old watcher/blocklist status as applicable. On a repaired source, verify the same prerequisites before allowing local restarts.
4. Start 3–5 canaries, then batches of 10–20 across healthy hosts, priority and dependency order first. Confirm graph and control-plane identity, storage latency and error rate, NIC loss, tenant path reachability, application read/write checks where permitted, and network announcements. Hold next batch if any of those deteriorate or storage queues cross the regional recovery budget. Stop and reassess conflicting ownership, stale routes or unexpected filesystem errors. Reconcile stopped-by-design guests and publish counts recovered, pending and under data review.

## 5. Control recurrence and communicate

Use separate failure domains and resilient storage, independent boot mirrors and off-host logs. Measure device/array presence, latency, thin metadata exhaustion, blocked I/O, memory PSI, switch/host loss, firmware age, NVMe error counters and BMC events. Set compute and storage recovery headroom under realistic boot storms. Rate-limit snapshot deletion and backups, stagger them regionally and exercise restores. Qualify drive/NIC firmware in canaries and test fenced failover during controlled maintenance.

**Internal.** Post suspicion, impact range, owners and next update immediately. Update at least every 10 minutes and before a fence, restore or major decision. Record evidence, decision authority, elapsed time and remaining risk.

**Customers.** Within 10 minutes of declaration, post affected region and observed symptoms with a next update time. Update every 15–30 minutes with recovery progress and confirmed scope. Contact affected restore customers privately about restore points and possible data impact. Resolve once independent checks are stable and residual cases have explicit owners. Share a postmortem with timeline, impact, established cause, open hypotheses, actions and owners. Keep customer identifiers and raw logs private.
