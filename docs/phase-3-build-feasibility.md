# Phase 3 - build feasibility spike

Date: 8 December 2026. Purpose: answer one question with evidence rather than
assumption - **can a Freebuff OS image be produced at $0 from a browser-only setup?**

## Answer

Yes. A public GitHub repository with a standard `ubuntu-24.04` runner builds the
Debian 13 live image in about seven minutes, free of charge, and the resulting ISO
is checksum-verified and structurally complete. What has **not** happened is a boot
test: the image has never been started in QEMU or on hardware.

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

- **A live image cannot be built in this workspace.** `live-build` needs root
  (`chroot`, `mount`, `debootstrap`), and this container has no passwordless sudo
  and no container runtime.
- **The build therefore belongs on a root-capable runner.** GitHub Actions standard
  Linux runners are free and unlimited on public repositories (4 vCPU / 16 GB,
  ~14 GB documented disk).
- **No paid service is required anywhere in this path.**

## First successful build

Run [#3](https://github.com/AltenOs-Official/freebuff-os/actions/runs/48080528026)
of the public repository's `build-iso` workflow, commit `e9c8c33`:

| Measurement | Value |
|---|---|
| ISO | `freebuff-os-v0.1-amd64.hybrid.iso` |
| Size | **482,514,944 bytes** (460.1 MiB) |
| SHA-256 | `0f744de4f8b535af33db62122a5b18c798156dfb6eaf320f3c16f4689edb44a0` |
| Build step | **5 min 34 s** (14:22:56 to 14:28:30 UTC) |
| Whole job | 6 min 45 s |
| Kernel | `6.12.121+deb13-amd64`, 12,195,776-byte `vmlinuz` |
| Initramfs | 47,839,948 bytes, zstd-compressed |
| Root filesystem | `filesystem.squashfs`, 404,398,080 bytes (385.7 MiB), xz, 40.7 % of 971 MB uncompressed |
| Packages configured during the build | 469 (`installed-packages.txt`; includes build-only helpers that live-build removes again, so it overcounts the final image) |
| Warnings | one benign: `Skipping removal of chroot_debianchroot, it is not applied` |

The checksum was verified locally with `sha256sum -c` against the file produced in
CI. The ISO was then read back with `pycdlib`:

| ISO path | Contents |
|---|---|
| `/live/vmlinuz-6.12.121+deb13-amd64` | 12,195,776 bytes |
| `/live/initrd.img-6.12.121+deb13-amd64` | 47,839,948 bytes |
| `/live/filesystem.squashfs` | 404,398,080 bytes |
| `/boot/grub/grub_eltorito` | 31,248-byte BIOS GRUB El Torito image; catalog entry is bootable (0x88) |
| `/boot/grub/efi.img` | 3,407,872-byte UEFI boot image |
| `/boot/grub/i386-pc`, `/boot/grub/x86_64-efi`, `/EFI/BOOT` | GRUB modules and EFI boot files |
| `/isolinux` | absent, as expected for a GRUB BIOS boot |

This proves the media carries both firmware boot paths and a complete live payload.
It does **not** prove that the kernel boots, that Plymouth renders, or that SDDM
starts KWin.

## Corrections the first runs produced

| Run | Result | Cause and fix |
|---|---|---|
| #1 | failed after 105 s | `auto/build` called plain `lb build`, which re-executes `auto/build`; it recursed until `getopt: Argument list too long`. Fixed with `lb build noauto`. |
| #2 | green, 462 MB | Ten `update-initramfs` warnings: no `zstd` in the image, so initramfs fell back to gzip. |
| #3 | green, 461 MB | `zstd` added (initramfs 47.8 MB), and a real package list is now derived from the build log. |

Problems found by inspecting the configuration before any run:

- live-build 20250505 schedules **no kernel** unless `--linux-packages` and
  `--linux-flavours` are given; both are now explicit.
- `--apt-recommends false` would have dropped `user-setup` (no live user),
  `locales`, `keyboard-configuration`, `wpasupplicant`, `libpam-systemd` (KWin gets
  its DRM seat through logind), `dbus-user-session`, `libgl1-mesa-dri`,
  `fonts-dejavu-core` and `sddm-theme-maui`; all are listed explicitly.
- Decision 35 asks for GRUB on BIOS and UEFI. ISOLINUX was the first choice; it was
  replaced with `--bootloaders "grub-pc,grub-efi"`, which live-build 20250505
  supports for hybrid ISOs.

## Static and executable validation performed

| Check | Result |
|---|---|
| Target archive | Debian 13 trixie `main`, `contrib`, `non-free-firmware` binary-amd64 indexes fetched from `deb.debian.org` |
| Every package in the v0.1 list | **28/28 present** in the trixie index (27 listed plus `zstd`), names and versions recorded |
| live-build version | Debian `1:20250505+deb13u1` extracted and inspected. Ubuntu 24.04 ships `3.0~a57` (a 2015 fork with a different option set); the build therefore runs in a `debian:trixie` container |
| live-build options | `auto/config` was **executed** against live-build 20250505: `lb config` exited 0 and wrote the expected values (`LB_BOOTLOADER_BIOS="grub-pc"`, `LB_BOOTLOADER_EFI="grub-efi"`, `LB_LINUX_PACKAGES="linux-image"`, `LB_APT_RECOMMENDS="false"`, `LB_CHROOT_FILESYSTEM="squashfs"`) |
| Generated package lists | `lb config` writes `config/package-lists/live.list.chroot` and does **not** delete the committed `freebuff.list.chroot` |
| Live session | `live-config` 11.0.5 creates user `user`/`live` (`LIVE_USERNAME="user"` in `init-config.sh`) and writes `/etc/sddm.conf` at boot. Its SDDM hook leaves `Session=` empty unless the session manager is Plasma or LXQt, so `/etc/sddm.conf.d/10-freebuff.conf` sets `Session=freebuff.desktop` |
| Workflow YAML | Parses: one job, nine steps |
| Build scripts | `sh -n` clean on `auto/config`, `auto/build`, `freebuff-session` |

## Scope of the v0.1 image

- Desktop: KWin 6.3 on Wayland with SDDM, the `maui` greeter theme and one terminal
  (`foot`). The Freebuff shell does not exist yet, so `freebuff-session` is an
  explicit placeholder that autologins the live user into KWin plus a terminal.
- Not in v0.1: Flatpak store, Calamares, btrfs/snapper, firmware blobs. They belong
  to the v0.5/v1.0 milestones and are recorded in the decision record, not dropped.
- Firmware is disabled for this proof build (`--firmware-chroot false`): QEMU needs
  none, and `firmware-linux` pulls every vendor blob, which would dominate the image.

## What remains unverified

1. **The ISO has never been booted.** Kernel start-up, Plymouth, the GRUB menu,
   SDDM, the placeholder KWin session and the terminal are all unexercised.
2. GRUB's BIOS path has not been booted in QEMU or on hardware; only its presence in
   the image is verified.
3. Calamares with the btrfs subvolume layout has not been exercised.
4. No hardware test has been performed (Wi-Fi, Bluetooth, audio, graphics).
5. The live image autologins and grants the live user passwordless sudo - expected
   for live media, not acceptable for an installed system.

## Next verification, in order

1. Boot the ISO in QEMU with KVM and capture the console.
2. Confirm Plymouth renders and that Escape shows the text boot.
3. Confirm SDDM starts and the live user reaches KWin with a terminal.
4. Boot the same ISO in UEFI mode with Secure Boot off, then repeat on hardware.
5. Calamares completes an install into a virtual disk, and the installed system boots
   and rolls back to a pre-update snapshot.

## Cost

| Item | Cost |
|---|---|
| Debian archive, Flathub, live-build, Calamares, KWin, Qt, PipeWire | $0 |
| GitHub public repository + Actions standard runners | $0 |
| Codespace interactive development (120 core-hours/month, 15 GB storage) | $0 within quota |
| Domain, code signing certificate, hardware | Not required for v0.1; code signing is a later decision |
