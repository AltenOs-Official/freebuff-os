# Freebuff OS

A Linux-based operating system with its own desktop environment, built on Debian 13.

**Status: planning and architecture complete; the first ISO builds in CI and is
checksum-verified, but it has never been booted.** Nothing in this repository
claims that the system runs, installs or distributes. The first target is v0.1
"Proof": a bootable hybrid ISO with Plymouth, SDDM, a KWin session and a terminal,
verified in QEMU. The Freebuff shell is not written yet; `freebuff-session` is a
placeholder that starts KWin and one terminal.

## First build

Run [#3](https://github.com/AltenOs-Official/freebuff-os/actions/runs/48080528026)
of the `build-iso` workflow, from commit `e9c8c33`:

| Field | Value |
|---|---|
| ISO | `freebuff-os-v0.1-amd64.hybrid.iso` |
| Size | 482,514,944 bytes (460.1 MiB) |
| SHA-256 | `0f744de4f8b535af33db62122a5b18c798156dfb6eaf320f3c16f4689edb44a0` |
| Build step | 5 min 34 s on a standard 4-vCPU runner |
| Kernel | `6.12.121+deb13-amd64` |

Read back from the ISO: `/live/vmlinuz`, `/live/initrd.img` and
`/live/filesystem.squashfs` (386 MiB, xz); GRUB El Torito for BIOS
(`/boot/grub/grub_eltorito`) and a GRUB EFI image (`/boot/grub/efi.img`,
`/EFI/BOOT`). The checksum was verified with `sha256sum -c`.

**It has not been booted in QEMU or on hardware, so no claim is made that it
reaches a desktop.** The exact package set, warnings and open checks are in
`docs/phase-3-build-feasibility.md`.

## What is here

| Path | Contents |
|---|---|
| `docs/decisions/` | The canonical decision record (Decisions 1-47) with statuses |
| `docs/architecture.md` | The selected stack and why each component was chosen |
| `docs/phase-3-build-feasibility.md` | What was measured, what was fixed, and what is still unverified |
| `build/live/` | live-build configuration for the Debian 13 hybrid ISO |
| `build/live/config/includes.chroot/` | Files placed in the image (placeholder session, SDDM configuration) |
| `.github/workflows/build-iso.yml` | CI job that builds the ISO on a public repository |

## Build

The ISO is built in CI, not on a Chromebook and not in the unprivileged cloud
workspace used for planning. The build needs Debian 13's `live-build`
(1:20250505), root, and the real trixie toolchain, so the workflow runs it in a
privileged `debian:trixie` container. Ubuntu 24.04 ships live-build `3.0~a57`,
a 2015 fork with a different option set, so it is not used.

To reproduce the CI build locally on any host with Docker:

```sh
docker run --privileged --rm -v "$PWD:/build" -w /build/build/live debian:trixie \
  bash -c 'apt-get update && apt-get install -y --no-install-recommends \
    live-build debootstrap xorriso squashfs-tools cpio syslinux syslinux-common \
    syslinux-utils isolinux grub-efi-amd64-bin grub-pc-bin mtools dosfstools \
    && chmod +x ./auto/config ./auto/build \
       ./config/includes.chroot/usr/local/bin/freebuff-session \
    && ./auto/config && ./auto/build'
```

The ISO is written to `build/live/freebuff-os-v0.1-amd64.hybrid.iso`. Files
committed through the GitHub API lose the executable bit, so `chmod +x` is
needed after a fresh checkout.

## Using the live image

The live user is `user` and its password is `live`, the live-config default. The
image is configured to log that user straight into the placeholder session
(`Session=freebuff.desktop` in `/etc/sddm.conf.d/10-freebuff.conf`). SDDM's
`maui` theme stands in for the Freebuff greeter, which is not built yet.

The live user has passwordless sudo, as live images normally do. Do not treat this
image as a secure installed system.

## Rules of the project

1. No claim of functionality that has not been tested.
2. The Freebuff name, logo and authentication are used only with written permission.
3. Every decision is numbered and recorded; nothing is changed silently.
