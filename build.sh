#!/bin/sh
# Pika Linux build system — from scratch: pinned upstream kernel + BusyBox,
# our own init/rootfs/packages, GRUB ISO. No distro base anywhere.
set -eu
cd "$(dirname "$0")"
ROOT=$(pwd)
BUILD="$ROOT/build"
DL="$BUILD/downloads"
SRC="$BUILD/src"
ROOTFS="$BUILD/rootfs"
JOBS="${JOBS:-2}"
VERSION="0.1.1"
ISO="$BUILD/pika-linux-$VERSION-x86_64.iso"
mkdir -p "$DL" "$SRC" "$BUILD/logs"
# shellcheck disable=SC1091
. "$ROOT/versions.env"

log() { printf '\n==> %s\n' "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

check_deps() {
  log "Checking build dependencies"
  missing=""
  for c in gcc make curl tar xz bzip2 cpio gzip grub-mkrescue xorriso python3 bc bison flex; do
    command -v "$c" >/dev/null 2>&1 || missing="$missing $c"
  done
  if [ -n "$missing" ]; then
    die "missing:$missing
Install: sudo apt-get install -y build-essential bc bison flex libelf-dev libssl-dev xorriso grub-pc-bin grub-efi-amd64-bin mtools qemu-system-x86 cpio curl xz-utils"
  fi
  echo "deps ok (jobs=$JOBS)"
}

fetch_one() { # url file sha256
  url=$1; file=$2; sha=${3:-}
  if [ ! -f "$DL/$file" ]; then
    log "Downloading $file"
    curl -fL --retry 3 -o "$DL/$file.tmp" "$url"
    mv "$DL/$file.tmp" "$DL/$file"
  fi
  actual=$(sha256sum "$DL/$file" | awk '{print $1}')
  if [ -n "$sha" ]; then
    [ "$actual" = "$sha" ] || die "SHA256 mismatch for $file: got $actual want $sha"
    echo "sha256 ok: $file"
  else
    echo "WARNING: no pinned SHA256 for $file; actual=$actual (pin it in versions.env)"
  fi
}

fetch() {
  fetch_one "$KERNEL_URL" "linux-$KERNEL_VERSION.tar.xz" "${KERNEL_SHA256:-}"
  fetch_one "$BUSYBOX_URL" "busybox-$BUSYBOX_VERSION.tar.bz2" "${BUSYBOX_SHA256:-}"
}

extract() {
  if [ ! -d "$SRC/linux-$KERNEL_VERSION" ]; then
    log "Extracting kernel $KERNEL_VERSION"
    tar -C "$SRC" -xf "$DL/linux-$KERNEL_VERSION.tar.xz"
  fi
  if [ ! -d "$SRC/busybox-$BUSYBOX_VERSION" ]; then
    log "Extracting BusyBox $BUSYBOX_VERSION"
    tar -C "$SRC" -xf "$DL/busybox-$BUSYBOX_VERSION.tar.bz2"
  fi
}

build_kernel() {
  kdir="$SRC/linux-$KERNEL_VERSION"
  if [ -f "$BUILD/vmlinuz" ] && [ "${FORCE:-0}" != 1 ]; then
    echo "kernel already built (FORCE=1 to rebuild)"; return
  fi
  log "Configuring kernel (tinyconfig + kernel/pika.config)"
  cd "$kdir"
  make tinyconfig >/dev/null
  if [ -f "$ROOT/kernel/pika.config" ]; then
    ./scripts/kconfig/merge_config.sh -m .config "$ROOT/kernel/pika.config" >/dev/null
  fi
  make olddefconfig >/dev/null
  log "Building kernel -j$JOBS (this is the slow part)"
  make -j"$JOBS" bzImage 2>&1 | tee "$BUILD/logs/kernel-build.log" | tail -5
  cp arch/x86/boot/bzImage "$BUILD/vmlinuz"
  ls -lh "$BUILD/vmlinuz"
  cd "$ROOT"
}

build_busybox() {
  bdir="$SRC/busybox-$BUSYBOX_VERSION"
  log "Building static BusyBox $BUSYBOX_VERSION"
  cd "$bdir"
  make defconfig >/dev/null
  if [ -f "$ROOT/busybox/configure.sh" ]; then
    sh "$ROOT/busybox/configure.sh" "$bdir"
  fi
  # Force static regardless
  sed -i 's/^# CONFIG_STATIC is not set/CONFIG_STATIC=y/' .config
  grep -q '^CONFIG_STATIC=y' .config || echo 'CONFIG_STATIC=y' >>.config
  make oldconfig </dev/null >/dev/null 2>&1 || yes '' | make oldconfig >/dev/null
  make -j"$JOBS" 2>&1 | tee "$BUILD/logs/busybox-build.log" | tail -5
  rm -rf "$ROOTFS"
  mkdir -p "$ROOTFS"
  make CONFIG_PREFIX="$ROOTFS" install >/dev/null
  cd "$ROOT"
  file "$ROOTFS/bin/busybox" || true
}

assemble_rootfs() {
  log "Assembling rootfs"
  [ -x "$ROOTFS/bin/busybox" ] || die "busybox not installed; run busybox stage"
  # Directory skeleton
  for d in proc sys dev run tmp etc/init.d var/lib/pika-pkg var/log root home/pika usr/share/pika/packages boot; do
    mkdir -p "$ROOTFS/$d"
  done
  chmod 1777 "$ROOTFS/tmp"
  # Overlay (our /etc, /usr/bin tools, ...)
  cp -r --no-preserve=ownership "$ROOT/rootfs-overlay/." "$ROOTFS/"
  # pika-init as PID 1
  log "Building pika-init (static)"
  if gcc -O2 -static -o "$ROOTFS/sbin/pika-init" "$ROOT/src/pika-init/pika-init.c" 2>"$BUILD/logs/pika-init.log"; then
    echo "pika-init: static ok"
  else
    echo "static failed, trying dynamic (see build/logs/pika-init.log)"
    gcc -O2 -o "$ROOTFS/sbin/pika-init" "$ROOT/src/pika-init/pika-init.c"
  fi
  ln -sf sbin/pika-init "$ROOTFS/init"
  # Example packages: build + ship in repo dir, preinstall hello-pika if present
  if [ -f "$ROOT/packages/build-packages.sh" ]; then
    sh "$ROOT/packages/build-packages.sh" "$BUILD/packages"
    cp "$BUILD"/packages/*.tar.gz "$ROOTFS/usr/share/pika/packages/" 2>/dev/null || true
    cp "$BUILD"/packages/*.sha256 "$ROOTFS/usr/share/pika/packages/" 2>/dev/null || true
    # Preinstall hello-pika so `pika-pkg list` shows something on first boot
    PIKA_ROOT="$ROOTFS" sh "$ROOT/rootfs-overlay/usr/bin/pika-pkg" install hello-pika || true
  fi
  # Device nodes needed before devtmpfs mounts
  [ -e "$ROOTFS/dev/console" ] || mknod -m 600 "$ROOTFS/dev/console" c 5 1 || true
  [ -e "$ROOTFS/dev/null" ] || mknod -m 666 "$ROOTFS/dev/null" c 1 3 || true
  [ -e "$ROOTFS/dev/tty" ] || mknod -m 666 "$ROOTFS/dev/tty" c 5 0 || true
  chmod +x "$ROOTFS"/usr/bin/* "$ROOTFS"/etc/init.d/* 2>/dev/null || true
  du -sh "$ROOTFS"
}

make_initramfs() {
  log "Packing initramfs"
  (cd "$ROOTFS" && find . -print0 | cpio --null -o -H newc 2>/dev/null | gzip -9 >"$BUILD/initramfs.cpio.gz")
  ls -lh "$BUILD/initramfs.cpio.gz"
}

make_iso() {
  log "Building ISO with GRUB (BIOS + UEFI)"
  iso="$BUILD/iso"
  rm -rf "$iso"; mkdir -p "$iso/boot/grub"
  cp "$BUILD/vmlinuz" "$iso/boot/vmlinuz"
  cp "$BUILD/initramfs.cpio.gz" "$iso/boot/initramfs.cpio.gz"
  grub_debug=""
  kernel_args="console=tty0 console=ttyS0,115200 quiet loglevel=3"
  if [ "${PIKA_GRUB_DEBUG:-0}" = "1" ]; then
    grub_debug="set debug=linux,loader,scripting,fs,iso9660"
    kernel_args="console=ttyS0,115200 loglevel=7 earlyprintk=serial,ttyS0,115200 printk.time=1 panic=0"
  fi
  cat >"$iso/boot/grub/grub.cfg" <<EOF
$grub_debug
set timeout=3
set default=0
serial --speed=115200
terminal_input serial console
terminal_output serial console
menuentry "Pika Linux 0.1.1" {
    if [ "\$grub_platform" = "efi" ]; then
        echo PIKA_GRUB_LOADING_KERNEL_EFI
        linux /boot/vmlinuz $kernel_args
        echo PIKA_GRUB_KERNEL_OK_LOADING_INITRD
        initrd /boot/initramfs.cpio.gz
    else
        echo PIKA_GRUB_LOADING_KERNEL_BIOS
        linux16 /boot/vmlinuz $kernel_args
        echo PIKA_GRUB_KERNEL_OK_LOADING_INITRD
        initrd16 /boot/initramfs.cpio.gz
    fi
    echo PIKA_GRUB_BOOTING
}
menuentry "Pika Linux 0.1.1 (serial console)" {
    if [ "\$grub_platform" = "efi" ]; then
        echo PIKA_GRUB_LOADING_KERNEL_EFI
        linux /boot/vmlinuz console=ttyS0,115200 loglevel=7
        echo PIKA_GRUB_KERNEL_OK_LOADING_INITRD
        initrd /boot/initramfs.cpio.gz
    else
        echo PIKA_GRUB_LOADING_KERNEL_BIOS
        linux16 /boot/vmlinuz console=ttyS0,115200 loglevel=7
        echo PIKA_GRUB_KERNEL_OK_LOADING_INITRD
        initrd16 /boot/initramfs.cpio.gz
    fi
    echo PIKA_GRUB_BOOTING
}
menuentry "Pika Linux 0.1.1 (verbose)" {
    if [ "\$grub_platform" = "efi" ]; then
        echo PIKA_GRUB_LOADING_KERNEL_EFI
        linux /boot/vmlinuz console=tty0 loglevel=7
        echo PIKA_GRUB_KERNEL_OK_LOADING_INITRD
        initrd /boot/initramfs.cpio.gz
    else
        echo PIKA_GRUB_LOADING_KERNEL_BIOS
        linux16 /boot/vmlinuz console=tty0 loglevel=7
        echo PIKA_GRUB_KERNEL_OK_LOADING_INITRD
        initrd16 /boot/initramfs.cpio.gz
    fi
    echo PIKA_GRUB_BOOTING
}
EOF
  grub-mkrescue -o "$ISO" "$iso" -- -volid PIKA_LINUX 2>&1 | tail -3
  ls -lh "$ISO"
  (cd "$BUILD" && sha256sum "$(basename "$ISO")" >"$(basename "$ISO").sha256")
  cat "$ISO.sha256"
}

stage=${1:-all}
case "$stage" in
  deps) check_deps ;;
  fetch) fetch ;;
  kernel) check_deps; fetch; extract; build_kernel ;;
  busybox) check_deps; fetch; extract; build_busybox ;;
  rootfs) assemble_rootfs; make_initramfs ;;
  iso) make_iso ;;
  all)
    check_deps; fetch; extract; build_kernel; build_busybox
    assemble_rootfs; make_initramfs; make_iso
    log "Done: $ISO"
    echo "Test: scripts/run-qemu.sh   or   python3 scripts/qemu-test.py"
    ;;
  *) die "usage: ./build.sh [all|deps|fetch|kernel|busybox|rootfs|iso]" ;;
esac
