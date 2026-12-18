# Pika Linux architecture

Pika Linux v0.1.0 is a tiny, from-scratch x86_64 distro: custom
Linux 6.12 LTS kernel, static BusyBox 1.36.1 userland, our own C init
(`pika-init`), initramfs rootfs, `pika-pkg` package manager, and a
GRUB BIOS+UEFI ISO (`pika-linux-0.1.0-x86_64.iso`). There is no
Debian/Ubuntu/Arch base and no debootstrap; the build scripts download
the pinned upstream kernel and BusyBox sources, verify their SHA256
checksums, compile them, and assemble the rootfs and ISO.

## Boot flow

```text
GRUB (BIOS or UEFI, from the ISO)
  |
  v
Linux 6.12 LTS kernel (tiny custom config, all drivers built in,
  |                     no loadable modules)
  v
initramfs unpacked as the root filesystem
  |
  v
pika-init (our C init, PID 1)
  |
  v
rcS startup scripts (mount pseudo-filesystems, set hostname `pika`,
  |                  bring up networking via DHCP, ...)
  v
login / shell (BusyBox 1.36.1, static) as user `pika` or `root`
```

Step by step:

1. **GRUB** loads from the ISO (BIOS or UEFI) and boots the kernel with
   the initramfs as its initial ramdisk.
2. **Kernel** — Linux 6.12 LTS with our tiny configuration. Everything
   needed is built in; there is no module loading, so the kernel either
   has a driver compiled in or it doesn't have it at all.
3. **Initramfs rootfs** — the kernel unpacks the initramfs and uses it
   as the root filesystem. In v0.1.0 the system runs from this
   initramfs; there is no separate on-disk root filesystem in the live
   ISO.
4. **`pika-init` (PID 1)** — our own small C init program takes over as
   PID 1. There is no systemd.
5. **`rcS` startup** — early startup scripts mount the usual
   pseudo-filesystems, set the hostname to `pika`, and bring up
   networking via DHCP (wired / QEMU virtual NIC; no Wi-Fi firmware).
6. **Shell** — a login/shell from static BusyBox 1.36.1, as user `pika`
   or `root`. From here, `pika-pkg` manages (example) packages and
   `pika-install` can install to a disk — **disk image only** in
   v0.1.0 testing.

## Rootfs layout

The initramfs root filesystem is assembled from the static BusyBox
binary, our compiled tools, and our rootfs overlay. In outline:

```text
/
|-- init                  -> pika-init entry point (PID 1)
|-- bin/                  BusyBox applets (shell + core utilities)
|-- sbin/                 system utilities (BusyBox applets)
|-- usr/
|   `-- bin/              Pika tools: pika-pkg, pika-install, ...
|-- etc/
|   |-- os-release        identifies the system as Pika Linux
|   |-- hostname          "pika"
|   |-- passwd / group    users `pika` and `root`
|   `-- init.d/
|       `-- rcS           early startup (mounts, DHCP, ...)
|-- proc/                 procfs mount point
|-- sys/                  sysfs mount point
|-- dev/                  device nodes / devtmpfs mount point
`-- tmp/                  temporary files
```

Exact contents may grow between releases; the invariants for v0.1.0
are: initramfs root, `pika-init` as PID 1, BusyBox userland, hostname
`pika`, users `pika` and `root`, DHCP networking.

## Build stages

`./build.sh` runs the whole pipeline on a Debian/Ubuntu host (see the
README for the dependency list). The stages are:

1. **Fetch** — download the pinned upstream sources: Linux 6.12 LTS
   and BusyBox 1.36.1. Downloads are cached (locally and in CI) so
   rebuilds don't refetch unchanged tarballs.
2. **Verify** — check each tarball against its pinned SHA256 checksum.
   A mismatch stops the build.
3. **Kernel** — compile the kernel with our tiny custom configuration
   (all built-in, no modules).
4. **BusyBox** — compile BusyBox 1.36.1 as a static binary.
5. **Our code** — compile `pika-init` and the other Pika tools
   (`pika-pkg`, `pika-install`).
6. **Rootfs** — assemble the initramfs: BusyBox, our tools, and the
   rootfs overlay (etc/, init scripts, user setup), packed as a cpio
   archive.
7. **ISO** — package kernel + initramfs with GRUB into a single
   bootable ISO for BIOS and UEFI:
   `pika-linux-0.1.0-x86_64.iso`.

CI runs the same build on every push/PR, then smoke-boots the ISO in
QEMU over the serial console and checks that it reaches a shell prompt
with the Pika `os-release` identity. Tagging `v*` runs the release
workflow, which builds the ISO, generates its SHA256 checksum, and
publishes a GitHub release. Releases are unsigned in v0.1.0.

## Design constraints (v0.1.0)

- **Tiny and built-in:** small kernel config, no loadable modules, one
  static BusyBox binary for the userland.
- **No base distro:** no Debian/Ubuntu/Arch packages or rootfs, no
  debootstrap — upstream sources in, our assembly out.
- **Honest limits:** no GUI, no Wi-Fi firmware, no systemd, x86_64
  only, unsigned releases, not a daily driver yet. The installer is
  tested on disk images only, never host disks.
