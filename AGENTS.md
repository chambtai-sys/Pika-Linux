# AGENTS.md — instructions for AI agents working on Pika Linux

Pika Linux is a from-scratch, tiny x86_64 Linux distro (v0.1.0 alpha):
custom Linux 6.12 LTS kernel with a tiny config, static BusyBox 1.36.1
userland, our own C init (`pika-init`, PID 1), initramfs rootfs,
`pika-pkg` package manager, `pika-install` installer, GRUB BIOS+UEFI ISO
(`pika-linux-0.1.0-x86_64.iso`), QEMU-verified.

## Build

Dependencies (Debian/Ubuntu):

```sh
sudo apt update
sudo apt install -y bc bison flex libelf-dev libdw-dev libssl-dev xorriso \
  grub-pc-bin grub-efi-amd64-bin mtools qemu-system-x86 cpio \
  build-essential curl xz-utils
```

Build everything:

```sh
./build.sh
```

The build downloads the pinned upstream kernel and BusyBox sources,
verifies their SHA256 checksums, compiles them, and assembles the
initramfs rootfs and the GRUB ISO. Do not bypass or weaken the checksum
verification, and do not unpin versions without updating the checksums.

## Test

Boot the ISO in QEMU and confirm it reaches a shell:

```sh
qemu-system-x86_64 -cdrom pika-linux-0.1.0-x86_64.iso -m 512M
```

Serial variant for scripted smoke tests / boot-log capture:

```sh
qemu-system-x86_64 -cdrom pika-linux-0.1.0-x86_64.iso -m 512M \
  -nographic -serial mon:stdio
```

Verify: kernel boots, `pika-init` runs as PID 1, hostname is `pika`,
login as `pika` or `root` works, DHCP networking comes up. Report only
what you actually observed in the boot log — never claim a boot succeeded
without log evidence.

## Hard rules

- **Never test the installer on host disks.** `pika-install` may only ever
  be run against a QEMU disk image file (or other throwaway image), never
  a real host block device. No exceptions, including in CI.
- **Real screenshots only.** Any screenshot committed to
  `docs/screenshots/` must be a real capture of the running system in
  QEMU. Never generate or commit concept/mock images as screenshots.
- **Keep the kernel config tiny.** All drivers are built in; there is no
  module loading. Every added kernel option needs a justification, and
  prefer removing options over adding them.
- **Path-agnostic tests.** Tests and scripts must not hardcode absolute
  paths from one machine (home directories, checkout locations). Resolve
  paths relative to the repo root or use temp directories.
- **Honest scope.** No Debian/Ubuntu/Arch base, no debootstrap — do not
  introduce them. Do not document or claim features that don't exist
  (no GUI, no Wi-Fi firmware, no systemd, unsigned releases). Mark
  anything unverified as unverified.
- **Licenses.** Our code is MIT; the kernel and BusyBox are GPL-2.0 and
  GRUB is GPL-3.0 (see `LICENSES.md`). Don't relicense upstream code or
  copy upstream code into our MIT-licensed sources.

## Docs

Keep `README.md`, `docs/architecture.md`, `docs/wiki/`, and
`CHANGELOG.md` consistent with each other and with reality when behavior
changes. Relative markdown links must point at files that exist.
