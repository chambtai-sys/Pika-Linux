# Changelog

All notable changes to Pika Linux are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.1] - 2026-12-19

Boot-fix release: same distro as 0.1.0, with CI green again and the
boot path visible on serial from the first second.

### Fixed

- GRUB BIOS entries use `linux16`/`initrd16`: the `linux` loader
  failed to start the kernel under GRUB 2.14 on GitHub CI runners
  (menu counted down and returned without loading the kernel). EFI
  entries keep `linux`/`initrd`, selected via `$grub_platform`.
- GRUB serial terminal enabled (`serial --speed=115200`,
  `terminal_input/output serial console`); dropped
  `insmod all_video`, which left headless boots with no output.

### Changed

- Boot test (`scripts/qemu-test.py`): shell wait raised to 300s
  (`PIKA_BOOT_TIMEOUT` override; CI runners have no KVM) and prints
  the captured serial output tail on timeout for diagnosis.
- Release workflow is idempotent: if the tag's GitHub release already
  exists, assets are uploaded with `--clobber` instead of failing.
- CI and Release workflows pinned to `ubuntu-24.04`: kernels built with
  the Ubuntu 26.04 toolchain (`ubuntu-latest`) triple-fault instantly
  in QEMU with zero kernel output; the same source built on 24.04 boots
  to a shell. Proven by A/B in the new `boot-diagnose` workflow, which
  catches the actual boot error via GRUB stage markers, `earlyprintk`
  debug ISO, and QEMU guest-error logging. CI green 2026-12-19
  (run 50482407540, `PIKA_BOOT_TEST_OK`).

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

[0.1.1]: https://github.com/chambtai-sys/Pika-Linux/releases/tag/v0.1.1
[0.1.0]: https://github.com/chambtai-sys/Pika-Linux/releases/tag/v0.1.0
