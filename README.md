# Out-of-Band Broken-Boot Recovery

> **Recover a headless server that won't boot and has no OS network — entirely over its serial console (the SoL view). Two real boot failures injected and fixed: a broken GRUB and a bad fstab.**

![QEMU](https://img.shields.io/badge/QEMU-KVM-orange)
![Linux Boot](https://img.shields.io/badge/Boot-GRUB%20%C2%B7%20systemd-informational)
![IPMI](https://img.shields.io/badge/Out--of--Band-IPMI%20%C2%B7%20SoL-005073)
![Recovery](https://img.shields.io/badge/Skill-Break%2FFix-success)

## 📋 Overview
This project models the job a data-center technician does when a server is **dark**: no video, no OS network, won't boot. The only way in is **out-of-band** — a serial console (what IPMI **Serial-over-LAN** provides). A QEMU VM is the "server"; its serial line is the SoL channel. I inject two classic boot failures, diagnose each **over the serial console**, and recover them using an out-of-band rescue workflow (offline disk repair via `qemu-nbd`, the analog of PXE-booting a rescue image).

## 🔨 What I built
- **A headless VM lab** — `setup.sh` fetches and preps a Debian image (root login + serial console); `boot.sh` boots it with the serial console captured to a log (the SoL view).
- **`oob-lab.sh`** — one-command break/fix for each fault, editing the VM disk offline via `qemu-nbd`.
- **Two incident labs** — a GRUB-stage failure and a systemd-stage failure, each with the real serial capture, diagnosis, and fix.

## 🧭 Where each failure lands in the boot sequence
```mermaid
flowchart LR
    POST --> BIOS --> GRUB --> Kernel --> initramfs --> systemd --> Targets
    GRUB -. "Bug #5: kernel not found" .-> X1[GRUB error]
    systemd -. "Bug #6: bad fstab" .-> X2[Emergency mode]
```

## 🎯 What it demonstrates
| Area | Skill shown |
|---|---|
| **Out-of-band access** | Driving a headless, network-dead server entirely over a serial console (SoL) |
| **Boot internals** | POST → GRUB → kernel → initramfs → systemd; isolating which stage failed |
| **GRUB / bootloader** | Diagnosing and repairing a missing-kernel boot failure |
| **systemd / storage** | Emergency mode from a bad `fstab`; the role of `nofail`; `journalctl -xb` |
| **IPMI / BMC** | `ipmitool` power control, `sol activate`, `bootdev pxe`, `sel`/`sdr` workflow |

## 🔧 Incident labs
**Bug #5 — Broken GRUB (missing kernel).** GRUB loads but its kernel path is gone:
`error: file '/boot/vmlinuz-...' not found` → `error: you need to load the kernel first`. A bootloader-stage failure, seen and fixed over SoL by restoring the kernel/bootloader.

**Bug #6 — Bad fstab → emergency mode.** The kernel boots, but a required mount for a non-existent device hangs systemd ~90s, then: `Timed out waiting for device /dev/sdb1` → `Dependency failed for /data` → **Emergency Mode**. Fixed by removing the entry (and adding `nofail`).

Full walkthrough with real serial captures → [`PROJECT3_RUNBOOK.md`](PROJECT3_RUNBOOK.md)

## ▶️ Quick start
```bash
./setup.sh                 # one-time: fetch + prep the VM image
./boot.sh ; tail -F console.log   # boot; watch the serial console (SoL)
./oob-lab.sh break-grub    # inject a fault, reboot, diagnose over serial
./oob-lab.sh fix-grub      # recover
```

## 💡 Key takeaways
- When a server is dark, **out-of-band (SoL/BMC) is the only way in** — and it works with zero OS networking.
- **Identify the failing boot stage first:** a GRUB error and an emergency-mode drop look different and point to different fixes.
- `nofail` on non-critical `fstab` mounts prevents one missing disk from hanging the entire boot.

<sub>Salim Aden — Network & Data Center Infrastructure · Columbus, OH · salimk44d@gmail.com</sub>
