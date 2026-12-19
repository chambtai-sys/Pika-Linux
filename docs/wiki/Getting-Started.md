# Getting Started

Pika Linux v0.1.1 is an alpha, x86_64-only distro that boots in QEMU to
a shell with DHCP networking. This page covers downloading the ISO,
running it, and building it from scratch.

## Download the ISO

Grab `pika-linux-0.1.1-x86_64.iso` from the project's GitHub Releases
page.

Releases are **unsigned** — verify the published SHA256 checksum
against your download before booting it, and only run it in a VM or on
hardware you can afford to wipe.

## Run it in QEMU

Graphical window:

```sh
qemu-system-x86_64 -cdrom pika-linux-0.1.1-x86_64.iso -m 512M
```

Serial console variant (useful for logging / headless testing):

```sh
qemu-system-x86_64 -cdrom pika-linux-0.1.1-x86_64.iso -m 512M \
  -nographic -serial mon:stdio
```

The ISO boots via GRUB on both BIOS and UEFI. Log in as user `pika`
or as `root`; the hostname is `pika`. Networking comes up via DHCP —
in QEMU that means the virtual NIC gets an address automatically.

## First steps inside Pika Linux

- The shell and core utilities come from static BusyBox 1.36.1.
- `pika-pkg` is the tiny package manager, shipped with example
  packages (`hello-pika`, `pika-motd`, `pika-tools`):

  ```sh
  pika-pkg search            # list available packages
  pika-pkg install hello-pika
  pika-pkg list              # list installed packages
  pika-pkg info hello-pika
  pika-pkg remove hello-pika
  ```

- There is no GUI and no systemd — this is a shell system for now.

## Installer (disk image only!)

> **Warning:** `pika-install` writes to a disk. In v0.1.1, **only test
> it on a disk image** — never point it at a host disk, and never run
> it on a machine whose data you care about. There is no undo.

Attach a throwaway disk image in QEMU and run the installer from the
live ISO:

```sh
qemu-img create -f qcow2 pika-test.img 2G
qemu-system-x86_64 -cdrom pika-linux-0.1.1-x86_64.iso -m 512M \
  -drive file=pika-test.img,format=qcow2
# inside Pika Linux (explicit target; --dry-run touches nothing):
pika-install --dry-run /dev/sda
pika-install /dev/sda
```

## Build from scratch

On Debian/Ubuntu, install the build dependencies:

```sh
sudo apt update
sudo apt install -y bc bison flex libelf-dev libdw-dev libssl-dev xorriso \
  grub-pc-bin grub-efi-amd64-bin mtools qemu-system-x86 cpio \
  build-essential curl xz-utils
```

Then clone the repository and build:

```sh
git clone https://github.com/chambtai-sys/Pika-Linux.git
cd Pika-Linux
./build.sh
```

`./build.sh` downloads the pinned upstream Linux 6.12 LTS and
BusyBox 1.36.1 sources, verifies their SHA256 checksums, compiles the
kernel (tiny custom config, all built-in) and static BusyBox, compiles
our own tools (`pika-init` and friends), assembles the initramfs
rootfs, and packages everything into the GRUB BIOS+UEFI ISO at
`build/pika-linux-0.1.1-x86_64.iso`. There is no Debian/Ubuntu/Arch base and
no debootstrap involved.

See [[FAQ]] for what works, what doesn't, and licensing, and
[[Home]] for the overview.
