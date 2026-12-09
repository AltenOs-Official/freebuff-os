# Boot-test evidence and run record

The single record of the current Freebuff OS image and its boot test. A new run
replaces this file; what each run taught stays in
[`../phase-3-build-feasibility.md`](../phase-3-build-feasibility.md).

## Run #21

Workflow run [#21](https://github.com/AltenOs-Official/freebuff-os/actions/runs/48410678241),
commit `9c6fcb6`, 9 December 2026.

| Field | BIOS | UEFI |
|---|---|---|
| Result | **PASS**, 0 failures | **PASS**, 0 failures |
| Job duration | 237 s (21:42:26 to 21:46:23 UTC) | 242 s (21:42:26 to 21:46:28 UTC) |
| Harness duration | 208 s | 188 s |
| Greeter recognised | 123 s | 102 s |
| Shell panel recognised | yes | yes |
| Splash frame | `frame-011`, mean brightness 0.303051 | `frame-009`, mean brightness 0.303023 |
| GRUB needed a keypress | no | no |
| Frames captured | 30 | 31 |
| Serial console | 3 lines | 5 lines |

| Image | Value |
|---|---|
| File | `freebuff-os-v0.1-amd64.hybrid.iso` |
| Size | 508,628,992 bytes (485.1 MiB) |
| SHA-256 | `96cbd64a08f54109a4b1a9efc48eb6e16c6888161487281837e31be464d9173f` |
| Packages | 564 |
| Kernel | `6.12.121+deb13-amd64` |
| Build job | 7 min 47 s (21:34:37 to 21:42:24 UTC), including the stub evidence test |

Both boot tests name that hash, so both firmwares booted the image above. The
ISO was downloaded from the run artifact and `sha256sum` matched before it was
handed over.

### The evidence test

`scripts/test-boot-evidence.sh` runs in the build job before the image is built
(step "Test boot-test evidence rules (stubs)", success in this run). It feeds the
harness a scripted screen through stub QEMU, screendump, convert and tesseract,
and checks six cases in about 80 s: the happy path, a stale `00-grub.png`, dangling
symlinks, the OCR-mangled GRUB footer, the no-menu INFO path, and a named path that
cannot be removed. Its rules are quoted under "Test integrity" below.

### Open defect: the shell window has a title bar

The shell is a desktop surface, so it should cover the screen with no window
decoration. It does not. Every boot from run #18 to run #21 shows a "Freebuff
Shell" title bar above the panel (see `08-shell.png`), and the panel sits 30 px
down. `freebuff-shell` asks Qt for a frameless window and calls
`setDesktopFileName("freebuff-shell")`, and the image carries KWin rules that set
`noborder` for the app_id, the interpreter name and the window title, in the user
config and in `/etc/xdg`. None of them removed the decoration. The cause is not
diagnosed: either KWin does not read the file, or the rule does not match, or
`noborder` is ignored on this KWin version. The defect is cosmetic: it does not
affect any check, and the panel, the terminal and the four typed commands below
all rendered correctly.

### The open BIOS failure from run #14

Run #14's first BIOS attempt never reached the greeter: 69 captures over 600 s,
none with readable greeter text, and a `debian login:` prompt on the serial
console. The job passed when it was rerun (that summary is committed as
`run-14-bios-summary.txt`), and every BIOS boot since has reached the greeter,
including this one (its summary is committed below); run #18's BIOS test failed
only on its OCR reading of `wayland`. The failure is still open: the serial console does not carry the journal,
so there is no record of whether SDDM ran. The failed summary is committed as
`run-14-bios-attempt-1-summary.txt`.

### Reproducibility

Runs #14 to #17 had the same 549-package manifest and the same size, 496,089,540
bytes, but four different hashes. Runs #18 to #21 have 564 packages; run #19 is
508,624,896 bytes and runs #20 and #21 are 508,628,992 bytes. The GRUB menu
embeds the build time (`Built: 2026-12-09 21:37 UTC` on this image), which differs
per build, and two runs of the same commit still differ by a few KiB. The image is
not byte-reproducible; whether the timestamp and the build time are the only
differences is not tested, and nothing here depends on it. Each summary names the
hash that its own machine booted.

## What the run proved

- SDDM rendered the `maui` greeter with the **Freebuff Desktop** session selected.
- The Freebuff shell rendered: the top panel with the product name, clock and date,
  the Apps button, the welcome card and the desktop background (run #18 onward).
- `user`/`live` logged in and typed four commands into the graphical session.
- `uname -r` printed `6.12.121+deb13-amd64`, `/etc/os-release` printed Debian 13
  "trixie", and `echo $XDG_SESSION_TYPE` printed `wayland`.
- A text-free frame brighter than 0.02 appeared before the greeter. The kept frame
  is Plymouth's `spinfinity` splash at mean brightness 0.303.
- The GRUB menu appeared and the ISO booted without a keypress on both firmwares.

PASS needs all of that **and zero FAIL lines**; the harness exits non-zero if any
check fails.

## Named frames in the artifacts

| File | What it shows |
|---|---|
| `00-grub.png` | The frame whose own OCR text matched the GRUB menu: the Debian swirl, "Debian GNU/Linux 13 (trixie) amd64", the build time, the entries, the countdown and the theme footer. No other file is used. The file is absent when no frame matched; the summary then carries an INFO line. |
| `07-splash.png` | The brightest text-free frame before the greeter: the `spinfinity` splash, `frame-011` on BIOS and `frame-009` on UEFI, mean brightness 0.303. |
| `01-greeter.png` | The frame that matched the greeter text: session "Freebuff Desktop", tile "DEBIAN LIVE USER", prompt "Select your user and enter password". |
| `08-shell.png` | The frame that matched the shell panel text: "Freebuff OS", clock, date, "Apps", "Welcome" card. It also shows the open title-bar defect. |
| `02-after-login-1.png` | The frame 12 s after the password. The name says when the frame was taken, not what it shows. |
| `03-boot-ok.png`, `04-uname.png`, `05-os-release.png`, `06-session-type.png` | The terminal after each typed command. `05` shows the chain `freebuff_boot_ok`, `6.12.121+deb13-amd64`, `PRETTY_NAME="Debian GNU/Linux 13 (trixie)"`. |
| `frames/frame-NNN.png` | Every capture; `frames.log` holds `seconds<TAB>OCR text` for each. |

## Test integrity

Each rule below is checked by `scripts/test-boot-evidence.sh`, which CI runs before
the build.

- A named frame comes from the capture it describes. `00-grub.png` and
  `01-greeter.png` are the frames whose own text matched, `07-splash.png` is the
  frame the brightness check chose, and the rest are the frames taken after each
  action (Decision 53).
- Named files from an earlier run are deleted before QEMU starts, and each copy
  lands through `.NAME.png.tmp`, which must be a non-empty regular file before it
  is moved into place. A stale, dangling or wrong-type target cannot satisfy a
  check, and a path that cannot be removed stops the run with exit 2.
- A copy that fails is a FAIL line; the GRUB copy is retried on the next matching
  frame, and the run fails if none is kept. Before this rule, a dangling target
  still produced PASS with 0 failures (run #14).
- The GRUB pattern accepts the theme footer as tesseract reads it
  (`c: cmd-line` can become `omd-1ine`). Run #15 reported a real UEFI menu as "not
  captured" because of that reading; the menu frame was on screen at 13 s.
- A failed screendump clears the OCR text and the frame id, and the login phase
  retires that attempt instead of judging a missing frame (run #13).
- PASS requires zero FAIL lines (run #12).
- The login is credited only by `uname -r` output, never by the echoed command
  line.
- The splash is a brightness proxy - a text-free frame brighter than 0.02 - not a
  pixel match.
- The shell check passes when the panel text "freebuff os" is read on a frame
  after the login. It reads text, not pixels, so it cannot tell the panel from the
  title bar; the title bar is judged by eye.

## What is committed here

`run-21-bios-summary.txt` and `run-21-uefi-summary.txt` are the exact
`summary.txt` files from this run's artifacts. `run-17-*` and `run-14-*` are kept
as history: run #14's two summaries are the evidence for the open BIOS failure
above, and run #17 is the previous full record.

The screenshots are not committed: the artifacts hold about 3.3 MB of PNGs and are
the right home for images a rerun regenerates. Each run uploads `boot-test-bios`
and `boot-test-uefi` with `summary.txt`, `frames.log`, `serial.log`, `qemu.log`,
`frames/frame-NNN.png` and the named frames above (7-day retention), plus the ISO
(`freebuff-os-v0.1-amd64`, 3 days) and `build-log`. Run the harness locally
(`scripts/qemu-boot-test.sh <iso> bios <outdir>`) to reproduce them; run
`scripts/test-boot-evidence.sh` to check the evidence rules without QEMU.

## What this evidence does not show

- No hardware: everything is QEMU TCG, so the times are emulation times.
- No KVM, no Secure Boot, no firmware or GPU.
- The splash and greeter are stock Plymouth and SDDM themes, and the GRUB theme
  carries the Debian logo; none of it is a Freebuff design.
- The shell is the first slice: panel, clock and date, Apps launcher with Terminal
  and About, About panel and desktop card. The dashboard, widgets, notifications,
  settings, lock screen, login screen and file manager do not exist.
- The launcher and the About panel were not opened in QEMU: the boot test renders
  the closed panel only, so those two actions are untested.
- The shell window keeps a KWin title bar (open defect above).
- The GRUB menu can fall between samples or be misread: the run then writes no
  `00-grub.png` and an INFO line, so the menu is not claimed.
- One BIOS boot did not start the greeter (above), and the journal of that boot was
  not captured, so its cause is unknown.
