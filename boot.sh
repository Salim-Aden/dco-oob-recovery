#!/usr/bin/env bash
# boot.sh — boot the lab VM headless. The serial console is the SoL view,
# captured to console.log (watch it with: tail -F console.log).
cd "$(dirname "$0")"
sudo pkill -9 qemu 2>/dev/null || true
sudo rm -f console.log
sudo setsid bash -c "exec qemu-system-x86_64 -enable-kvm -m 1024 -smp 1 \
  -drive file=$PWD/server.qcow2,format=qcow2,if=virtio \
  -display none -serial file:$PWD/console.log -net none" </dev/null >/dev/null 2>/dev/null &
echo "VM booting (headless)."
echo "  watch serial console (SoL):  tail -F console.log"
echo "  stop the VM:                 sudo pkill -9 qemu"
