#!/usr/bin/env bash
# setup.sh — fetch a Debian cloud image and prep it as a headless "server":
# root login + serial console (so it can be driven entirely over SoL).
set -euo pipefail
cd "$(dirname "$0")"
IMG_URL="https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-genericcloud-amd64.qcow2"

command -v qemu-img >/dev/null || { echo "need qemu-utils + qemu-system-x86"; exit 1; }
[ -f base.qcow2 ] || { echo "downloading base image..."; curl -sSL -o base.qcow2 "$IMG_URL"; }

echo "creating overlay working disk (base stays clean for resets)..."
rm -f server.qcow2
qemu-img create -f qcow2 -b base.qcow2 -F qcow2 server.qcow2 >/dev/null

echo "prepping image offline via nbd..."
sudo modprobe nbd max_part=8
sudo qemu-nbd --disconnect /dev/nbd0 >/dev/null 2>&1 || true
sudo qemu-nbd --connect=/dev/nbd0 server.qcow2
sudo udevadm settle
sudo mkdir -p /mnt/oob
sudo mount /dev/nbd0p1 /mnt/oob
echo 'root:root' | sudo chroot /mnt/oob chpasswd
sudo ln -sf /lib/systemd/system/serial-getty@.service \
            /mnt/oob/etc/systemd/system/getty.target.wants/serial-getty@ttyS0.service
sudo umount /mnt/oob
sudo qemu-nbd --disconnect /dev/nbd0
echo "ready. boot with ./boot.sh (login root/root on the serial console)"
