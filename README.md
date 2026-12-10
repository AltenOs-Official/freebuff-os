# Freebuff OS

A Linux-based operating system with its own desktop environment, built on Debian 13.

**Status: v0.1 "Proof" boots with the first Freebuff shell.** The ISO builds in
CI and boots in QEMU under both BIOS and UEFI: GRUB hands over to a Debian 13
kernel, Plymouth paints a splash, SDDM offers the **Freebuff Desktop** session,
`user`/`live` logs in, and the KWin session starts the Freebuff shell on Xwayland
and a `foot` terminal on Wayland. Every claim below is either backed by a recorded boot test
(run [#29](https://github.com/AltenOs-Official/freebuff-os/actions/runs/48468391024))
or marked as untested.

The shell is the first frontend: a QML surface hosted by PyQt6 with a top panel
(product name, clock, date, Apps), a welcome card, and a launcher with Terminal and
About. It is not the full desktop: dashboard, widgets, notifications, settings,
lock and login screens do not exist. The greeter is still SDDM's stock `maui`
theme, the splash is Plymouth's stock `spinfinity`, and the shell window has no title
bar: the session runs the shell on Xwayland, where KWin honours the frameless
request (Decision 55, see [`docs/evidence/`](docs/evidence/)).

## Boot verification

Run [#29](https://github.com/AltenOs-Official/freebuff-os/actions/runs/48468391024)
of the `build-iso` workflow, commit `bd571e1`, on a standard 4-vCPU
`ubuntu-24.04` runner, built and booted the image. Both boot tests passed with zero
failures. The image is 508,628,992 bytes (485.1 MiB), 564 packages, SHA-256
`4e38cc141078c4c0ae7eec2ba86e43d65b1f6ba8f2193f85123afc3369f4d5d8`.

The size, SHA-256, package count, timings and named frames are in the single run
record, [`docs/evidence/`](docs/evidence/). Before the image is built, the same job
runs `scripts/test-boot-evidence.sh`, which checks the evidence rules without QEMU.

One earlier BIOS boot, in run #14, never reached the greeter. The rerun passed, and
every BIOS boot since has reached the greeter; run #18's BIOS test failed only on
its OCR reading of `wayland`. The cause of the run #14 miss is not diagnosed.

Both boot tests prove: the SDDM greeter rendered with the Freebuff Desktop session
selected; the Freebuff shell panel rendered with no title bar (the top-left
200x20 px of the frame is the dark panel, mean brightness 0.126, where a title bar
measured 0.937); `user`/`live` logged in; a typed
`echo freebuff_boot_ok` ran in the session; `uname -r` printed
`6.12.121+deb13-amd64`; `/etc/os-release` printed Debian 13 "trixie";
`echo $XDG_SESSION_TYPE` printed `wayland`; a bright, text-free frame appeared
before the greeter (the check measures brightness; the kept frame is Plymouth's
`spinfinity` splash); and the GRUB menu appeared and booted the ISO without a
keypress. Both firmwares captured the menu on this run.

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
| `docs/decisions/` | The canonical decision record (Decisions 1-55) with statuses |
| `docs/architecture.md` | The selected stack and why each component was chosen |
| `docs/phase-3-build-feasibility.md` | What was measured, what was fixed, and what is still unverified |
| `docs/evidence/` | Run record, PASS criteria and boot-test summaries for the current run |
| `build/live/` | live-build configuration for the Debian 13 hybrid ISO |
| `build/live/config/includes.chroot/` | Files placed in the image: the shell (`freebuff-shell`, `main.qml`), the session script, the KWin rule, SDDM configuration |
| `scripts/qemu-boot-test.sh` | Boots an ISO in QEMU and proves the greeter, login and session on screen |
| `scripts/test-boot-evidence.sh` | Checks the evidence rules of the boot test without QEMU |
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
       ./config/includes.chroot/usr/local/bin/freebuff-shell \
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
session, which starts KWin, the Freebuff shell and one terminal. The session starts
the terminal after the shell reports ready, so the terminal should open above it;
the boot test proves that commands run, not the stacking. The **Apps** button opens
a launcher with **Terminal** and **About**. That path is written but not tested:
the boot test renders the shell and never clicks the button.
Autologin is disabled on the kernel command line with `live-config.noautologin`: live-config's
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
