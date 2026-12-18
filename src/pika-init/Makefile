# pika-init Makefile
# Prefers a static binary (no libc dependency in the initramfs);
# falls back to dynamic with a loud warning if static libc is missing.
CC      ?= cc
CFLAGS  ?= -O2 -Wall -Wextra
TARGET  := pika-init
SRC     := pika-init.c

all: $(TARGET)

$(TARGET): $(SRC)
	@if $(CC) $(CFLAGS) -static -o $@ $(SRC) 2>/dev/null; then \
		echo "built $@ (static)"; \
	else \
		echo "WARNING: static link failed (install glibc-static / musl), building dynamic" >&2; \
		$(CC) $(CFLAGS) -o $@ $(SRC); \
		echo "built $@ (dynamic - needs libc in rootfs)"; \
	fi

# Explicit dynamic build, e.g. for host testing: make dynamic
dynamic: $(SRC)
	$(CC) $(CFLAGS) -o $(TARGET) $(SRC)

install: $(TARGET)
	install -d $(DESTDIR)/sbin
	install -m 0755 $(TARGET) $(DESTDIR)/sbin/pika-init
	ln -sf pika-init $(DESTDIR)/sbin/init

clean:
	rm -f $(TARGET)

.PHONY: all dynamic install clean
