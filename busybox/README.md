# Pika Linux BusyBox configuration

`configure.sh` is the source of truth for the BusyBox build. There is
no checked-in `.config` fragment: the script runs `make defconfig` in
the unpacked BusyBox tree (pinned version in
[`../versions.env`](../versions.env), currently 1.36.1), applies
Pika's enables/disables via BusyBox's own `scripts/config`, and
resolves with `make oldconfig`.

```sh
busybox/configure.sh /path/to/busybox-1.36.1
make -C /path/to/busybox-1.36.1 -j"$(nproc)"
make -C /path/to/busybox-1.36.1 install   # CONFIG_PREFIX defaults to ./_install
```

`build.sh` calls the script this way; it can override the install
prefix with `make install CONFIG_PREFIX=/path/to/rootfs`. The script
is idempotent (always restarts from defconfig) and fails if
`CONFIG_STATIC=y` doesn't survive `oldconfig`.

## Choices

- **Static, single binary** (`CONFIG_STATIC=y`, `STATIC_LIBGCC=y`):
  the initramfs ships no libc. Applets are symlinks to the one
  binary; `busybox --install -s` also works.
- **ash as `/bin/sh`** (bash-compat, job control, tab completion,
  history), hush off. No standalone-shell/prefer-applets tricks —
  PATH lookup behaves normally.
- **Lean but usable**: full coreutils-ish set, `vi`, `awk`, `sed`,
  `grep`, `find`, `xargs`, `tar`/`gzip`/`bzip2`/`xz`/`cpio`/`unzip`
  (xz for the kernel tarball, cpio for initramfs work), `ps`/`top`/
  `free`/`dmesg`, `lspci`/`lsusb`/`lsblk`/`blkid`, `mount` with loop
  and LABEL=/UUID= support, `fdisk`, `mkfs.vfat`, `mkswap`, `mdev`.
- **Networking is client-only**: `udhcpc`, `ip`, `ifconfig`, `route`,
  `ping`/`ping6`, `wget`, `nc` (no server mode), `nslookup`,
  `traceroute`, `ifupdown`, NTP client. No httpd/ftpd/telnetd/
  dhcpd/dnsd/inetd or other daemons; syslogd/klogd/crond are the
  only background services, plus `acpid` for the power button.
- **No module tools** (`modprobe`/`insmod`/`lsmod`/... off): the
  kernel is built with `CONFIG_MODULES=n`.
- **Login/accounts included** (`getty`, `login`, `su`, `passwd`,
  `adduser`, shadow passwords, no PAM) so the installed system can
  have real users. BusyBox `init` is built only as a fallback —
  PID 1 is pika-init. Note: `halt`/`poweroff`/`reboot` signal PID 1
  (SIGUSR1/SIGUSR2/SIGINT) unless given `-f`, so pika-init must
  handle those signals.
- **No setuid applets** (`FEATURE_SUID` off): the live system runs
  as root.

## Known gaps the installer/rootfs must cover

- **No `mkfs.ext4`.** BusyBox only provides `mkfs_ext2`. Shipping an
  ext4 installer target means shipping e2fsprogs (`mke2fs`,
  `fsck.ext4`, `tune2fs`) alongside BusyBox, statically built, or
  accepting ext2. BusyBox `fsck` is just a frontend that execs
  `fsck.<type>` helpers, so those helpers must exist too.
- **No `sfdisk`/`sgdisk`/`parted`.** BusyBox `fdisk` is the only
  partitioner. The script enables `FEATURE_FDISK_GPT` if the symbol
  exists in 1.36.1, but GPT support in BusyBox fdisk must be
  verified in QEMU before the UEFI installer relies on it;
  otherwise ship util-linux `sfdisk` or gptfdisk.
- **`udhcpc` needs its script.** The config points at
  `/usr/share/udhcpc/default.script`; the rootfs must ship that
  script or DHCP leases won't configure the interface.
- **`wget` HTTPS is best-effort.** It uses BusyBox's internal TLS
  (`ssl_client`), not OpenSSL. Plain HTTP always works; verify
  downloads with `sha256sum` (included) and treat HTTPS as
  unverified until tested in QEMU.
- **`mdev` vs devtmpfs.** The kernel automounts devtmpfs, so `/dev`
  is already populated. `mdev` is included for hotplug/modalias use
  if pika-init wants it; running `mdev -s` over devtmpfs can apply
  `/etc/mdev.conf` permissions on top — check before doing both.

## Customizing

Edit the enable/disable lists in `configure.sh` (one applet or
`FEATURE_*` symbol per line, grouped by purpose) and re-run it.
Symbols that don't exist in the pinned BusyBox version are dropped
silently by `oldconfig`, so after adding one, grep the resulting
`.config` to confirm it stuck. When bumping BusyBox in
`versions.env`, re-check the script's symbol names against the new
release's `Config.in` files.
