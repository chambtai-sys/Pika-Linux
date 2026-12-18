#!/usr/bin/env python3
"""Boot Pika Linux in QEMU (serial), drive the shell, capture evidence.

Usage: qemu-test.py [--iso|--kernel] [--screenshot]
Writes docs/boot-log.txt and (with --screenshot) docs/screenshots/qemu-boot.png
via QEMU monitor screendump on a second VGA boot.
"""
import os, re, socket, subprocess, sys, threading, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ISO = os.path.join(ROOT, "build/pika-linux-0.1.0-x86_64.iso")
LOG = os.path.join(ROOT, "docs/boot-log.txt")
SHOT = os.path.join(ROOT, "docs/screenshots/qemu-boot.png")
TIMEOUT = int(os.environ.get("PIKA_BOOT_TIMEOUT", "300"))  # CI runners have no KVM; TCG boot is slow

COMMANDS = [
    "uname -a",
    "cat /etc/os-release",
    "hostname",
    "pika-pkg list",
    "pika-pkg search",
    "ls /usr/bin | head",
    "ip addr",
    "cat /proc/cmdline",
    "echo PIKA_BOOT_TEST_OK",
]

def boot_serial(use_iso=True):
    if use_iso:
        cmd = ["qemu-system-x86_64", "-m", "512M", "-cdrom", ISO, "-boot", "d",
               "-display", "none", "-serial", "stdio", "-monitor", "none",
               "-netdev", "user,id=net0", "-device", "e1000,netdev=net0"]
    else:
        cmd = ["qemu-system-x86_64", "-m", "512M",
               "-kernel", os.path.join(ROOT, "build/vmlinuz"),
               "-initrd", os.path.join(ROOT, "build/initramfs.cpio.gz"),
               "-append", "console=ttyS0,115200 loglevel=7",
               "-display", "none", "-serial", "stdio", "-monitor", "none",
               "-netdev", "user,id=net0", "-device", "e1000,netdev=net0"]
    # GRUB menu: serial entry is second; for ISO we send Down+Enter early.
    proc = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT)
    buf = bytearray()
    lock = threading.Lock()
    def reader():
        while True:
            chunk = os.read(proc.stdout.fileno(), 4096)
            if not chunk:
                break
            with lock:
                buf.extend(chunk)
    t = threading.Thread(target=reader, daemon=True); t.start()
    def text():
        with lock:
            return buf.decode("utf-8", "replace")
    def wait_for(pattern, timeout):
        end = time.time() + timeout
        while time.time() < end:
            if re.search(pattern, text()):
                return True
            if proc.poll() is not None:
                return False
            time.sleep(0.2)
        return False
    ok = True
    try:
        # GRUB default entry boots with console=tty0 console=ttyS0, so the
        # shell lands on serial without touching the menu (GRUB itself is
        # on VGA; serial input is not a keyboard).
        # Wait for the actual shell prompt (MOTD appears before rcS finishes)
        if not wait_for(r"pika@pika:[^\n]*#", TIMEOUT):
            print("TIMEOUT waiting for shell"); ok = False
            print("----- captured serial output (tail) -----")
            print(text()[-4000:] or "(no serial output at all)")
            print("------------------------------------------")
        time.sleep(1)
        for c in COMMANDS:
            before = len(text())
            proc.stdin.write((c + "\n").encode()); proc.stdin.flush()
            # wait for next prompt after this command
            end = time.time() + 15
            while time.time() < end:
                if len(re.findall(r"pika@pika:[^\n]*#", text())) > \
                   len(re.findall(r"pika@pika:[^\n]*#", text()[:before])) + 0 and \
                   text().count("pika@pika:") >= 2:
                    # prompt reappeared after command echo
                    if text().rfind("pika@pika:") > before:
                        break
                time.sleep(0.2)
            time.sleep(0.3)
        if not wait_for("PIKA_BOOT_TEST_OK", 60):
            print("marker not seen"); ok = False
        time.sleep(1)
    finally:
        try:
            proc.stdin.write(b"poweroff -f\n"); proc.stdin.flush()
            proc.wait(timeout=10)
        except Exception:
            proc.kill()
    return ok, text()

def screenshot():
    mon = "/tmp/pika-qemu-monitor.sock"
    ppm = "/tmp/pika-boot.ppm"
    for p in (mon, ppm):
        try: os.unlink(p)
        except FileNotFoundError: pass
    cmd = ["qemu-system-x86_64", "-m", "512M", "-cdrom", ISO, "-boot", "d",
           "-display", "none", "-vga", "std",
           "-monitor", f"unix:{mon},server,nowait",
           "-netdev", "user,id=net0", "-device", "e1000,netdev=net0"]
    proc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        time.sleep(18)  # GRUB timeout 3s + kernel + init + MOTD
        s = socket.socket(socket.AF_UNIX); s.settimeout(5); s.connect(mon)
        try: s.recv(4096)
        except Exception: pass
        s.sendall(f"screendump {ppm}\n".encode())
        for _ in range(25):
            if os.path.exists(ppm) and os.path.getsize(ppm) > 0:
                break
            time.sleep(0.2)
        time.sleep(1)
        s.close(); proc.kill(); proc.wait(timeout=10)
    except Exception as e:
        print("screendump failed:", e); proc.kill(); return False
    if not os.path.exists(ppm):
        return False
    os.makedirs(os.path.dirname(SHOT), exist_ok=True)
    # Convert PPM -> PNG with python stdlib only
    with open(ppm, "rb") as f:
        data = f.read()
    m = re.match(rb"P6\s+(\d+)\s+(\d+)\s+(\d+)\s", data)
    if not m:
        print("bad ppm"); return False
    w, h = int(m.group(1)), int(m.group(2)); pix = data[m.end():]
    import struct, zlib
    raw = b"".join(b"\x00" + pix[y*w*3:(y+1)*w*3] for y in range(h))
    def chunk(tag, payload):
        c = struct.pack(">I", len(payload)) + tag + payload
        return c + struct.pack(">I", zlib.crc32(tag + payload) & 0xffffffff)
    png = (b"\x89PNG\r\n\x1a\n"
           + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(raw, 9))
           + chunk(b"IEND", b""))
    with open(SHOT, "wb") as f:
        f.write(png)
    print(f"screenshot: {SHOT} ({w}x{h}, {len(png)} bytes)")
    return True

if __name__ == "__main__":
    use_iso = "--kernel" not in sys.argv
    ok, log = boot_serial(use_iso)
    os.makedirs(os.path.dirname(LOG), exist_ok=True)
    with open(LOG, "w") as f:
        f.write(log)
    print(log[-3000:])
    print("boot test:", "PASS" if ok else "FAIL", "log:", LOG)
    if "--screenshot" in sys.argv:
        screenshot()
    sys.exit(0 if ok else 1)
