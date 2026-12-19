# Pika Linux

```text
  /\_/\
 ( o.o )   P I K A   L I N U X
  > ^ <    a tiny Linux distro, built from scratch
```

**Pika Linux** is a from-scratch, tiny Linux distribution: a custom
Linux 6.12 LTS kernel, a static BusyBox 1.36.1 userland, and our own
C init (`pika-init`, PID 1), root filesystem, and package manager
(`pika-pkg`). No Debian, Ubuntu, or Arch underneath — the build scripts
download the pinned upstream kernel and BusyBox sources, verify their
SHA256 checksums, compile them, and assemble the rootfs and ISO.

Current release: **v0.1.1** (x86_64), ISO `pika-linux-0.1.1-x86_64.iso`,
bootable via GRUB on both BIOS and UEFI. It boots in QEMU to a shell
with DHCP networking.

> **Alpha status:** Pika Linux is not a daily driver yet. There is no
> GUI, no Wi-Fi firmware, and no systemd; kernel drivers are all built
> in (no loadable modules); releases are unsigned.

## Wiki pages

- [[Getting Started]] — download the ISO, run it in QEMU, or build it
  from scratch.
- [[FAQ]] — what "from scratch" means, what works, what doesn't, and
  licensing.

## Quick facts

| | |
| --- | --- |
| Version | 0.1.1 |
| Architecture | x86_64 |
| Kernel | Linux 6.12 LTS, tiny custom config, all built-in |
| Userland | BusyBox 1.36.1, static |
| Init | `pika-init` (our C init, PID 1) |
| Root filesystem | initramfs |
| Bootloader | GRUB (BIOS + UEFI) |
| Hostname / users | `pika` / `pika` and `root` |
| Networking | DHCP |
| Licenses | Our code MIT; kernel GPL-2.0; BusyBox GPL-2.0; GRUB GPL-3.0 |

## Safety note

`pika-install`, the installer, writes to a disk. **Only test it on a
disk image** (for example a QEMU disk image file) — never on a host
disk.
