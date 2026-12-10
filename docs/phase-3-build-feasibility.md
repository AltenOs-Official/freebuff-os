# Phase 3 - build feasibility spike

Date: 8 December 2026. Purpose: answer one question with evidence rather than
assumption - **can a Freebuff OS image be produced at $0 from a browser-only setup?**

## Answer

Yes. A public GitHub repository with a standard `ubuntu-24.04` runner builds the
Debian 13 live image in about eight minutes including its evidence test, free of
charge, and the resulting ISO boots to a Wayland desktop session under both BIOS
and UEFI in QEMU (run #29; the numbers are in
[`evidence/README.md`](evidence/README.md)). Nothing in
the path costs money. What has **not** happened is a boot on real hardware, and the
QEMU runs use TCG because hosted runners have no `/dev/kvm`.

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

## Current build

Run [#29](https://github.com/AltenOs-Official/freebuff-os/actions/runs/48468391024)
of the public repository's `build-iso` workflow, commit `bd571e1`, is the current
build. Its size, hash, package count, timings and boot results are in the run
record, [`evidence/README.md`](evidence/README.md). This page records what the runs
taught and what is still unverified.

The ISO layout below was read back from the run #5 image with `pycdlib` and has not
changed since. That image was 461 MB; the current one is 485.1 MiB, and the boot
splash theme, its initramfs entry, the GRUB font, the Plymouth selection, the
serial console and the Qt 6/QML shell account for the difference. The boot test starts the current ISO on
both firmware paths, so those additions are exercised rather than assumed.

Runs #3 to #5 share the ISO size and package set but not the hash: run #4 added
`live-config.noautologin`, and run #5 changed the session script.
The checksum was verified locally with `sha256sum -c` against the file produced in
CI. The ISO was then read back with `pycdlib`:

| ISO path | Contents |
|---|---|
| `/live/vmlinuz-6.12.121+deb13-amd64` | 12,195,776 bytes |
| `/live/initrd.img-6.12.121+deb13-amd64` | 47,839,947 bytes |
| `/live/filesystem.squashfs` | 404,398,080 bytes |
| `/live/filesystem.packages` | the same 549-package manifest, embedded in the image |
| `/boot/grub/grub_eltorito` | 31,248-byte BIOS GRUB El Torito image; catalog entry is bootable (0x88) |
| `/boot/grub/efi.img` | 3,407,872-byte UEFI boot image |
| `/boot/grub/i386-pc`, `/boot/grub/x86_64-efi`, `/EFI/BOOT` | GRUB modules and EFI boot files |
| `/boot/grub/grub.cfg` | live entry contains `boot=live components quiet splash live-config.noautologin`; also a fail-safe entry and "Verify integrity of the boot medium" |
| `/isolinux` | absent, as expected for a GRUB BIOS boot |

That read-back proves the media carries both firmware boot paths, a complete live
payload and the intended kernel command line. It does not prove that anything runs;
the boot test below does.

## Corrections the first runs produced

| Run | Result | Cause and fix |
|---|---|---|
| #1 | failed after 105 s | `auto/build` called plain `lb build`, which re-executes `auto/build`; it recursed until `getopt: Argument list too long`. Fixed with `lb build noauto`. |
| #2 | green, 462 MB | Ten `update-initramfs` warnings: no `zstd` in the image, so initramfs fell back to gzip. |
| #3 | green, 461 MB | `zstd` added (initramfs 47.8 MB), and a package list derived from the build log. |
| #4 | green, 461 MB | The documented autologin could never happen: live-config's SDDM hook writes `/etc/sddm.conf` at boot, and that file outranks `sddm.conf.d`. The hook is now disabled with `live-config.noautologin`, so the image is configured to show the SDDM greeter. The derived package list was also replaced with live-build's own manifest: the derived file had 50 packages that are not in the image and was missing 130 that are; the real count is 549. |
| #5 | green, 461 MB | The session script waited for a socket without removing one left by an earlier session; a liveness check on the new compositor cannot detect that. It now deletes the socket before starting KWin, and both the stale-socket and compositor-failure paths were exercised with stubs. |
| #6 | red | The pushed commit contained literal `@@WORKFLOW@@`/`@@SCRIPT@@` placeholders instead of file content. Fixed in `addff9f` and verified by comparing the Git blob SHAs with the local files. |
| #7 | red | Both boot tests sat on the GRUB menu for ten minutes: live-build never writes a `timeout`, and GRUB's default is -1, so the menu waits forever. An overlay at `config/bootloaders/grub-pc/config.cfg` sets `set timeout=5`; the test now records a failure if it has to press Enter. |
| #8 | green | First boot: greeter, login and session proven on both firmwares. OCR strictness produced two false FAILs (`6.12. 121`, missing uppercase typing), and the GRUB screen logged a missing-font error. |
| #9 | green | The GRUB font is staged as a binary include, typed keys use real shift codes, and the patterns tolerate OCR: 7/7 BIOS, 6 PASS + 1 INFO UEFI, `XDG_SESSION_TYPE` = wayland. Frames showed the screen black from kernel to greeter. |
| #10 | red | A Plymouth theme was selected and a serial console added: the serial console made Plymouth skip the splash, and the test's GRUB pattern matched systemd's own "configure a live system" text, pressed Enter at 38 s and reported a timeout that never happened. |
| #11 | green | `plymouth.ignore-serial-consoles` and GRUB patterns that match GRUB's menu lines: both firmwares PASS with a painted splash (mean brightness 0.303) and an unforced GRUB boot. |
| #12 | green | An audit showed the test could still report PASS with FAIL lines. `fail()` now counts failures and PASS requires zero of them; the login is proved by `uname -r` output rather than the echoed command line, os-release needs `PRETTY_NAME`/`VERSION_ID`, the splash needs a frame brighter than 0.02, and the menu is sampled every 3 s for the first minute, so UEFI's GRUB menu is now captured and passes. |
| #13 | green | An audit of the evidence, not the image: `00-grub.png` was whatever was on screen 4 s after QEMU started, so on UEFI it held the TianoCore logo, and a failed screendump left the previous frame's OCR text in scope. Named frames are now copied by the check that matched their frame, a failed capture clears the text and frame id and retires the login attempt, and the login phase fails with its real cause instead of blaming the greeter. Both firmwares PASS, 0 failures. |
| #14 | green on rerun | Two findings. A named frame was not part of the result: with a dangling target the run still reported PASS with 0 failures, so every copy is now a check and the GRUB frame is retried. And the BIOS job's first boot never reached the greeter - 67 captures with no text out of 69 over 600 s, with a `debian login:` prompt on the serial console; the rerun passed and the cause is unknown, because the serial console does not carry the journal. |
| #15 | green | An audit found the last false pass: a read-only `00-grub.png` left by an earlier run made the copy fail, but the final existence test was satisfied by that old file, so the run passed with a picture from a different boot. Named files are now deleted before QEMU starts, each copy must produce a non-empty regular file through a temporary name, and the GRUB PASS depends on the frame kept in this run. The UEFI job also showed a real GRUB menu that the test called "not captured": tesseract read the theme footer `c: cmd-line` as `omd-1ine`, so no frame matched. |
| #16 | green | The GRUB pattern now accepts that mangled footer, so 00-grub.png is the UEFI menu frame (16 s) rather than absent. Both firmwares PASS, 0 failures; a directory in place of `00-grub.png` fails the run where it used to pass. |
| #17 | green | The evidence rules themselves were tested only in a scratch directory. `scripts/test-boot-evidence.sh` is now committed and runs in CI before the build (step success in this run); it covers six cases in about 80 s. The harness also stops with exit 2 when a named file from an earlier run cannot be removed. Both firmwares PASS with 0 failures; `00-grub.png` is `frame-001` (BIOS, 5 s) and `frame-003` (UEFI, 17 s). |
| #18 | red | The first frontend run: the PyQt6/QML shell rendered, the boot test gained a shell check and `08-shell.png`, and both firmwares passed every check except `XDG_SESSION_TYPE`, which OCR read as `wyland` (the terminal showed `wayland`). The frame also showed a KWin title bar above the shell panel. The pattern now accepts `yland`. |
| #19 | green | Both firmwares PASS with 0 failures, the shell panel is recognised by the boot test, and the ISO is 564 packages. The title-bar rule was in `/etc/xdg/kwinrulesrc` only, and the frame still shows the decoration, so KWin did not apply it there. |
| #20 | green | The session copies the rule to `$XDG_CONFIG_HOME/kwinrulesrc` before KWin starts, and a second rule matches the interpreter name. Both firmwares PASS; the title bar is still present. |
| #21 | green | A third rule matches the window title `Freebuff Shell`, which the frame proves. Both firmwares PASS with 0 failures; the title bar is still present, so the rule is not the cause or KWin ignores `noborder`. The defect is open and cosmetic. |
| #22 | red | The title-bar check read the light grey title text with OCR and passed a frame that still had a bar, and the UEFI test missed the greeter once. The check is now a pixel check: the mean brightness of the top-left 200x20 px must be at most 0.5. |
| #23 | green | A KWin script that forces `noBorder` changed nothing, so neither a rule nor a script removes a Wayland decoration. The welcome card text is correct in both frames. |
| #24 | red (on purpose) | Both tests failed the new pixel check with `mean brightness 0.936769`, which proves the check detects a real title bar. |
| #25 | red | The shell moved to Xwayland and did not start at all: the session's two-second process check ran before the shell had tried to connect, so the Wayland fallback never ran. |
| #26 | red | The X11 attempt reached an X server and was refused with "Authorization required, but no authorization protocol specified". The terminal showed the error, because the session prints its start-up diagnostic when the shell is not on Xwayland. |
| #27 | red | The session wrote a cookie and gave it to KWin; the server rejected it with "Invalid MIT-MAGIC-COOKIE-1 key". |
| #28 | red | Every candidate authority file failed with the same key error. The diagnostic listed two X sockets and showed that the session talked to the greeter's own Xwayland on `:0`. |
| #29 | green | The session skips X sockets owned by another user and starts the shell on its own display. The title-bar check passes (top strip 0.126099), both firmwares PASS with 0 failures, and the ISO is 508,628,992 bytes, SHA-256 `4e38cc14`. |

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
| Every package in the v0.1 list | **28/28 present** in the trixie index; the list has 28 entries including `zstd` |
| live-build version | Debian `1:20250505+deb13u1` extracted and inspected. Ubuntu 24.04 ships `3.0~a57` (a 2015 fork with a different option set); the build therefore runs in a `debian:trixie` container |
| live-build options | `auto/config` was **executed** against live-build 20250505: `lb config` exited 0 and wrote the expected values (`LB_BOOTLOADER_BIOS="grub-pc"`, `LB_BOOTLOADER_EFI="grub-efi"`, `LB_LINUX_PACKAGES="linux-image"`, `LB_APT_RECOMMENDS="false"`, `LB_CHROOT_FILESYSTEM="squashfs"`) |
| Generated package lists | `lb config` writes `config/package-lists/live.list.chroot` and does **not** delete the committed `freebuff.list.chroot` |
| Live session | `live-config` 11.0.5 creates user `user`/`live` (`LIVE_USERNAME="user"` in `init-config.sh`). Its SDDM hook is disabled, because it writes `/etc/sddm.conf` with an empty `Session=`, and `/etc/sddm.conf` outranks `/etc/sddm.conf.d`; the greeter is therefore configured to use the committed fragment, and the user picks the **Freebuff Desktop** session |
| Session script | `freebuff-session` was exercised during development with a stub `kwin_wayland`/`foot`: a stale socket is removed, the terminal starts against the new one, and a compositor that exits immediately makes the script exit 1. The stub script is not committed and CI does not run it, so the start-up chain is verified only by the boot test of the image |
| Workflow YAML | Parses: one job, seven steps |
| Build scripts | `sh -n` clean on `auto/config`, `auto/build`, `freebuff-session` |

## Scope of the v0.1 image

- Desktop: KWin 6.3 on Wayland with SDDM and the `maui` greeter theme. The session
  starts the first Freebuff shell (PyQt6 + QML: panel, clock and date, Apps
  launcher with Terminal and About, welcome card) and one terminal (`foot`) above
  it. The rest of the shell does not exist.
- Not in v0.1: Flatpak store, Calamares, btrfs/snapper, firmware blobs. They belong
  to the v0.5/v1.0 milestones and are recorded in the decision record, not dropped.
- Firmware is disabled for this proof build (`--firmware-chroot false`): QEMU needs
  none, and `firmware-linux` pulls every vendor blob, which would dominate the image.

## Boot verification

[`scripts/qemu-boot-test.sh`](../scripts/qemu-boot-test.sh) boots an ISO and records
what actually appears on screen. CI runs it twice per build, once per firmware, in a
matrix job that depends on the build job. [`scripts/test-boot-evidence.sh`](../scripts/test-boot-evidence.sh)
checks its evidence rules without QEMU, before the build.

| Property | Value |
|---|---|
| Machine | QEMU `q35`, 4 GB, 2 vCPU, `-accel tcg,thread=multi` (no `/dev/kvm` on hosted runners) |
| Display | `-vga std`; screenshots through the QEMU monitor's `screendump`, converted to PNG |
| Input | QEMU monitor `sendkey` (real PS/2 key events, with shift codes for `$`, `_`, uppercase) |
| Reading the screen | `tesseract` OCR of each frame, lowercased and whitespace-collapsed |
| Firmware | SeaBIOS for BIOS; a copy of the OVMF variables file plus `OVMF_CODE_4M.fd` for UEFI |
| Serial | `-serial file:serial.log`, with `console=ttyS0,115200` on the kernel command line |
| Sampling | every 3 s while the run is under 60 s, then every 10 s |
| Budget | 780 s total per run: boot to the greeter, then login and four commands |

Each run PASSes only if all of these hold: the SDDM greeter was recognised; a text-free
frame before the greeter was brighter than 0.02 (the splash); the login form
disappeared **and** `uname -r` printed a kernel version inside the session; and GRUB
did not need a keypress. The result also requires zero FAIL lines, so a failed
os-release or Wayland check cannot end in PASS. Failure lines carry the observed OCR
text in `frames.log`, and the run exits non-zero if any check failed.

The result of the current run, with its timings and named frames, is in the run
record, [`evidence/README.md`](evidence/README.md). The PASS/FAIL summaries it
quotes are committed beside it; the screenshots - including one frame that shows the
whole session proof chain - are uploaded with the boot-test artifacts and described
there.

The boot test found four real defects that no static check would have caught: an
infinite GRUB timeout, a GRUB theme loading without its font, a Plymouth splash that
was never painted, and a second Plymouth regression caused by the serial console
added to diagnose the first. Its own false positives mattered too: a loose GRUB
pattern matched systemd's boot text, and the original login check credited a login
when the greeter merely redrew. A fifth sat in its own bookkeeping: the result was
derived from five flags, so a failed kernel, os-release or Wayland check could still
end in PASS. The run now counts failures and requires zero of them.

A sixth sat in its evidence. `00-grub.png` was whatever was on screen 4 s after
QEMU started, which on UEFI was the TianoCore logo, and a failed screendump left
the previous frame's text in scope for the next check. Each named frame is now
copied by the check that matched that frame, and a failed capture clears the text
and retires the login attempt (run #13).

A seventh sat in the evidence files themselves. A copy of a named frame was not a
check, so a missing `00-grub.png` or `07-splash.png` still ended in PASS; every
copy is now a FAIL line if it does not produce a non-empty file (run #14).

An eighth was the other half of that: a file left by an earlier run could satisfy
the check when the copy failed, so a PASS could name a picture from a different
boot. Named files are now deleted before the run starts, each copy goes through a
temporary regular file, and the GRUB PASS uses the frame kept in this run, not a
file that happens to exist (run #15).

A ninth sat in the GRUB pattern: tesseract read the theme footer as `omd-1ine`,
so a real UEFI menu was reported as not captured and no `00-grub.png` was written.
The pattern now accepts that reading, and run #16 keeps the UEFI menu frame (16 s).

A tenth was that the evidence rules were tested by hand only. They are now a
committed test, `scripts/test-boot-evidence.sh`, which feeds the harness a
scripted screen through stub QEMU, screendump, convert and tesseract and checks
six cases in about 80 s. CI runs it before the build (run #17), so a change to the
copy rule or the GRUB pattern is caught before an image exists.

## What remains unverified

1. **No hardware boot.** Every result is QEMU TCG; boot times are emulation times and
   no firmware, GPU, Wi-Fi, Bluetooth or audio path has run on a real machine.
2. No KVM run, so there is no measurement of realistic boot time.
3. The splash (`spinfinity`) and the greeter (`maui`) are stock themes, not Freebuff
   designs; the branding work of Decisions 3, 9 and 17 is not tested.
4. Secure Boot is off in QEMU and the image is unsigned.
5. Calamares, the btrfs/snapper layout, persistence and the Flatpak store are not in
   this image.
6. The live user has passwordless sudo - expected for live media, not acceptable for
   an installed system.
7. A BIOS boot did not start the greeter once (run #14, attempt 1), and the
   journal of that boot was not captured. The failure is open, not explained.
8. The shell runs on Xwayland (Decision 55), which removed the title bar in run
   #29. The boot test does not measure which window is on top, so the terminal's
   stacking above the shell is unverified.
9. The shell is one slice: no dashboard, widgets, notifications, settings, lock or
   login screen, and the greeter and splash are still stock.

## Next verification, in order

1. Boot under KVM to measure realistic timings, then on one UEFI laptop and one BIOS
   machine with Secure Boot off.
2. Replace the stock splash and greeter with Freebuff identity, and re-run the same
   boot test (it checks pixels and text, not the artwork).
3. Calamares completes an install into a virtual disk, and the installed system boots
   and rolls back to a pre-update snapshot.

## Follow-ups worth considering

Ideas for the next milestones, not decisions. None of them is tested.

**Verification**

1. Boot a pull request, not only a push to `main`, so a change cannot reach the
   branch without a boot test.
2. Keep the serial log of each release beside its summary. It is the cheapest
   signal when a boot regresses.
3. Capture the journal when the greeter misses: log in over the serial console on
   failure and save `systemctl status sddm` and `journalctl -b`, so the run #14
   failure can be explained.

**Image**

4. Firmware blobs, and a Wi-Fi, audio and suspend test on hardware (Decision 36).
5. Guest session and a password policy for installed systems: the live user has
   passwordless sudo (Decision 39).

**Build and evidence**

6. Reproducible image: build the same commit twice and compare the hashes. The
   build time is embedded in the image, and runs #14 to #17 already differ.
7. A longer-lived evidence bundle (summary plus four frames) attached to a release,
   since artifacts expire after 7 days and images are not committed.
8. A size budget for the image: 485 MiB now, with Flatpak, firmware and the
   installer still to come.
9. ~~Diagnose the KWin title bar.~~ Done in run #29: KWin decorates Wayland
   clients, and honours the frameless request on Xwayland (Decision 55). The test
   now judges the frame by pixels, not by OCR.
10. Raise the 5 s X11 wait in `freebuff-session` (a slow first start would fall
    back to the decorated Wayland window) and commit the stub test of the start-up
    chain as `scripts/test-session.sh` with a CI step, so the chain is checked
    without QEMU. The image would then need one more build.

## Cost

| Item | Cost |
|---|---|
| Debian archive, Flathub, live-build, Calamares, KWin, Qt, PipeWire | $0 |
| GitHub public repository + Actions standard runners | $0 |
| Codespace interactive development (120 core-hours/month, 15 GB storage) | $0 within quota |
| Domain, code signing certificate, hardware | Not required for v0.1; code signing is a later decision |
