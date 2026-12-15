# Out-of-Band Broken-Boot Recovery

A lab for recovering a headless server that won't boot and has no OS network — the only way in is out-of-band, over a serial console (what IPMI Serial-over-LAN gives you). A QEMU/KVM VM stands in for the server; its serial line is the console. I break the boot two ways and recover each over that console.

![QEMU](https://img.shields.io/badge/QEMU-KVM-orange)
![Boot](https://img.shields.io/badge/Boot-GRUB%20%C2%B7%20systemd-informational)
![IPMI](https://img.shields.io/badge/Out--of--Band-IPMI%20%C2%B7%20SoL-005073)

## How it's built

`setup.sh` fetches and preps a Debian image (root login + serial console). `boot.sh` boots it headless with the serial console captured to a file — that file is the SoL view. `oob-lab.sh` breaks and fixes the boot by editing the disk offline with `qemu-nbd`, which is the model for repairing a dead box from a rescue environment.

Boot sequence to keep in mind: `POST -> BIOS -> GRUB -> kernel -> initramfs -> systemd -> targets`. Each lab fails at a different stage.

## Labs

**Broken GRUB (GRUB stage).** The kernel image is missing, so GRUB can't load it:

```
Loading Linux 6.1.0-58-cloud-amd64 ...
error: file `/boot/vmlinuz-6.1.0-58-cloud-amd64' not found.
error: you need to load the kernel first.
```

Seen over the serial console; fixed by restoring the kernel / reinstalling GRUB.

**Bad fstab (systemd stage).** A required mount for a device that doesn't exist, with no `nofail`, hangs the boot ~90s and then drops to emergency mode:

```
Timed out waiting for device dev-sdb1.device - /dev/sdb1.
Dependency failed for /data.
You are in emergency mode. ... Give root password for maintenance:
```

Fixed by removing the entry (and adding `nofail` so one missing disk can't hang a boot again).

Full walkthrough: [PROJECT3_RUNBOOK.md](PROJECT3_RUNBOOK.md).

## IPMI reference

In a data center the BMC (iDRAC/iLO) does this out-of-band, independent of the OS and of main power:

```bash
ipmitool -I lanplus -H <bmc> -U <u> -P <p> chassis status      # power state
ipmitool ... chassis power on|off|cycle|reset                  # OS-independent power
ipmitool ... sol activate                                      # serial console
ipmitool ... chassis bootdev pxe options=persistent            # netboot a rescue image
ipmitool ... sel list ; ipmitool ... sdr list                 # event log ; sensors
```

In this lab the QEMU serial console stands in for `sol activate`.

## Running it

```bash
./setup.sh
./boot.sh ; tail -F console.log
./oob-lab.sh break-grub   # then reboot and diagnose over serial
./oob-lab.sh fix-grub
```

---
Salim Aden — Columbus, OH — salimk44d@gmail.com — [linkedin.com/in/salim-aden-10293639a](https://www.linkedin.com/in/salim-aden-10293639a)
