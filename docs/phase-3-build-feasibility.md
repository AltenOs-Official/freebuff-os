# Phase 3 - build feasibility spike

Date: 8 December 2026. Purpose: answer one question with evidence rather than
assumption - **can a Freebuff OS image be produced at $0 from a browser-only setup?**

## Host inspected

The planning workspace (this cloud sandbox) was measured directly:

| Property | Result |
|---|---|
| OS | Ubuntu 24.04.5 LTS, x86_64 |
| User | Unprivileged; `sudo` requires a password that is not available |
| CPU / RAM | 2 vCPU / 3.8 GB |
| Disk | 9.8 GB free |
| Network | `deb.debian.org` reachable (HTTP 200) |
| live-build, debootstrap, xorriso, mksquashfs, qemu | **Not installed** |
| Unprivileged user namespaces | **Available** (`unshare -Ur` succeeds, limit 13033) |
| Container runtimes | None (no docker, podman or proot) |

Installing the toolchain is possible anyway: `apt-get download` with an alternate
state directory fetched and extracted `live-build`, `debootstrap`, `mmdebstrap`,
`xorriso` and `squashfs-tools` without root, and `lb` runs from the extracted tree.

## Conclusion

- **A live image cannot be built in this workspace.** `live-build` needs root
  (`chroot`, `mount`, `debootstrap`), and this container has no passwordless sudo
  and no container runtime.
- **The toolchain is free and reachable.** Every component needed for the ISO is in
  the Debian/Ubuntu archives at no cost.
- **The build therefore belongs on a root-capable runner.** GitHub Actions gives
  standard Linux runners free and unlimited on public repositories (4 vCPU / 16 GB,
  ~14 GB documented disk). That is sufficient for a live-build run and a QEMU boot test.
- **Boot tests can be accelerated.** Standard amd64 Actions runners expose `/dev/kvm`
  (undocumented; requires a udev rule and installing QEMU), so QEMU can run with KVM
  rather than software emulation. arm64 runners have no KVM.
- **No paid service is required anywhere in this path.**

## Static and executable validation performed

| Check | Result |
|---|---|
| Target archive | Debian 13 trixie `main`, `contrib`, `non-free-firmware` binary-amd64 indexes fetched from `deb.debian.org` |
| Every package in the v0.1 list | **26/26 present** in the trixie index, names and versions recorded |
| live-build version | Debian `1:20250505+deb13u1` extracted and inspected. Ubuntu 24.04 ships `3.0~a57` (a 2015 fork with different options); the build therefore runs in a `debian:trixie` container |
| live-build options | `auto/config` was **executed** against live-build 20250505: `lb config` exited 0 and wrote the expected `config/{common,binary,chroot}` values (`LB_BOOTLOADERS="syslinux grub-efi"`, `LB_LINUX_PACKAGES="linux-image"`, `LB_LINUX_FLAVOURS_WITH_ARCH="amd64"`, `LB_APT_RECOMMENDS="false"`, `LB_CHROOT_FILESYSTEM="squashfs"`) |
| Kernel scheduling | Explicit: without `--linux-packages`/`--linux-flavours`, live-build 20250505 schedules no kernel at all. This was found before the first build and fixed |
| Bootloader host tools | `syslinux`, `isolinux`, `grub-efi-amd64-bin`, `mtools`, `dosfstools`, `xorriso`, `squashfs-tools` all present in trixie |
| Boot-critical recommends | With `--apt-recommends false`, `live-boot` still pulls `live-boot-initramfs-tools` and `initramfs-tools` (hard dependency). `user-setup`, `locales`, `keyboard-configuration`, `wpasupplicant`, `libgl1-mesa-dri`, `sddm-theme-maui` are listed explicitly so the live user, locale, Wi-Fi and greeter still work |
| Generated package lists | `lb config` writes `config/package-lists/live.list.chroot` (live-boot, live-config, live-config-systemd, systemd-sysv) and does **not** delete the committed `freebuff.list.chroot` |
| Workflow YAML | Parses: one job, seven steps |
| Build scripts | `sh -n` clean on `auto/config`, `auto/build`, `freebuff-session` |

## Scope of the v0.1 image

- Desktop: KWin 6.3 on Wayland with SDDM, the `maui` greeter theme and one terminal
  (`foot`). The Freebuff shell does not exist yet, so `freebuff-session` is an
  explicit placeholder.
- Not in v0.1: Flatpak store, Calamares, btrfs/snapper, firmware blobs. They belong
  to the v0.5/v1.0 milestones and are recorded in the decision record, not dropped.
- Firmware is disabled for this proof build (`--firmware-chroot false`): QEMU needs
  none, and `firmware-linux` pulls every vendor blob, which would dominate the image.

## What remains unverified

1. The ISO has not been built yet, so its size, build time and boot behaviour are unknown.
2. KWin plus the placeholder session has not been run under QEMU.
3. Calamares with the btrfs subvolume layout has not been exercised.
4. No hardware test has been performed.

## Next verification, in order

1. CI builds the ISO and reports its size and build time.
2. The ISO boots in QEMU with KVM to a shell.
3. Plymouth's theme renders and falls back correctly without KVM graphics.
4. The SDDM greeter appears, the placeholder session starts KWin and a terminal.
5. Calamares completes an install into a virtual disk, and the installed system boots
   and rolls back to a pre-update snapshot.

## Cost

| Item | Cost |
|---|---|
| Debian archive, Flathub, live-build, Calamares, KWin, Qt, PipeWire | $0 |
| GitHub public repository + Actions standard runners | $0 |
| Codespaces interactive development (120 core-hours/month, 15 GB storage) | $0 within quota |
| Domain, code signing certificate, hardware | Not required for v0.1; code signing is a later decision |
