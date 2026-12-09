# Freebuff OS

A Linux-based operating system with its own desktop environment, built on Debian 13.

**Status: v0.1 "Proof" boots.** The ISO builds in CI and boots in QEMU under both
BIOS and UEFI: GRUB hands over to a Debian 13 kernel, Plymouth paints a splash,
SDDM offers the **Freebuff Desktop** session, `user`/`live` logs in, and the
placeholder KWin session runs a `foot` terminal on Wayland. Every claim below is
backed by a recorded boot test (run [#14](https://github.com/AltenOs-Official/freebuff-os/actions/runs/48202296751));
what was not tested is listed as not tested.

The Freebuff desktop shell does not exist yet: `freebuff-session` is a placeholder
that starts KWin plus one terminal, the greeter is SDDM's stock `maui` theme and
the splash is Plymouth's stock `spinfinity`. Nothing is Freebuff-branded beyond the
session name.

## Boot verification

Run [#14](https://github.com/AltenOs-Official/freebuff-os/actions/runs/48202296751)
of the `build-iso` workflow, commit `9885c47`, on a standard 4-vCPU
`ubuntu-24.04` runner:

| Field | Value |
|---|---|
| ISO | `freebuff-os-v0.1-amd64.hybrid.iso` |
| Size | 496,089,540 bytes (473.1 MiB) |
| SHA-256 | `05e53739bebe7512696cfe3df066e8a1ede4b53d1b6e09f528a3199853403792` |
| Boot test, BIOS | **PASS** on rerun: 0 failures |
| Boot test, UEFI | **PASS**: 0 failures |

The first BIOS attempt never reached the greeter (black screen, serial login
prompt). The rerun passed and its summary is the record; the failed summary is
committed beside it. The cause is not diagnosed.

The full record - build and harness times, package count, kernel, named frames and
the PASS criteria - is in [`docs/evidence/`](docs/evidence/).

Both boot tests prove: the SDDM greeter rendered with the Freebuff Desktop session
selected; `user`/`live` logged in; a typed `echo freebuff_boot_ok` ran in the
session; `uname -r` printed `6.12.121+deb13-amd64`; `/etc/os-release` printed
Debian 13 "trixie"; `echo $XDG_SESSION_TYPE` printed `wayland`; a bright, text-free
frame appeared before the greeter (the check measures brightness; the kept frame is
Plymouth's `spinfinity` splash, mean 0.303); and the GRUB menu appeared and booted
the ISO without a keypress. Both firmwares captured the menu on this run.

The test drives QEMU with TCG, because hosted runners have no `/dev/kvm`: those are
emulation times, not hardware times. Nothing was tested on real hardware.

The PASS/FAIL summaries for both firmwares are committed in
[`docs/evidence/`](docs/evidence/); each run also uploads its screenshots, OCR log
and serial log as `boot-test-bios` / `boot-test-uefi` artifacts (7 days). The harness is
[`scripts/qemu-boot-test.sh`](scripts/qemu-boot-test.sh) and runs on every push
that touches `build/**`, `scripts/**` or the workflow.

## What is here

| Path | Contents |
|---|---|
| `docs/decisions/` | The canonical decision record (Decisions 1-53) with statuses |
| `docs/architecture.md` | The selected stack and why each component was chosen |
| `docs/phase-3-build-feasibility.md` | What was measured, what was fixed, and what is still unverified |
| `docs/evidence/` | Run record, PASS criteria and boot-test summaries for the current run |
| `build/live/` | live-build configuration for the Debian 13 hybrid ISO |
| `build/live/config/includes.chroot/` | Files placed in the image (placeholder session, SDDM configuration) |
| `scripts/qemu-boot-test.sh` | Boots an ISO in QEMU and proves the greeter, login and session on screen |
| `.github/workflows/build-iso.yml` | CI: build the ISO, then boot it under BIOS and UEFI |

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

The ISO is written to `build/live/freebuff-os-v0.1-amd64.hybrid.iso`, and
live-build's package manifest to `build/live/live-image-amd64.packages`. Files
committed through the GitHub API lose the executable bit, so `chmod +x` is
needed after a fresh checkout. CI artifacts are deliberately short-lived
(3 days for the ISO, 7 days for the boot-test evidence); they are not an archive,
which is why the summaries are committed and the screenshots are described in
`docs/evidence/`.

To boot an ISO locally, on a host with QEMU and ImageMagick's `convert`:

```sh
sudo apt-get install qemu-system-x86 ovmf socat imagemagick tesseract-ocr
scripts/qemu-boot-test.sh freebuff-os-v0.1-amd64.hybrid.iso bios /tmp/boot-bios
```

It leaves `summary.txt`, `frames.log`, `serial.log` and every screenshot in the
output directory, and exits non-zero unless the greeter, a painted splash, the
login and a typed command all happened.

## Using the live image

The image is configured to start at the **SDDM greeter**, which stands in for the
Freebuff login screen (Decision 16) until that screen exists. Log in as `user`
with password `live` (the live-config default) and choose the **Freebuff Desktop**
session, which is the placeholder that starts KWin and one terminal. Autologin is
disabled on the kernel command line with `live-config.noautologin`: live-config's
SDDM hook writes `/etc/sddm.conf`, which outranks the `sddm.conf.d` fragment, so
leaving it on would silently override the greeter configuration.

The kernel command line also carries `console=ttyS0,115200 console=tty0` for
diagnostics. The serial console is quiet once the splash is running, and `tty0`
comes last so `/dev/console` stays on the screen.

The live user has passwordless sudo, as live images normally do. Do not treat this
image as a secure installed system.

## Rules of the project

1. No claim of functionality that has not been tested.
2. The Freebuff name, logo and authentication are used only with written permission.
3. Every decision is numbered and recorded; nothing is changed silently.
