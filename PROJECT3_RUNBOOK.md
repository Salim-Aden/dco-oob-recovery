# Project 3 — Out-of-Band Broken-Boot Recovery

**Goal:** recover a **headless server with no OS network** over its **serial console (the SoL view)** after two boot failures — a broken GRUB and a bad fstab — using an out-of-band rescue workflow.
**Repo files:** `setup.sh`, `boot.sh`, `oob-lab.sh`, this runbook.

---

## The setup
A QEMU VM is the "server." Its **serial console is the out-of-band channel** — exactly what IPMI **Serial-over-LAN (SoL)** gives you: a text console to a box that has no working OS network. Boot failures and recovery all happen over that serial line.

```bash
./setup.sh      # fetch + prep a Debian cloud image (root/root, serial console)
./boot.sh       # boot headless; serial console -> console.log
tail -F console.log   # this is your SoL view
# stop: sudo pkill -9 qemu
```
Destructive edits are done **offline via `qemu-nbd`** (`oob-lab.sh`) — the model for repairing a dead box by booting a rescue environment / mounting its disk out-of-band.

### Boot sequence (know this cold)
`POST → BIOS → GRUB → kernel → initramfs → systemd → targets`
Each bug below lands at a different stage.

---

## BUG #5 — Broken GRUB (missing kernel) — fails at the GRUB stage

### Inject
```bash
./oob-lab.sh break-grub        # renames /boot/vmlinuz-* so GRUB can't find it
./boot.sh ; tail -F console.log
```
### Symptom (real serial capture)
```
Booting `Debian GNU/Linux'
Loading Linux 6.1.0-58-cloud-amd64 ...
error: file `/boot/vmlinuz-6.1.0-58-cloud-amd64' not found.
error: you need to load the kernel first.
Press any key to continue...
```
### Diagnose
"GRUB loads but its configured `linux /boot/vmlinuz-...` points at a kernel that isn't there — a missing/renamed kernel after a bad update or a half-finished package operation. It's a **bootloader-stage** failure, before the kernel ever runs. Over SoL I can see the exact missing path."
### Fix + verify
```bash
./oob-lab.sh fix-grub          # restore the kernel (real fix: reinstall kernel / grub-install + update-grub from rescue)
./boot.sh ; tail -F console.log   # -> reaches `login:`  (recovered)
```

---

## BUG #6 — Bad fstab → systemd emergency mode — fails at the systemd stage

### Inject
```bash
./oob-lab.sh break-fstab       # adds a required mount for a device that doesn't exist
./boot.sh ; tail -F console.log
```
### Symptom (real serial capture)
```
[ TIME ] Timed out waiting for device dev-sdb1.device - /dev/sdb1.
[DEPEND] Dependency failed for /data.
         emergency.target - Emergency Mode.
You are in emergency mode. After logging in, type "journalctl -xb" to view ...
Give root password for maintenance:
```
### Diagnose
"The kernel booted fine — this is a **systemd/local-fs** failure. An `/etc/fstab` entry without `nofail` makes the mount **required**; the device never appears, systemd waits ~90s, times out, `local-fs.target` fails, and it drops to **emergency mode**. The log names the offending device (`/dev/sdb1` → `/data`)."
### Fix + verify
```bash
# real fix at the emergency shell: mount -o remount,rw / ; edit /etc/fstab (remove line or add nofail)
./oob-lab.sh fix-fstab
./boot.sh ; tail -F console.log   # -> reaches `login:`  (recovered)
```
> Lesson: always add `nofail` to non-critical mounts so a missing disk can't hang the whole boot.

---

## IPMI / BMC — the real out-of-band command workflow
In a data center the BMC (iDRAC/iLO/BMC) gives you this out-of-band, independent of the OS and even of main power. The commands a tech runs:
```bash
ipmitool -I lanplus -H <bmc-ip> -U <user> -P <pass> chassis status      # power state
ipmitool ... chassis power on|off|cycle|reset                           # OS-independent power control
ipmitool ... sol activate                                               # <-- the serial console used above
ipmitool ... chassis bootdev pxe options=persistent                     # force next boot to PXE (rescue)
ipmitool ... sel list                                                   # system event log (hardware faults)
ipmitool ... sdr list                                                   # sensors (temp/fan/voltage)
```
In this lab the **QEMU serial console stands in for `sol activate`** — same recovery experience. `bootdev pxe` is how you'd netboot a rescue image to repair a disk like `oob-lab.sh` does offline.

---

## STAR stories (fill Action/Result in YOUR words, <2 min)

**Story 5 — Dead boot, recovered over SoL (Bias for Action).** A headless server wouldn't boot and had no OS network. I connected over the serial console (SoL), saw GRUB failing with "kernel not found," booted a rescue path, restored the kernel/bootloader, and verified a clean boot — never needing physical or network access to the OS.

**Story 6 — Boot hung in emergency mode (Ownership).** A server dropped to emergency mode after a change. Over SoL I saw it timing out on a missing device from `/etc/fstab`; I remounted root read-write, removed the bad entry (and added `nofail` as the real fix), and it booted clean — then made `nofail` the standard so one missing disk can't hang a boot again.

## Anki cards (your words)
- Boot sequence: POST → BIOS → GRUB → kernel → initramfs → systemd → targets
- What SoL (serial-over-LAN) is and why it's "out-of-band"
- GRUB "file not found / you need to load the kernel first" → cause + fix
- systemd emergency mode from fstab; role of `nofail`; `journalctl -xb`
- `ipmitool` chassis power / sol activate / bootdev pxe / sel / sdr
- BMC = independent of OS and main power

## Feynman self-check
1. A server is dead and off the network — how do you even see what's wrong?
2. GRUB error vs emergency mode — which boot stage is each, and how do you tell?
3. Why does `nofail` in fstab matter?

## Teardown
```bash
sudo pkill -9 qemu 2>/dev/null
# optional: rm server.qcow2 base.qcow2   (reclaim ~1.5 GB)
```
