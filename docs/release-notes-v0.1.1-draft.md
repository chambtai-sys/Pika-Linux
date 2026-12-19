## Pika Linux v0.1.1 🐱

A boot-fix release. Same tiny from-scratch distro as v0.1.0 — custom
Linux 6.12.122 kernel, static BusyBox 1.36.1, `pika-init` as PID 1,
`pika-pkg`, DHCP networking — with CI green again and the boot path visible on the serial console
from the first second.

### Fixed

- **GRUB BIOS boot on GRUB 2.14:** the `linux` loader failed to start
  the kernel on GitHub's CI runners (GRUB 2.14) — the menu counted
  down and returned to the menu without ever loading the kernel. BIOS
  entries now use the classic `linux16`/`initrd16` loader; EFI entries
  keep using `linux`/`initrd` (selected via `$grub_platform`).
- **GRUB serial terminal:** GRUB now outputs to the serial console
  (`serial --speed=115200`, `terminal_input/output serial console`)
  and `insmod all_video` was dropped, so headless/serial boots show
  the menu and any boot errors instead of silence.

### Improved

- **Boot-test diagnostics:** `scripts/qemu-test.py` waits up to 300s
  for the shell (configurable via `PIKA_BOOT_TIMEOUT`; CI runners have
  no KVM, so emulated boot is slow) and, on timeout, prints the
  captured serial output tail so failures show exactly where boot
  stalled.
- **Idempotent release workflow:** tagging a version whose GitHub
  release already exists now uploads the ISO + checksums to that
  release (`gh release upload --clobber`) instead of failing.

### Run it

> **Alpha, unsigned, not a daily driver yet.** No GUI, no Wi-Fi
> firmware, no systemd, no loadable kernel modules. Verify the SHA256
> checksum and run it in QEMU:
>
> ```sh
> qemu-system-x86_64 -cdrom pika-linux-0.1.1-x86_64.iso -m 512M
> ```
>
> `pika-install` must only be tested on a disk image, never on a host
> disk. Full disk install is not yet verified (installer dry-run only).

Licenses: our code MIT; kernel and BusyBox GPL-2.0; GRUB GPL-3.0
(see LICENSES.md).

### CI root cause found 🎯

The real culprit behind the CI boot failures: GitHub's `ubuntu-latest`
moved to Ubuntu 26.04, and kernels built with its toolchain
triple-fault instantly in QEMU (zero kernel output, reboot loop).
The same source built on Ubuntu 24.04 boots to a shell. A new
`boot-diagnose` workflow caught the actual error (GRUB stage markers,
`earlyprintk`, QEMU `-no-reboot` guest-error log, A/B matrix), and CI
+ Release are now pinned to `ubuntu-24.04`. CI is green:
`PIKA_BOOT_TEST_OK` ✅
