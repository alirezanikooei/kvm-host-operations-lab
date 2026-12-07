# Log analysis | Storage failure

*Host compute-017 · September 9 · Journal timestamps as recorded*

## 1. Primary finding

The earliest critical signal is at **03:13:58**, when `nvme1` stops completing requests on I/O queue 6 and the admin queue 0. Recovery escalates from abort to controller reset, then fails. The device and namespace disappear, followed by errors through the storage stack and VM failures. This establishes an **NVMe controller/path failure as observed by Linux**. The excerpt does not identify a failed physical component.

## 2. Chronological evidence

- **03:11:52–03:12:47** Snapshot rotation launches. Ansible logs in with a key and its session closes. Neither line records a disk fault.
- **03:13:58** NVMe I/O and admin queue requests time out. The driver attempts aborts.
- **03:14:28** Request still times out. The driver resets the controller and reports abort status 0x371.
- **03:14:59** Controller reset fails readiness. Linux disables/removes the device and namespace capacity falls to zero. Writes against nvme1n1 return I/O errors. md0 marks nvme1n1p2 failed and reports continuing on one member.
- **03:14:59** Device-mapper thin metadata insert fails with -5 (EIO), aborts the transaction, and switches the pool read-only. Confirm the actual device layering to explain the EIO.
- **03:15:00** EXT4 reports aborted journals on dm-7 and dm-12 and remounts both read-only. The logged command context is QEMU. It gives no direct evidence about the guests' own filesystems.
- **03:15:02–03:15:04** QEMU monitor closes with I/O error, vm-2810447 crashes and two VMs pause under werror=stop. The metrics exporter fails opening its state database on read-only storage and enters a restart loop.
- **03:15:31** jbd2/dm-7-8 is blocked in uninterruptible D state for over 120 seconds. The warning time is later than the apparent blocking onset.
- **03:16:12** QEMU invokes OOM killer. The kernel reports high anonymous memory plus substantial dirty and writeback pages, kills PID 88213 and libvirt records vm-2811207 crashing.
- **03:16:44–03:17:44** ixgbe RX no-buffer drops grow. Node Exporter's missing diskstats at 03:17:03 matches the earlier device removal. A worker is also reported blocked at 03:17:31.
- **03:18:02** NETDEV WATCHDOG reports TX queue 4 timeout and ixgbe resets. This is temporally consistent with loss of reachability.

## 3. Causal assessment

**Established.** NVMe timeouts and reset failure precede Linux losing the device and individual writes returning EIO. RAID1 loses a member. The thin layer reports an aborted metadata update and read-only transition. EXT4 and QEMU subsequently report I/O failure. Exporter restart messages and missing diskstats are consequences of the read-only filesystem and lost namespace respectively. OOM directly causes at least one QEMU termination.

**Likely.** The storage failure is the initiating incident. Loss of a working NVMe path and blocked I/O can back up dirty writeback and reduce reclaimable memory. With high anonymous memory load, this can amplify pressure until an allocation fails. D-state tasks and dirty/writeback counts support this mechanism. The excerpt lacks baseline memory headroom, reclaim stalls and full allocator context, so ordinary overcommit, an allocation burst or cgroup/NUMA pressure also remain possible.

**Unproven storage linkage.** A healthy surviving RAID1 member should usually allow new I/O. The log reports md0 surviving and does not show that every thin-pool PV or metadata LV was backed only by healthy md0. Outstanding failures, an unmirrored metadata/data path, a second slow/failing device or a shared failure domain could explain the EIO. Map dm-253:2, dm-7, dm-12, both NVMe devices and their actual paths before declaring the mirror broken.

**Unproven network linkage.** RX starvation and TX timeout are real symptoms. CPU/IRQ starvation, reclaim pressure or a shared PCIe/power issue might connect them to the storage incident. Independent NIC/firmware, switch, PCIe or driver failure remain plausible. RX no-buffer drops indicate receive ring pressure and do not quantify end-to-end packet loss. Confirm the customer's traffic and timing independently.

## 4. Noise and follow-up evidence

The successful Ansible login/logout and PAM lines are routine unless controller history shows a relevant change. Kernel boilerplate about taint and suppressing hung-task reports does not explain the fault. Exporter restart counters add little after the initial read-only error. The snapshot cron launch is an investigation lead. Check job completion, operations performed, per-volume queue depth, discard/snapshot activity and baseline schedules before deciding whether it triggered load that exposed an underlying fault.

1. Capture full preceding kernel and prior-boot journals, stalled-task stacks, NVMe error/SMART, serial and firmware, PCIe AER and link counters, PCI topology, and BMC thermal, PSU and SEL history. Compare affected device and slot with a known-good peer in a scheduled test.
2. Map actual PV/VG/LV, thin data and metadata, filesystem mounts and RAID members. Inspect the surviving device's latency, error counters and md recovery history. Preserve a block-level copy before any repairs.
3. Pull Prometheus disk latency/queue depth, IO/memory PSI, dirty and writeback, swap, cgroup events, and the full OOM dump including allocation constraints. Correlate snapshot duration and changes from Ansible, the control plane and the host.
4. Correlate ixgbe firmware, ring and interrupt metrics with softirq, CPU scheduling, hardware counters, switch logs and independent probes. Normalize timestamps and clock offsets before inferring event order across systems.
