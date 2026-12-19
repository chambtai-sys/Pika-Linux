<div align="center">

```text
  /\_/\
 ( o.o )   P I K A   L I N U X
  > ^ <    a tiny Linux distro, built from scratch
```

# Pika Linux

**A from-scratch, tiny Linux distribution** — custom Linux 6.12 LTS kernel,
static BusyBox 1.36.1 userland, and our own C init, root filesystem, and
package manager. No Debian, Ubuntu, or Arch underneath.

[![CI](https://github.com/chambtai-sys/Pika-Linux/actions/workflows/ci.yml/badge.svg)](https://github.com/chambtai-sys/Pika-Linux/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Arch: x86_64](https://img.shields.io/badge/arch-x86__64-lightgrey.svg)](#download)
[![Version: 0.1.1](https://img.shields.io/badge/version-0.1.1-orange.svg)](CHANGELOG.md)

</div>

> **Status: v0.1.1 alpha.** Pika Linux boots in QEMU to a shell with DHCP
> networking. It is a learning / hobby distro and **not a daily driver yet**:
> no GUI, no Wi-Fi firmware, no systemd, no loadable kernel modules
> (everything is built in), and releases are **unsigned**.

## Trailer

[![Watch the trailer](docs/trailer-poster.jpg)](docs/trailer.mp4)

*Click the poster to watch — 50 seconds — from triple fault to CI green.*

## What it is

- **Kernel:** Linux **6.12 LTS**, with a custom, deliberately tiny
  configuration. All drivers are built in — there is no module loading.
- **Userland:** **BusyBox 1.36.1**, statically linked, providing the shell
  and core utilities.
- **Init:** `pika-init`, our own small C program running as PID 1.
- **Root filesystem:** an **initramfs** assembled by our build scripts,
  with our own rootfs overlay (hostname `pika`, users `pika` and `root`).
- **Package manager:** `pika-pkg`, a tiny package manager with example
  packages.
- **Networking:** DHCP on boot (wired / QEMU virtual NIC).
- **Installer:** `pika-install` — ⚠️ **test on a disk image only**, never
  on a host disk you care about (see [Installer](#installer)).
- **Boot:** GRUB, both **BIOS and UEFI**, from a single ISO:
  `pika-linux-0.1.1-x86_64.iso` (x86_64 only for now).

### Honest scope: what "from scratch" means here

> [!IMPORTANT]
> Pika Linux has **no Debian/Ubuntu/Arch base** and does **not** use
> `debootstrap` or any other distro's packages or rootfs. Our build scripts
> download the **pinned upstream** Linux kernel and BusyBox sources, verify
> their **SHA256** checksums, compile them, and assemble the rootfs and ISO
> ourselves. The init system, rootfs layout, package manager, installer, and
> build pipeline are our own code.
>
> What we did *not* write: the Linux kernel, BusyBox, and GRUB — those are
> upstream open-source projects, used under their own licenses (see
> [Licenses](#licenses)). "From scratch" describes the distro assembly, not
> a claim to have written a kernel from zero.

## Screenshot

Real QEMU boot capture (not a concept image):

![Pika Linux booting in QEMU](docs/screenshots/qemu-boot.png)

## Boot log

A captured boot log is kept at [`docs/boot-log.txt`](docs/boot-log.txt).
Excerpt placeholder — the coordinator replaces this with the real captured
excerpt before release; see the full log in that file:

```text
<!-- placeholder: real boot log excerpt goes here, from docs/boot-log.txt -->
```

## Download

Grab the ISO from
[GitHub Releases](https://github.com/chambtai-sys/Pika-Linux/releases):

```text
pika-linux-0.1.1-x86_64.iso
```

Releases are **unsigned** in v0.1.1 — verify the published SHA256 checksum
against your download before booting it, and only run it in a VM or on
hardware you can afford to wipe.

## Run in QEMU

Graphical window:

```sh
qemu-system-x86_64 -cdrom pika-linux-0.1.1-x86_64.iso -m 512M
```

Serial console variant (useful for logging / headless testing):

```sh
qemu-system-x86_64 -cdrom pika-linux-0.1.1-x86_64.iso -m 512M \
  -nographic -serial mon:stdio
```

Log in as user `pika` or as `root`. The hostname is `pika`.

## Build from scratch

On Debian/Ubuntu, install the build dependencies:

```sh
sudo apt update
sudo apt install -y bc bison flex libelf-dev libdw-dev libssl-dev xorriso \
  grub-pc-bin grub-efi-amd64-bin mtools qemu-system-x86 cpio \
  build-essential curl xz-utils
```

Then build:

```sh
git clone https://github.com/chambtai-sys/Pika-Linux.git
cd Pika-Linux
./build.sh
```

`./build.sh` runs the full pipeline and leaves the ISO at
`build/pika-linux-0.1.1-x86_64.iso`. In outline, the stages are:

1. **Fetch** — download the pinned upstream Linux 6.12 LTS and
   BusyBox 1.36.1 sources.
2. **Verify** — check the downloaded sources against their pinned SHA256
   checksums; the build stops if they don't match.
3. **Kernel** — compile the kernel with our tiny custom configuration
   (all built-in, no modules).
4. **BusyBox** — compile BusyBox 1.36.1 as a static binary.
5. **Our code** — compile `pika-init` (PID 1) and the other Pika tools.
6. **Rootfs** — assemble the initramfs root filesystem from BusyBox, our
   tools, and the rootfs overlay.
7. **ISO** — package kernel + initramfs into a bootable GRUB ISO
   (BIOS + UEFI): `pika-linux-0.1.1-x86_64.iso`.

See [`docs/architecture.md`](docs/architecture.md) for the boot flow,
rootfs layout, and build stages in more detail.

## Architecture

```text
+--------------------------------------------------------------+
|  pika-linux-0.1.1-x86_64.iso  (GRUB, BIOS + UEFI)           |
|                                                              |
|   GRUB  -->  Linux 6.12 LTS kernel (tiny config, built-in)   |
|                    |                                         |
|                    v                                         |
|              initramfs rootfs                                |
|                    |                                         |
|                    v                                         |
|              pika-init (PID 1, our C init)                   |
|                    |                                         |
|                    v                                         |
|              rcS startup (mounts, DHCP networking, ...)      |
|                    |                                         |
|                    v                                         |
|              shell (BusyBox 1.36.1, static)                  |
|                +-- pika-pkg   (tiny package manager)         |
|                +-- pika-install (installer, disk image only) |
+--------------------------------------------------------------+
```

## pika-pkg

`pika-pkg` is our tiny package manager, shipped with example packages
(`hello-pika`, `pika-motd`, `pika-tools`) so you can see how packaging
works end to end:

```sh
pika-pkg search            # list packages available in the repo
pika-pkg install hello-pika
pika-pkg list              # list installed packages
pika-pkg info hello-pika   # show an installed package's manifest
pika-pkg remove hello-pika
```

Packages are `<name>-<version>.tar.gz` files containing a `manifest`
and a `payload/` tree mirroring `/`; a `.sha256` sidecar, when present,
is verified before install.

> Note: v0.1.1 ships example packages only. A larger package set is on the
> [roadmap](#roadmap).

## Installer

> [!WARNING]
> `pika-install` writes to a disk. In v0.1.1, **only test it on a disk
> image** (for example a QEMU disk image file) — never point it at a host
> disk, and never run it on a machine whose data you care about. There is
> no undo.

Example shape — attach a throwaway disk image in QEMU and run the
installer from the live ISO:

```sh
qemu-img create -f qcow2 pika-test.img 2G
qemu-system-x86_64 -cdrom pika-linux-0.1.1-x86_64.iso -m 512M \
  -drive file=pika-test.img,format=qcow2
# inside Pika Linux (target disk must be given explicitly;
# --dry-run prints the plan and touches nothing):
pika-install --dry-run /dev/sda
pika-install /dev/sda
```

## Roadmap

Ideas under consideration — none of these are in v0.1.1, and order/timing
may change:

- [ ] Loadable kernel modules (today everything is built in)
- [ ] More packages for `pika-pkg`, beyond the examples
- [ ] Signed releases (v0.1.1 is unsigned)
- [ ] ARM64 build (v0.1.1 is x86_64 only)
- [ ] A GUI? (exploratory — no promises)

## Licenses

- **Our code** (init, rootfs overlay, `pika-pkg`, installer, build scripts,
  docs): **MIT** — see [`LICENSE`](LICENSE).
- **Linux kernel:** GPL-2.0.
- **BusyBox:** GPL-2.0.
- **GRUB:** GPL-3.0.

See [`LICENSES.md`](LICENSES.md) for the full breakdown and where to get
the corresponding upstream sources.

## Contributing

Contributions are welcome — see [`CONTRIBUTING.md`](CONTRIBUTING.md).
Please also read [`AGENTS.md`](AGENTS.md) if you're an AI agent working in
this repo, and [`SECURITY.md`](SECURITY.md) for the security status of
this alpha.

## Documentation

- [Architecture](docs/architecture.md)
- [Wiki: Home](docs/wiki/Home.md) ·
  [Getting Started](docs/wiki/Getting-Started.md) ·
  [FAQ](docs/wiki/FAQ.md)
- [Changelog](CHANGELOG.md)
