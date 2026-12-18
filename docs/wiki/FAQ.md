# FAQ

## What is Pika Linux?

A from-scratch, tiny Linux distribution (v0.1.0, x86_64): a custom
Linux 6.12 LTS kernel with a tiny configuration, a static
BusyBox 1.36.1 userland, our own C init (`pika-init`, PID 1), an
initramfs root filesystem, a tiny package manager (`pika-pkg`, with
example packages), DHCP networking, and a GRUB BIOS+UEFI ISO
(`pika-linux-0.1.0-x86_64.iso`). It is QEMU-verified: it boots in QEMU
to a shell.

## What does "from scratch" mean here? Did you write a kernel?

No — we did not write a kernel from zero, and we don't claim to have.
"From scratch" describes the distro assembly: there is **no
Debian/Ubuntu/Arch base** and **no debootstrap**. Our build scripts
download the pinned upstream Linux kernel and BusyBox sources, verify
their SHA256 checksums, compile them, and assemble the rootfs and ISO
ourselves. The init system, rootfs layout, package manager, installer,
and build pipeline are our own code. The kernel, BusyBox, and GRUB are
upstream open-source projects used under their own licenses.

## Is it a daily driver?

No. v0.1.0 is an alpha for learning and experimentation. Run it in
QEMU, or on throwaway hardware only.

## What doesn't it have?

- No GUI.
- No Wi-Fi firmware (wired / QEMU virtual networking via DHCP works).
- No systemd — `pika-init` is the init system.
- No loadable kernel modules — all drivers are built into the kernel.
- No signed releases — v0.1.0 is unsigned; verify the published SHA256
  checksum.
- x86_64 only — no ARM64 build yet (it's on the roadmap).

## How do I run it?

Download `pika-linux-0.1.0-x86_64.iso` from GitHub Releases and boot
it in QEMU:

```sh
qemu-system-x86_64 -cdrom pika-linux-0.1.0-x86_64.iso -m 512M
```

Serial console variant:

```sh
qemu-system-x86_64 -cdrom pika-linux-0.1.0-x86_64.iso -m 512M \
  -nographic -serial mon:stdio
```

Log in as `pika` or `root`. See [[Getting Started]] for building from
scratch.

## How do I install packages?

With `pika-pkg`, our tiny package manager. v0.1.0 ships example
packages (`hello-pika`, `pika-motd`, `pika-tools`) so you can see how
packaging works: `pika-pkg search` lists available packages,
`pika-pkg install <name>` installs one, `pika-pkg list` shows what's
installed, `pika-pkg info <name>` shows its manifest, and
`pika-pkg remove <name>` removes it. A larger package set is on the
roadmap.

## Can I install it to disk?

`pika-install` exists, but in v0.1.0 you should **only test it on a
disk image** (for example a QEMU disk image file). Never point it at
a host disk — there is no undo.

## What are the licenses?

- Our code (init, rootfs overlay, `pika-pkg`, installer, build
  scripts, docs): **MIT**.
- Linux kernel: **GPL-2.0**.
- BusyBox: **GPL-2.0**.
- GRUB: **GPL-3.0**.

The repository's `LICENSES.md` has the full breakdown and where to get
the corresponding upstream sources.

## What's on the roadmap?

Under consideration, in no promised order: loadable kernel modules,
more `pika-pkg` packages beyond the examples, signed releases, an
ARM64 build, and possibly a GUI (exploratory).

Back to [[Home]].
