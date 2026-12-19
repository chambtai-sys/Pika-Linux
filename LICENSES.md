# Licenses

Pika Linux is assembled from our own code plus upstream open-source
components. Each part keeps its own license — the MIT license in
[`LICENSE`](LICENSE) covers **only our code**, not the whole ISO.

## Our code — MIT

The following are original Pika Linux work, licensed under the MIT License
(see [`LICENSE`](LICENSE), Copyright (c) 2026 Perseu):

- `pika-init` (the PID 1 init system)
- The rootfs overlay (configuration, startup scripts, user setup)
- `pika-pkg` (the package manager) and its example packages
- `pika-install` (the installer)
- The build scripts and kernel configuration
- The documentation in this repository

## Upstream components

These are **not** our code and are **not** covered by the MIT license.
They are downloaded from upstream at build time (pinned versions, SHA256
verified) and included in built images under their own licenses.

| Component | Version in v0.1.1 | License | Upstream source |
| --- | --- | --- | --- |
| Linux kernel | 6.12 LTS | GPL-2.0 (GPL-2.0-only, with the Linux syscall exception) | <https://kernel.org> — release tarballs at <https://cdn.kernel.org/pub/linux/kernel/> |
| BusyBox | 1.36.1 | GPL-2.0 | <https://busybox.net> — sources at <https://busybox.net/downloads/> |
| GRUB | (from the build host's packages) | GPL-3.0 | <https://www.gnu.org/software/grub/> |

Notes:

- **Linux kernel (GPL-2.0):** the kernel source corresponding to a Pika
  Linux build is the pinned upstream 6.12 LTS release tarball named in the
  build scripts, plus our kernel configuration file in this repository.
  The kernel's own `COPYING` file in that tarball is the authoritative
  license text.
- **BusyBox (GPL-2.0):** the corresponding source is the pinned upstream
  BusyBox 1.36.1 tarball named in the build scripts, plus our BusyBox
  configuration in this repository. BusyBox's `LICENSE` file in that
  tarball is the authoritative license text.
- **GRUB (GPL-3.0):** GRUB binaries in the ISO come from the build host's
  `grub-pc-bin` / `grub-efi-amd64-bin` packages. Corresponding source is
  available from the GNU GRUB project and from your distribution's source
  packages for the version used.

## Getting the sources

To get the exact sources a build used:

1. Look at the pinned versions and download URLs in the build scripts in
   this repository — those are the upstream tarballs the build fetched and
   SHA256-verified.
2. Our modifications are limited to configuration (kernel config, BusyBox
   config) and the rootfs overlay, all of which are in this repository.
3. If you received a Pika Linux ISO and cannot find the corresponding
   upstream sources, open an issue on this repository and we will point
   you to the exact pinned tarballs.
