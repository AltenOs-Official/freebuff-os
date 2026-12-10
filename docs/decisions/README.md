# Decision record

Canonical status of every official decision. Decisions 1–32 come from the project
specification; 33–47 were made during Phase 2 (technical architecture); 48–53 were
made during Phase 3 to build and verify the first bootable image; 54 records the
v0.1 frontend; 55 records the title-bar fix.
A decision marked *conditional* is confirmed, with a stated dependency.

| # | Subject | Status |
|---|---|---|
| 1 | Linux foundation | Confirmed |
| 2 | Original desktop environment | Confirmed |
| 3 | Official Freebuff visual identity | Confirmed |
| 4 | Complete desktop experience | Confirmed |
| 5 | System applications | Confirmed |
| 6 | Freebuff ecosystem integration | Confirmed as requirement |
| 7 | English default language | Confirmed |
| 8 | PC and virtual machine support | Confirmed |
| 9 | Freebuff.com visual synchronisation | Confirmed |
| 10 | Automatic theme updates | Confirmed |
| 11 | Essential security | Confirmed |
| 12 | Mandatory security updates and rollback | Confirmed |
| 13 | Application installation strategy | Confirmed — store + manual + APT, via Decision 32 |
| 14 | Chromium-based default browser | Confirmed |
| 15 | File manager | **Confirmed — Option B**, complete |
| 16 | Freebuff login screen | Confirmed |
| 17 | Boot screen | **Confirmed — Option A**, animated with fallbacks |
| 18 | Main account and guest session | Confirmed |
| 19 | Manual Freebuff Cloud synchronisation | Confirmed, *conditional* — no file-sync API exists today |
| 20 | Desktop and Freebuff dashboard | Confirmed |
| 21 | Advanced widgets | Confirmed |
| 22 | Buffy and system assistant | Confirmed as requirement |
| 23 | Assistant taskbar access | Confirmed |
| 24 | Essential audio | Confirmed |
| 25 | Advanced power management | Confirmed |
| 26 | Network management | **Confirmed — Option B**, complete |
| 27 | Advanced display management | Confirmed |
| 28 | Controlled customisation | Confirmed |
| 29 | Hybrid user sessions | Confirmed |
| 30 | Official Freebuff authentication | Confirmed, *conditional* — OIDC exists; client permission pending |
| 31 | Hybrid local and Cloud storage | Confirmed, *conditional* — see Decision 19 |
| 32 | Application installation options | **Confirmed — Option C**, with five policies in [`architecture.md`](../architecture.md#applications); confirmed by the project owner on 9 December 2026 |
| 33 | Desktop foundation | **Confirmed — KWin 6.3 + custom Qt 6/QML shell** |
| 34 | Linux base | **Confirmed — Debian 13 "trixie", amd64** |
| 35 | Boot chain | **Confirmed — GRUB, BIOS and UEFI** |
| 36 | Kernel and drivers | **Confirmed — Debian 6.12 LTS + firmware + backports** |
| 37 | Init and services | **Confirmed — systemd 257** |
| 38 | Filesystem and updates | **Confirmed — btrfs + snapper snapshots, mutable root** |
| 39 | Users and sessions | **Confirmed — main user + ephemeral guest account** |
| 40 | Audio | **Confirmed — PipeWire + WirePlumber** |
| 41 | Packaging layout | **Confirmed — image / store (Flatpak) / gated manual** |
| 42 | Theme synchronisation security | **Confirmed — signed token manifest, no code** |
| 43 | Authentication model | **Confirmed — local PAM login, OIDC session linked after login** |
| 44 | Assistant architecture | **Confirmed — deterministic, brokered, confirmation required** |
| 45 | Recovery | **Confirmed — snapshots + rescue environment** |
| 46 | Installer | **Confirmed — Calamares 3.3** |
| 47 | Live media | **Confirmed — hybrid ISO via live-build, no persistence by default** |
| 48 | GRUB timeout for live media | **Confirmed — 5 s** via an overlay at `config/bootloaders/grub-pc/config.cfg`. live-build never writes a `timeout`, and GRUB's default of -1 waits forever: run #7 sat on the menu for ten minutes |
| 49 | GRUB font in the image | **Confirmed — stage `unicode.pf2` at `/boot/grub/fonts/`** with `binary_includes`. The theme otherwise logs a missing-font error and the menu falls back to unthemed text |
| 50 | Boot splash | **Confirmed — Plymouth `spinfinity`**, selected by a chroot hook that also rebuilds the initramfs, plus `plymouth.ignore-serial-consoles`. Plymouth ships no selection and paints nothing without one, and it deliberately hides the splash when a serial console exists |
| 51 | Serial console | **Confirmed — `console=ttyS0,115200 console=tty0`**, diagnostic only, `tty0` last so `/dev/console` stays on the screen. Quiet once the splash runs, because the screen belongs to Plymouth |
| 52 | Boot verification | **Confirmed — every build boots the ISO under BIOS and UEFI** with `scripts/qemu-boot-test.sh` (TCG, since hosted runners have no `/dev/kvm`). It gates on greeter, painted splash, login, a typed command, an unforced GRUB boot and zero FAIL lines, and uploads screenshots, OCR log and summary |
| 53 | Boot-test evidence integrity | **Confirmed — a named frame comes from the capture it describes, and a missing one fails the run.** `00-grub.png` and `01-greeter.png` are the frames whose own OCR text matched, `07-splash.png` is the frame the brightness check chose, and the rest are the frames taken after each action. A failed screendump clears the OCR text and the frame id, a failed greeter, login or command copy is a FAIL line, the GRUB copy is retried and the run fails if none is kept, the login phase retires an attempt it could not see, named files from an earlier run are deleted before the run starts and a path that cannot be removed stops it, each copy must produce a non-empty regular file before it is moved into place, the GRUB PASS depends on the frame kept in this run, and the GRUB pattern accepts the theme footer as OCR reads it. `scripts/test-boot-evidence.sh` checks these rules without QEMU, and CI runs it before the build |
| 54 | v0.1 desktop shell | **Confirmed — QML hosted by PyQt6, first slice**; panel, launcher and About only, no dashboard, widgets, settings or lock screen |
| 55 | Shell window decoration | **Confirmed — the shell runs on Xwayland and has no title bar.** KWin 6 draws a server-side decoration for Wayland clients even when the client asks for a frameless window: a `noborder` rule in the user config and a KWin script that forces `noBorder` changed nothing (runs #18 to #23). KWin honours the frameless request for X11 windows, where Qt sends it as MOTIF hints. The session starts the shell with `QT_QPA_PLATFORM=xcb`, gives it a session Xauthority file, tries software rendering next and falls back to Wayland, so a failed X11 start cannot leave the image without a shell. The boot test judges the frame by pixels: a light top strip fails. Run #29 passed with mean brightness 0.126099 on the top strip, where a title bar measured 0.936769 |

## Conditions attached to confirmed decisions

- **Decision 19/31:** Freebuff Cloud is a cloud coding sandbox attached to a GitHub
  repository, not a personal file-sync service. Manual file synchronisation is not
  supported by any verified API and is deferred until one exists.
- **Decision 30:** Freebuff publishes OIDC with authorization code + PKCE and client
  registration (`@freebuff/auth`), and the official CLI/Desktop use a browser
  device-authorisation flow. An OS client registration and permission are pending.
- **Decision 42:** automatic theme updates require Freebuff to publish a signed theme
  artifact. Without it, the same verified pipeline runs with release-bound updates.
- **Decision 32 (APT layer):** coherent because Decision 38 chose a mutable root with
  snapshots; no `dist-upgrade` of image-owned packages is permitted.

## Phase 3 implementation notes

How the confirmed decisions are implemented at v0.1. These record the work; they
do not change any decision.

- **Decision 35:** GRUB for both firmware paths — `--bootloaders "grub-pc,grub-efi"`.
- **Decision 36:** firmware (`firmware-linux`) is left out of the v0.1 proof image and
  added when hardware testing starts; the kernel is Debian's `linux-image-amd64`.
- **Decision 33/54:** v0.1 ships the first shell slice: `freebuff-shell` (PyQt6)
  loads `main.qml`, a QML panel with the product name, clock, date and Apps button,
  a welcome card, and a launcher with Terminal and About. The session starts KWin,
  waits for the shell ready file, then starts `foot` above it. The dashboard,
  widgets, notifications, settings, lock and login screens do not exist, and SDDM's
  `maui` theme is still the placeholder login screen. The shell runs on Xwayland, so
  KWin gives it no title bar (Decision 55); run #29 proves it with a pixel check.
- **Decisions 32/41/46:** Flatpak, Calamares, btrfs and snapper are not in v0.1; they
  arrive with v0.5 (store, snapshots) and v1.0 (installer). Of the four install paths
  in Decision 32, only APT exists, because Debian ships it; the store, our own
  packages and the gated manual flow are planned, not tested.
- **Decisions 3, 9, 16, 17:** the boot splash and the greeter are stock (`spinfinity`,
  `maui`), and the session starts KWin, the first shell slice and `foot`. The
  Freebuff identity, the login screen and the full shell are not implemented; the
  boot test proves that the mechanisms work, not that they are branded.
- **Decision 35:** the GRUB menu boots the ISO on both firmware paths without a
  keypress (5 s timeout), and the serial console makes a failed boot diagnosable
  without a screen.
- **Decision 52:** the boot test's PASS criteria are deliberately stricter than "it
  started": the login is credited only when `uname -r` prints a version (the echoed
  command line cannot satisfy it), the splash only when a text-free frame is brighter
  than 0.02, and PASS requires zero FAIL lines - an earlier version derived the
  result from five flags and could report PASS while other checks failed. Each rule
  was added after a run passed or failed for the wrong reason. The splash check is a
  brightness proxy: it proves a bright text-free frame appeared before the greeter,
  and the kept frame (`07-splash.png`) is the `spinfinity` splash, confirmed by eye.
- **Decision 53:** `00-grub.png` used to be the frame captured at 4 s, so on UEFI it
  held the TianoCore logo while the menu appeared later; it is now copied from the
  frame whose OCR text matched the menu, retried on the next matching frame if the
  copy fails, and the run fails if no copy is kept. A failed screendump clears
  `cur` and `cur_frame` before returning, so no check can read the previous frame's
  text as the current screen, and the login phase retires the attempt instead of
  ending on a missing frame. Every named frame must exist at the end of the run:
  before this rule, a dangling target still produced PASS with 0 failures. A
  later audit found the mirror case: a file left by an earlier run was credited
  when the copy failed, so named files are deleted first, a path that cannot be
  removed stops the run, and the GRUB PASS uses the frame kept in this run (run
  #15). The GRUB pattern also accepts the theme footer as tesseract reads it,
  because `c: cmd-line` was read as `omd-1ine` and a real UEFI menu was reported
  as not captured (run #16). The rules are checked without QEMU by
  `scripts/test-boot-evidence.sh`, which CI runs before the build (run #17).
