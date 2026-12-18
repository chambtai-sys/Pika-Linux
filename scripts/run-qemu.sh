#!/bin/sh
# Run Pika Linux in QEMU. Usage: run-qemu.sh [--serial|--kernel] [extra qemu args]
set -eu
cd "$(dirname "$0")/.."
ISO="build/pika-linux-0.1.0-x86_64.iso"
mode="${1:-iso}"
case "$mode" in
  --serial)
    shift || true
    exec qemu-system-x86_64 -m 512M -cdrom "$ISO" -boot d \
      -serial mon:stdio -display none \
      -netdev user,id=net0 -device e1000,netdev=net0 "$@"
    ;;
  --kernel)
    shift || true
    exec qemu-system-x86_64 -m 512M -kernel build/vmlinuz \
      -initrd build/initramfs.cpio.gz \
      -append "console=ttyS0,115200 loglevel=7" \
      -serial mon:stdio -display none \
      -netdev user,id=net0 -device e1000,netdev=net0 "$@"
    ;;
  *)
    exec qemu-system-x86_64 -m 512M -cdrom "$ISO" -boot d \
      -netdev user,id=net0 -device e1000,netdev=net0 "$@"
    ;;
esac
