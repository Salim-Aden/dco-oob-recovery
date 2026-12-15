#!/usr/bin/env bash
# oob-lab.sh — break/fix a VM's boot, offline, via qemu-nbd (models OOB rescue repair).
# Actions: break-grub | fix-grub | break-fstab | fix-fstab
# The VM is booted separately with its serial console captured (the SoL view).
set -euo pipefail
NBD=/dev/nbd0; IMG=server.qcow2; MP=/mnt/oob

conn(){ sudo qemu-nbd --disconnect "$NBD" >/dev/null 2>&1 || true
        sudo modprobe nbd >/dev/null 2>&1 || true
        sudo qemu-nbd --connect="$NBD" "$IMG"; sudo udevadm settle
        sudo mkdir -p "$MP"; sudo mount "${NBD}p1" "$MP"; }
disc(){ sudo umount "$MP" 2>/dev/null || true; sudo qemu-nbd --disconnect "$NBD" >/dev/null 2>&1 || true; }

case "${1:-}" in
  break-grub)  conn; sudo bash -c "cd $MP/boot && for k in vmlinuz-*; do [ -e \"\$k\" ] && mv \"\$k\" \"\$k.broken\"; done"; disc
               echo "BUG: kernel image renamed — GRUB cannot find the kernel to load";;
  fix-grub)    conn; sudo bash -c "cd $MP/boot && for k in vmlinuz-*.broken; do [ -e \"\$k\" ] && mv \"\$k\" \"\${k%.broken}\"; done"; disc
               echo "FIX: kernel image restored";;
  break-fstab) conn; echo '/dev/sdb1 /data ext4 defaults 0 2' | sudo tee -a "$MP/etc/fstab" >/dev/null; disc
               echo "BUG: bogus required mount (/dev/sdb1) added to fstab — no such device";;
  fix-fstab)   conn; sudo sed -i '\#/dev/sdb1 /data#d' "$MP/etc/fstab"; disc
               echo "FIX: bad fstab line removed";;
  *) echo "usage: $0 {break-grub|fix-grub|break-fstab|fix-fstab}";;
esac
