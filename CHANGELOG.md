# Changelog

All notable changes to Pika Linux are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - 2026-12-18

First public release. A from-scratch, tiny x86_64 Linux distro that boots
in QEMU to a shell with DHCP networking. Alpha quality — not a daily
driver yet.

### Added

- Custom Linux **6.12 LTS** kernel with a tiny configuration; all drivers
  built in, no loadable modules.
- Static **BusyBox 1.36.1** userland (shell and core utilities).
- `pika-init`: our own C init running as PID 1.
- Initramfs root filesystem assembled from our own rootfs overlay;
  hostname `pika`, users `pika` and `root`.
- `pika-pkg`: tiny package manager, shipped with example packages.
- DHCP networking on boot.
- `pika-install` installer — **for testing on a disk image only**.
- Bootable GRUB ISO for **BIOS and UEFI**:
  `pika-linux-0.1.0-x86_64.iso`.
- Build pipeline (`./build.sh`) that downloads the pinned upstream kernel
  and BusyBox sources, verifies their SHA256 checksums, compiles them,
  and assembles the rootfs and ISO. No Debian/Ubuntu/Arch base, no
  debootstrap.
- CI workflow that builds the ISO and smoke-boots it in QEMU.

### Known limitations

- x86_64 only (no ARM64 build yet).
- No GUI, no Wi-Fi firmware, no systemd.
- No loadable kernel modules — everything is built in.
- Releases are unsigned.
- Not a daily driver yet; run it in QEMU or on throwaway hardware.

[0.1.0]: https://github.com/chambtai-sys/Pika-Linux/releases/tag/v0.1.0
