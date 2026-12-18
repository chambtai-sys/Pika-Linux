# Pika Linux kernel configuration

`pika.config` is a config **fragment**, not a full `.config`. It is
merged over a `tinyconfig` base at build time. The pinned kernel
version and tarball hash live in [`../versions.env`](../versions.env)
(currently Linux 6.12.122 LTS).

## Base config choice: `tinyconfig`, not `defconfig`

x86_64 `defconfig` is a general-purpose distro kernel: thousands of
modules, sound, Wi-Fi, media, debug facilities. Trimming it down to
what Pika needs would mean maintaining a long list of *disables*, and
every kernel bump would silently add new default-on drivers.

`make tinyconfig` (`allnoconfig` plus the upstream `tiny.config`
fragment) starts from almost nothing. Everything in the resulting
image is there because `pika.config` asked for it, which keeps the
bzImage small, compile time and RAM use low, and the config auditable
— matching the project rule that every kernel option needs a
justification.

The trade-off: dependency chains must be spelled out in the fragment.
If a symbol's dependencies are unmet, `olddefconfig` drops it
**silently**. That is why the fragment enables things like
`PARTITION_ADVANCED` (required by `EFI_PARTITION`), `HVC_DRIVER`
(virtio console), `NET_VENDOR_*` menus (NIC drivers), and
`POWER_SUPPLY` (ACPI battery), and why you should verify the merge
(below) after editing it.

## How to merge

From the unpacked kernel source tree:

```sh
make tinyconfig
scripts/kconfig/merge_config.sh -m .config /path/to/Pika-Linux/kernel/pika.config
make olddefconfig
make -j"$(nproc)" bzImage
```

`-m` tells `merge_config.sh` to only merge, not to run its own
`alldefconfig` pass; the explicit `make olddefconfig` afterwards
resolves dependencies and fills in defaults for everything the
fragment doesn't mention. `build.sh` does exactly this.

### Verifying the merge

`merge_config.sh` prints a warning for every fragment value that
doesn't survive into the final `.config`. Treat those warnings as
bugs in the fragment. Quick sanity check for the must-haves:

```sh
grep -E '^CONFIG_(64BIT|SMP|BLK_DEV_INITRD|RD_GZIP|DEVTMPFS|DEVTMPFS_MOUNT|EXT4_FS|VFAT_FS|SERIAL_8250_CONSOLE|FRAMEBUFFER_CONSOLE|DRM_SIMPLEDRM|VIRTIO_BLK|VIRTIO_NET|E1000|E1000E|SATA_AHCI|BLK_DEV_NVME|USB_XHCI_HCD|USB_STORAGE|USB_HID|INET|ACPI|PCI|EFI_STUB)=y' .config
grep '^CONFIG_LOCALVERSION=' .config   # expect "-pika"
grep -c '^CONFIG_.*=m' .config         # expect 0 — no modules
```

## What's enabled, by group

- **Core**: 64-bit, SMP capped at 8 CPUs, no modules
  (`CONFIG_MODULES` off — all drivers built in, no `/lib/modules`, no
  firmware loading), gzip kernel compression (fast rebuilds; switch
  the fragment to `CONFIG_KERNEL_XZ=y` for release ISOs if size
  matters more than build time), optimize-for-size, `LOCALVERSION=-pika`,
  default hostname `pika`, default init `/init`, fallback cmdline
  `console=ttyS0,115200 console=tty0` (bootloader/QEMU arguments are
  appended after it, so their `console=` wins as primary).
- **Userspace ABI**: ELF + `#!` scripts + binfmt_misc, futex, epoll,
  eventfd/timerfd/signalfd, AIO, inotify, SysV IPC, POSIX mqueues,
  seccomp, 32-bit compat (`IA32_EMULATION`), multiuser. Several of
  these are off in tinyconfig but assumed by real programs.
- **Namespaces/cgroups/BPF**: minimal core (UTS/IPC/PID/net/time
  namespaces, cgroup core + cpu/pids controllers, `bpf(2)` with JIT).
  No user namespaces, no memory cgroup, no perf/ftrace/kprobes.
- **Platform**: ACPI (button, battery), PCI + MSI + MMCONFIG, PCIe
  port bus and ACPI PCI hotplug, EFI stub + efivarfs, KVM guest
  paravirt clock, CMOS RTC, hardware RNG (virtio/Intel/AMD). No
  IOMMU, no cpufreq/cpu-idle drivers, no Xen/Hyper-V guest support.
- **Initramfs/root**: `BLK_DEV_INITRD` with **gzip only**
  (`CONFIG_RD_GZIP`) — the initramfs format and this must stay in
  sync. `INITRAMFS_SOURCE` is empty: the initramfs is external
  (GRUB `initrd` line / QEMU `-initrd`). devtmpfs with automount
  populates `/dev`, so no udev/mdev is needed for basic nodes.
  procfs, sysfs, tmpfs, swap.
- **Filesystems**: ext4 (installer target, also serves ext2), VFAT
  (EFI system partition) + exFAT, ISO9660/Joliet (install media),
  loop devices, GPT + MBR partition tables, and 9p/virtio for QEMU
  `-virtfs` host shares during development. No NFS/CIFS, FUSE,
  overlayfs, squashfs (the initramfs *is* the root), NTFS, quota, or
  dm-crypt/LUKS in v1.
- **Console/graphics**: 8250 serial console (QEMU `-nographic` test
  path), VGA text console, and a framebuffer console via
  **simpledrm** on the firmware framebuffer GRUB/EFI set up (sysfb),
  with efifb/vesafb as fallbacks and DRM bochs/virtio-gpu for QEMU
  `-vga std` / `-vga virtio`. fbdev emulation provides `/dev/fb0`.
  `FRAMEBUFFER_CONSOLE_DEFERRED_TAKEOVER` is explicitly off — with
  simpledrm as the only driver it can leave a blank screen until
  userspace touches the VT. No vendor GPU drivers (i915/amdgpu/
  nouveau need firmware), no boot logo.
- **Input**: PS/2 keyboard/mouse (QEMU defaults), evdev, HID +
  USB HID, virtio-input.
- **Storage**: virtio-blk, AHCI, PIIX IDE (QEMU), generic IDE,
  NVMe, SCSI disk/CD-ROM/sg, USB storage + UAS over
  xHCI/EHCI/OHCI/UHCI, SDHCI MMC (PCI + ACPI). No RAID/LVM.
- **Networking**: IPv4 + IPv6, packet sockets, Unix sockets, TUN,
  kernel IP autoconfig (`ip=dhcp` fallback; normal path is BusyBox
  `udhcpc`), virtio-net, e1000/e1000e, rtl8139, r8169, pcnet32,
  ne2k-pci, vmxnet3. No netfilter firewall, bridge, PPP, or Wi-Fi
  (Wi-Fi needs firmware blobs, which the no-modules/no-firmware
  design excludes).
- **Explicitly off**: sound, Bluetooth, media, staging, I2C/SPI/GPIO,
  watchdog, thermal, EDAC, IIO, PWM, LEDs, virtualization host
  (KVM host), kexec/crash dump/livepatch, debug info/BTF/profiling/
  KASAN/UBSAN.

## Expected size

Estimate only — not yet measured (the coordinator's first build will
tell): with this driver set the gzip bzImage should land around
**5–8 MB**, versus ~1–2 MB for bare tinyconfig and well over 10 MB
for a defconfig-style kernel with everything built in. If it comes
out much larger, check for accidental `=m`→`=y` conversions or a
defconfig base creeping in. The biggest contributors are DRM
(simpledrm + bochs + virtio-gpu), IPv6, the USB/SCSI/ATA/NVMe storage
stack, and ext4.

## Customizing

- **Add a driver**: add `CONFIG_<DRIVER>=y` (never `=m` — modules are
  off) plus any menu/vendor symbols it depends on, with a comment
  saying why. Re-run the merge and confirm no "value not retained"
  warnings.
- **Explore interactively**: after merging, `make menuconfig` in the
  kernel tree, then diff your changes back into the fragment by hand
  (or `make savedefconfig` and compare). Don't commit a full
  `.config` — the fragment is the source of truth.
- **Bumping the kernel**: update `versions.env` (version, URL, hash
  together), rebuild, and check the merge warnings — renamed or
  removed symbols show up there first.
- **Things to revisit later**: XZ kernel compression for releases,
  dropping 9p and 32-bit compat for a leaner release image, cpufreq/
  cpu-idle and IOMMU for real laptops, `CONFIG_RD_XZ` if the
  initramfs format ever changes (must match `build.sh`).
