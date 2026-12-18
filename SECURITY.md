# Security Policy

## Status: alpha, unsigned

Pika Linux v0.1.0 is an **alpha** hobby/learning distro. Please treat it
accordingly:

- It is **not a daily driver** and has not had a security audit.
- Releases are **unsigned**. A published SHA256 checksum lets you check
  that a download matches what was uploaded, but it does not prove who
  built it. Only run ISOs you built yourself from this repository, or
  downloads whose checksum matches the GitHub release — and even then,
  run them in QEMU or on throwaway hardware.
- There is **no GUI, no Wi-Fi firmware, and no systemd**; the attack
  surface is small, but that is not a security guarantee.
- The installer (`pika-install`) writes to disks. **Only test it on a
  disk image**, never on a host disk.

## Supported versions

Only the latest release (currently 0.1.0) is supported. There are no
security backports to older versions.

## Reporting a vulnerability

Please report security issues by opening a GitHub issue on this
repository. Include:

- The version / ISO you tested.
- How you ran it (QEMU command line or hardware).
- Steps to reproduce, and the impact as you understand it.
- Relevant boot-log excerpts, if any.

Since this is a small alpha project, reports are handled on a best-effort
basis — there is no guaranteed response time and no bug bounty. If an
issue is sensitive enough that a public issue feels wrong, say so in a
minimal issue ("security report, details on request") and the maintainer
will arrange a private channel.
