#!/bin/sh
# Pika Linux BusyBox configuration.
#
# Usage: busybox/configure.sh <busybox-source-dir>
#
# Runs `make defconfig` in the BusyBox tree, then applies Pika's
# enables/disables with scripts/config, then resolves with
# `make oldconfig`. Leaves a ready-to-build .config in the source
# tree; compiling and `make install` are build.sh's job.
#
# Design: one static binary (CONFIG_STATIC=y), ash as /bin/sh,
# symlinks for applets, lean but usable userland. PID 1 is our own
# pika-init, not BusyBox init (the init applet is kept only as a
# fallback). No network daemons (httpd/ftpd/telnetd/...), no module
# tools (kernel has CONFIG_MODULES=n).
#
# Idempotent: every run starts again from defconfig.
set -eu

SRC=${1:?usage: configure.sh <busybox-source-dir>}
cd "$SRC"
[ -f Config.in ] && [ -f Makefile ] || { echo "configure.sh: $SRC is not a BusyBox tree" >&2; exit 1; }

MAKE=${MAKE:-make}
"$MAKE" defconfig >/dev/null

# BusyBox has no scripts/config (that's a kernel tool); edit .config directly.
cfg() {
  case "$1" in
    -e) sed -i -e "s/^# CONFIG_$2 is not set/CONFIG_$2=y/" -e "s/^CONFIG_$2=.*/CONFIG_$2=y/" .config
        grep -q "^CONFIG_$2=y" .config || echo "CONFIG_$2=y" >>.config ;;
    -d) sed -i -e "s/^CONFIG_$2=.*/# CONFIG_$2 is not set/" .config
        grep -q "^# CONFIG_$2 is not set" .config || echo "# CONFIG_$2 is not set" >>.config ;;
    --set-str) sed -i -e "s|^CONFIG_$2=.*|CONFIG_$2=\"$3\"|" .config
        grep -q "^CONFIG_$2=" .config || echo "CONFIG_$2=\"$3\"" >>.config ;;
    *) echo "cfg: unknown op $1" >&2; exit 1 ;;
  esac
}

# ---------------------------------------------------------------------
# Core build choices
# ---------------------------------------------------------------------
cfg -e STATIC                 # single static binary, no libc in initramfs
cfg -e STATIC_LIBGCC          # avoid a stray libgcc_s dependency
cfg -e BUSYBOX
cfg -e FEATURE_INSTALLER      # `busybox --install -s`
cfg -e INSTALL_APPLET_SYMLINKS
cfg -d INSTALL_APPLET_HARDLINKS
cfg -d INSTALL_APPLET_SCRIPT_WRAPPERS
cfg -d INSTALL_APPLET_DONT
# build.sh may override at install time: make install CONFIG_PREFIX=...
cfg --set-str PREFIX "./_install"
cfg -e LFS                    # large-file support
cfg -e LONG_OPTS              # --long-options on applets that support them
cfg -e FEATURE_VERBOSE_USAGE
cfg -e UNICODE_SUPPORT
cfg -d FEATURE_SUID           # we run as root in the live system; no setuid
cfg -d FEATURE_PREFER_APPLETS # PATH lookup wins; standalone shell off
cfg -d FEATURE_SH_STANDALONE
cfg -d FEATURE_SH_NOFORK
cfg -d PAM                    # login without PAM
cfg -d SELINUX
cfg -d FEATURE_SELINUX
cfg -d BUILD_LIBBUSYBOX
cfg -d FEATURE_INDIVIDUAL

# ---------------------------------------------------------------------
# Shell: ash (with bash-compat niceties), not hush
# ---------------------------------------------------------------------
cfg -e SH_IS_ASH
cfg -d SH_IS_HUSH
cfg -d SH_IS_NONE
cfg -e BASH_IS_NONE
cfg -d BASH_IS_ASH
cfg -d BASH_IS_HUSH
cfg -e ASH
cfg -d HUSH
cfg -e ASH_BASH_COMPAT
cfg -e ASH_JOB_CONTROL
cfg -e ASH_ALIAS
cfg -e ASH_GETOPTS
cfg -e ASH_BUILTIN_ECHO
cfg -e ASH_BUILTIN_PRINTF
cfg -e ASH_BUILTIN_TEST
cfg -e ASH_CMDCMD
cfg -e ASH_EXPAND_PRMT
cfg -e ASH_RANDOM_SUPPORT
cfg -d ASH_MAIL
cfg -e FEATURE_EDITING
cfg -e FEATURE_EDITING_HISTORY
cfg -e FEATURE_TAB_COMPLETION
cfg -e FEATURE_USERNAME_COMPLETION
cfg -e FEATURE_EDITING_FANCY_PROMPT

# ---------------------------------------------------------------------
# Core utilities
# ---------------------------------------------------------------------
for a in \
  CAT CHMOD CHOWN CP CUT DATE DD DF DIRNAME DU ECHO ENV EXPR FALSE \
  HEAD HOSTNAME ID LN LS MD5SUM SHA1SUM SHA256SUM SHA512SUM MKDIR \
  MKNOD MKFIFO MKTEMP MV NICE NOHUP OD PASTE PRINTENV PRINTF PWD \
  READLINK REALPATH RM RMDIR SEQ SLEEP SORT SPLIT STAT STTY SUM SYNC \
  TAC TAIL TEE TEST TIMEOUT TOUCH TR TRUE UNAME UNIQ UNLINK USLEEP \
  WC WHOAMI YES BASENAME CAL CHROOT CLEAR CMP COMM DIFF EXPAND FOLD \
  GROUPS HEXDUMP INSTALL JOIN LESS MORE NL SHRED STRINGS TRUNCATE \
  UNEXPAND UUENCODE UUDECODE WATCH WHO LOGNAME LINK \
  FEATURE_LS_COLOR FEATURE_LS_TIMESTAMPS FEATURE_LS_SORTFILES \
  FEATURE_LS_RECURSIVE FEATURE_LS_WIDTH FEATURE_LS_FILENAMES \
  FEATURE_CP_LONG_OPTIONS FEATURE_DD_IBS_OBS FEATURE_DD_SIGNAL_HANDLING \
  FEATURE_DATE_ISOFMT FEATURE_STAT_FORMAT FEATURE_TAIL_FOLLOW \
  FEATURE_TEST_64
do cfg -e "$a"; done

# Text processing / editors / find
for a in \
  VI AWK SED GREP EGREP FGREP FIND XARGS PATCH \
  FEATURE_VI_SEARCH FEATURE_VI_USE_SIGNALS FEATURE_VI_DOT_CMD \
  FEATURE_VI_YANKMARK FEATURE_VI_COLON FEATURE_VI_SETOPTS \
  FEATURE_VI_SET FEATURE_VI_WIN_RESIZE FEATURE_VI_ASK_TERMINAL \
  FEATURE_AWK_LIBM FEATURE_AWK_GNU_EXTENSIONS \
  FEATURE_GREP_CONTEXT FEATURE_FIND_MTIME FEATURE_FIND_PERM \
  FEATURE_FIND_TYPE FEATURE_FIND_EXEC FEATURE_FIND_NEWER \
  FEATURE_FIND_INUM FEATURE_FIND_PRINT0 FEATURE_FIND_DEPTH \
  FEATURE_FIND_PAREN FEATURE_FIND_SIZE FEATURE_FIND_PRUNE \
  FEATURE_FIND_DELETE FEATURE_FIND_PATH FEATURE_FIND_REGEX \
  FEATURE_XARGS_SUPPORT_CONFIRMATION FEATURE_XARGS_SUPPORT_QUOTES \
  FEATURE_XARGS_SUPPORT_TERMOPT FEATURE_XARGS_SUPPORT_PARALLEL \
  FEATURE_XARGS_SUPPORT_ARGS_FILE
do cfg -e "$a"; done

# Archival: tar/gzip for packages, bzip2 (BusyBox tarball), xz (kernel
# tarball), cpio (initramfs packing/unpacking), unzip.
for a in \
  TAR GZIP GUNZIP ZCAT BZIP2 BUNZIP2 BZCAT XZ UNXZ XZCAT UNZIP CPIO \
  FEATURE_TAR_CREATE FEATURE_TAR_LONG_OPTIONS FEATURE_TAR_GZIP \
  FEATURE_TAR_BZIP2 FEATURE_TAR_XZ FEATURE_TAR_FROM \
  FEATURE_TAR_OLDGNU_COMPATIBILITY FEATURE_TAR_OLDSUN_COMPATIBILITY \
  FEATURE_GZIP_LONG_OPTIONS FEATURE_UNZIP_CDF \
  FEATURE_CPIO_O FEATURE_CPIO_P FEATURE_CPIO_LONG_OPTIONS
do cfg -e "$a"; done

# ---------------------------------------------------------------------
# Process / system
# ---------------------------------------------------------------------
for a in \
  PS TOP FREE UPTIME VMSTAT PIDOF PGREP PKILL KILL KILLALL LSOF FUSER \
  DMESG HWCLOCK LSPCI LSUSB \
  FEATURE_PS_WIDE FEATURE_PS_TIME FEATURE_TOP_CPU_USAGE_PERCENTAGE \
  FEATURE_TOP_DECIMALS FEATURE_TOP_SMP_CPU FEATURE_TOP_MEM \
  FEATURE_DMESG_PRETTY FEATURE_HWCLOCK_ADJTIME_FHS \
  RENICE IONICE CHRT TASKSET SETARCH LINUX32 LINUX64 \
  SETSID SETPRIV NSENTER UNSHARE SWITCH_ROOT PIVOT_ROOT \
  RUN_PARTS START_STOP_DAEMON WHICH TIME \
  LOGGER SYSLOGD KLOGD CROND CRONTAB \
  FEATURE_SYSLOGD_READ_BUFFER_SIZE
do cfg -e "$a"; done

# ---------------------------------------------------------------------
# Init / login / accounts
# pika-init is PID 1. BusyBox init is a fallback only. NOTE for
# pika-init: halt/poweroff/reboot applets signal PID 1 (SIGUSR1 /
# SIGUSR2 / SIGINT) unless called with -f, so pika-init must handle
# those signals or the applets will appear to do nothing.
# ---------------------------------------------------------------------
for a in \
  INIT FEATURE_USE_INITTAB FEATURE_KILL_REMOVED FEATURE_INIT_SCTTY \
  GETTY LOGIN SULOGIN SU PASSWD CHPASSWD MKPASSWD \
  ADDUSER ADDGROUP DELUSER DELGROUP \
  HALT POWEROFF REBOOT \
  FEATURE_SHADOWPASSWDS FEATURE_SECURETTY FEATURE_UTMP FEATURE_WTMP \
  FEATURE_SU_SYSLOG FEATURE_SU_CHECKS_SHELLS \
  CTTYHACK MESG WALL LAST \
  FEATURE_WALL
do cfg -e "$a"; done

# ---------------------------------------------------------------------
# Mount / block devices / installer tools
#
# IMPORTANT installer gaps in BusyBox:
#   * No mkfs.ext4. BusyBox only has mkfs_ext2 (ext2, no journal /
#     extents). The installer needs e2fsprogs' mke2fs (and fsck.ext4 /
#     tune2fs) shipped separately, or must settle for ext2.
#   * No sfdisk/sgdisk/parted. BusyBox fdisk is the only partitioner;
#     verify its GPT support in QEMU before relying on it for a UEFI
#     install — otherwise ship util-linux sfdisk or gptfdisk.
#   * fsck applet is only a frontend; it execs fsck.<type> helpers
#     (fsck.ext4 from e2fsprogs, fsck.vfat from dosfstools).
# mkfs.vfat and mkswap ARE available and cover the ESP and swap.
# ---------------------------------------------------------------------
for a in \
  MOUNT UMOUNT SWAPON SWAPOFF \
  FEATURE_MOUNT_LOOP FEATURE_MOUNT_LABEL FEATURE_MOUNT_FLAGS \
  FEATURE_MOUNT_FSTAB FEATURE_MOUNT_HELPERS \
  FEATURE_SWAPON_PRI FEATURE_SWAPON_DISCARD \
  BLKID FEATURE_BLKID_TYPE LSBLK FDISK FEATURE_FDISK_WRITABLE \
  FEATURE_FDISK_ADVANCED FEATURE_FDISK_GPT \
  MDEV FEATURE_MDEV_CONF FEATURE_MDEV_EXEC FEATURE_MDEV_RENAME \
  FEATURE_MDEV_RENAME_REGEXP \
  MKFS_EXT2 MKFS_VFAT MKSWAP FSCK \
  LOSETUP FINDFS MOUNTPOINT EJECT FLOCK FALLOCATE FSTRIM \
  BLKDISCARD BLOCKDEV FSFREEZE \
  FEATURE_LOSETUP_F
do cfg -e "$a"; done
# mdev note: devtmpfs already populates /dev (kernel DEVTMPFS_MOUNT).
# mdev is kept for hotplug/modalias handling if pika-init wants it;
# do not run `mdev -s` blindly over devtmpfs without checking chmod
# side effects against /etc/mdev.conf.
cfg -d FEATURE_MOUNT_NFS    # kernel has no NFS
cfg -d FEATURE_MOUNT_CIFS   # kernel has no CIFS
cfg -d MKFS_MINIX
cfg -d MKFS_REISER

# ---------------------------------------------------------------------
# Networking: client side only, no daemons.
# udhcpc needs its event script in the rootfs (default path below) —
# rootfs owner: ship /usr/share/udhcpc/default.script or DHCP will
# lease an address and configure nothing.
# wget: plain HTTP always works. HTTPS uses BusyBox's internal TLS
# (ssl_client); treat it as best-effort until verified in QEMU — for
# anything critical prefer http + sha256sum verification.
# ---------------------------------------------------------------------
for a in \
  PING PING6 FEATURE_FANCY_PING \
  WGET FEATURE_WGET_LONG_OPTIONS FEATURE_WGET_STATUSBAR \
  FEATURE_WGET_AUTHENTICATION FEATURE_WGET_HTTPS SSL_CLIENT \
  NC FEATURE_NC_EXTRA FEATURE_NC_110_COMPAT \
  IP IPADDR IPLINK IPROUTE IPRULE IPNEIGH \
  IFCONFIG ROUTE NETSTAT FEATURE_NETSTAT_WIDE FEATURE_NETSTAT_PRG \
  UDHCPC FEATURE_UDHCPC_ARPING \
  IFUPDOWN FEATURE_IFUPDOWN_IP FEATURE_IFUPDOWN_IPV4 \
  FEATURE_IFUPDOWN_IPV6 \
  ARP ARPING TRACEROUTE TRACEROUTE6 \
  FEATURE_TRACEROUTE_USE_ICMP NSLOOKUP IPCALC DNSDOMAINNAME \
  TUNCTL NTPD HOSTNAME
do cfg -e "$a"; done
cfg --set-str UDHCPC_DEFAULT_SCRIPT "/usr/share/udhcpc/default.script"
cfg -d FEATURE_WGET_OPENSSL  # internal TLS instead of libssl
cfg -d FEATURE_WGET_FTP
cfg -d FEATURE_NC_SERVER     # client only
cfg -d UDHCPC6               # IPv6 via kernel SLAAC
cfg -d FEATURE_NTPD_SERVER   # NTP client only

# ---------------------------------------------------------------------
# Console / misc
# ---------------------------------------------------------------------
for a in \
  CLEAR RESET RESIZE CHVT OPENVT DEALLOCATEVT FGCONSOLE \
  LOADKMAP DUMPKMAP SETKEYCODES SHOWKEY KBD_MODE \
  LOADFONT SETFONT \
  BC TREE SCRIPT SCRIPTREPLAY DEVMEM RTCWAKE ACPID \
  FEATURE_SCRIPT_FLUSH
do cfg -e "$a"; done
# acpid kept for power-button events; pika-init may handle ACPI itself
# instead — drop ACPID here if it does.

# ---------------------------------------------------------------------
# Explicitly disabled: daemons, module tools (kernel has no modules),
# and stuff for hardware/features Pika doesn't ship.
# ---------------------------------------------------------------------
for a in \
  HTTPD FTPD TELNETD TFTPD DHCPD DNSD INETD TCPSVD UDPSVD \
  RUNSV RUNSVDIR SV SVLOGD CHPST ENVID SETUIDGID SOFTLIMIT \
  SENDMAIL MAKEMIME REFORMIME POPMAILDIR \
  LPR LPD LPQ MAN RPM DPKG RPM2CPIO LINUXRC \
  MODPROBE INSMOD RMMOD LSMOD DEPMOD \
  TELNET FTPGET FTPPUT TFTP \
  NAMEIF SLATTACH BRCTL VCONFIG ETHER_WAKE DHCPRELAY \
  AT BEEP CONSPY HEXEDIT MICROCOM RX \
  I2CGET I2CSET I2CDUMP I2CDETECT \
  NANDWRITE NANDDUMP UBIMKVOL UBIUPDATEVOL UBIRMVOL UBIATTACH \
  UBIDETACH UBIMAP UBIUNMAP UBINIZE \
  RFKILL VOLUMEID DC \
  FDFORMAT FREERAMDISK RAWRITE READPROFILE
do cfg -d "$a"; done

cfg -d TC  # busybox 1.36.1 tc.c does not build against newer kernel headers

# Resolve dependencies / fill defaults without prompting.
yes '' | "$MAKE" oldconfig >/dev/null 2>&1 || true

# Fail loudly if the one non-negotiable got dropped.
grep -q '^CONFIG_STATIC=y' .config || {
  echo "configure.sh: CONFIG_STATIC did not survive oldconfig" >&2
  exit 1
}

echo "busybox configured: $(grep -c '=y' .config) options enabled, static=$(grep -c '^CONFIG_STATIC=y' .config)"
