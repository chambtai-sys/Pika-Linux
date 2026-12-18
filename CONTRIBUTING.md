# Contributing to Pika Linux

Thanks for your interest! Pika Linux is a small, from-scratch distro:
a custom tiny Linux 6.12 LTS kernel, static BusyBox 1.36.1 userland, and
our own C init, rootfs, and `pika-pkg` package manager. Contributions
that keep it small, honest, and bootable are very welcome.

## Ground rules

- **From scratch means from scratch.** No Debian/Ubuntu/Arch base, no
  debootstrap, no pulling in another distro's rootfs or packages. Upstream
  kernel and BusyBox sources are downloaded pinned and SHA256-verified by
  the build scripts — keep it that way.
- **Keep the kernel config tiny.** Everything is built in; there is no
  module loading. Justify every new kernel option.
- **Never test the installer on host disks.** `pika-install` is tested on
  QEMU disk images only. This applies to your machine and to CI.
- **Real screenshots only.** Screenshots in docs must be real captures of
  the running system (e.g. QEMU), never concept/mock images presented as
  real.
- **Honest scope.** Don't document features that don't exist. If something
  is unverified, say so.

## Building and testing

On Debian/Ubuntu:

```sh
sudo apt update
sudo apt install -y bc bison flex libelf-dev libdw-dev libssl-dev xorriso \
  grub-pc-bin grub-efi-amd64-bin mtools qemu-system-x86 cpio \
  build-essential curl xz-utils

./build.sh
```

Boot the result in QEMU:

```sh
qemu-system-x86_64 -cdrom pika-linux-0.1.0-x86_64.iso -m 512M
```

Serial console variant (handy for capturing a boot log):

```sh
qemu-system-x86_64 -cdrom pika-linux-0.1.0-x86_64.iso -m 512M \
  -nographic -serial mon:stdio
```

A change is ready when:

1. `./build.sh` completes and produces the ISO.
2. The ISO boots in QEMU to a shell (log in as `pika` or `root`).
3. DHCP networking still comes up in QEMU.
4. If you touched the installer, you tested it **only** on a disk image.

CI runs the same build plus a QEMU smoke boot on every push and pull
request.

## Making changes

1. Fork the repo and create a branch for your change.
2. Keep changes focused — one fix or feature per pull request.
3. Update the docs (`README.md`, `docs/`) and `CHANGELOG.md` when behavior
   changes.
4. Open a pull request describing what you changed and how you tested it
   (QEMU boot result, boot log excerpt, or a real screenshot are ideal).

## Reporting bugs

Open a GitHub issue with:

- What you ran (QEMU command line, or hardware if you really booted it).
- What happened vs. what you expected.
- The serial boot log if you can capture one
  (`-nographic -serial mon:stdio`).

## License

By contributing, you agree that your contributions to Pika Linux's own
code are licensed under the MIT License (see [`LICENSE`](LICENSE)).
Upstream components (kernel, BusyBox, GRUB) remain under their own
licenses — see [`LICENSES.md`](LICENSES.md).
