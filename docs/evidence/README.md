# Boot-test evidence and run record

The single record of the current Freebuff OS image and its boot test. A new run
replaces this file; what each run taught stays in
[`../phase-3-build-feasibility.md`](../phase-3-build-feasibility.md).

## Run #29

Workflow run [#29](https://github.com/AltenOs-Official/freebuff-os/actions/runs/48468391024),
commit `bd571e1`, 10 December 2026.

| Field | BIOS | UEFI |
|---|---|---|
| Result | **PASS**, 0 failures | **PASS**, 0 failures |
| Job duration | 276 s (04:05:47 to 04:10:23 UTC) | 280 s (04:05:47 to 04:10:27 UTC) |
| Harness duration | 235 s | 190 s |
| Greeter recognised | 133 s | 93 s |
| Shell panel recognised | yes | yes |
| Title bar check | **no bar**, top strip mean brightness 0.126099 | **no bar**, top strip mean brightness 0.126099 |
| Splash frame | `frame-009`, mean brightness 0.303023 | `frame-011`, mean brightness 0.30305 |
| GRUB needed a keypress | no | no |
| Frames captured | 38 | 34 |
| Serial console | 3 lines | 5 lines |

| Image | Value |
|---|---|
| File | `freebuff-os-v0.1-amd64.hybrid.iso` |
| Size | 508,628,992 bytes (485.1 MiB) |
| SHA-256 | `4e38cc141078c4c0ae7eec2ba86e43d65b1f6ba8f2193f85123afc3369f4d5d8` |
| Packages | 564 |
| Kernel | `6.12.121+deb13-amd64` |
| Build job | 7 min 21 s (03:58:23 to 04:05:44 UTC), including the stub evidence test |

Both boot tests name that hash, so both firmwares booted the image above. The
ISO was downloaded from the run artifact and `sha256sum` matched before it was
handed over.

### The evidence test

`scripts/test-boot-evidence.sh` runs in the build job before the image is built
(step "Test boot-test evidence rules (stubs)", success in this run). It feeds the
harness a scripted screen through stub QEMU, screendump, convert and tesseract,
and checks eight cases in about 80 s: the happy path, a stale `00-grub.png`,
dangling symlinks, the OCR-mangled GRUB footer, the no-menu INFO path, a named
path that cannot be removed, a frame with a light top strip (a title bar) and a
frame whose top strip cannot be measured. Its rules are quoted under "Test
integrity" below.

### The title bar is gone

The shell is a desktop surface, so it should cover the screen with no window
decoration. Runs #18 to #21 showed a "Freebuff Shell" title bar above the panel,
and the panel sat 30 px down (see the run #21 record in the history).

The cause is now known. KWin 6 draws a server-side decoration for Wayland clients
even when the client asks for a frameless window, and it has no rule and no script
that removes it: runs #22 and #23 changed nothing, with the rule in the user
config and a KWin script that forces `noBorder`. KWin does honour the frameless
request for X11 windows, where Qt sends it as MOTIF hints.

The session therefore starts the shell on Xwayland. That path needed four failed
runs to work. Run #25 started no shell at all. Run #26 reached the X server and was
refused with "Authorization required, but no authorization protocol specified".
Run #27 wrote a cookie, which the server rejected with "Invalid MIT-MAGIC-COOKIE-1
key". Run #28 listed the sockets and showed the reason: the greeter keeps its own
Xwayland, the session had connected to the greeter's display `:0`, and that server
has another cookie. Run #29 skips X sockets owned by another user, so the shell
starts on its own display.

The boot test now judges the frame by pixels, not by OCR: it measures the mean
brightness of the top-left 200x20 px. A title bar is light grey (0.936769, measured
on the real frame), the dark panel is not (0.126099 in this run). The threshold is
0.5. Run #24 proved the check fails a frame that has a bar; run #29 proves it
passes a frame that does not. The check reads one patch: a decoration as dark as
the panel would pass it, and the frame was also inspected by eye.

When the shell does not start on Xwayland, the session shows its start-up
diagnostic in the terminal, so a failed run says why; that path was the only way
to diagnose runs #25 to #28. Run #29 started on Xwayland, so its terminal is a
plain shell.

### The open BIOS failure from run #14

Run #14's first BIOS attempt never reached the greeter: 69 captures over 600 s,
none with readable greeter text, and a `debian login:` prompt on the serial
console. The job passed when it was rerun (that summary is committed as
`run-14-bios-summary.txt`), and every BIOS boot since has reached the greeter,
including this one (its summary is committed below); run #18's BIOS test failed
only on its OCR reading of `wayland`, and run #22's UEFI test missed the greeter
once. The failure is still open: the serial console does not carry the journal,
so there is no record of whether SDDM ran. The failed summary is committed as
`run-14-bios-attempt-1-summary.txt`.

### Reproducibility

Runs #14 to #17 had the same 549-package manifest and the same size, 496,089,540
bytes, but four different hashes. Runs #18 to #29 have 564 packages; runs #21 and
#29 both are 508,628,992 bytes and have different hashes. The GRUB menu embeds the
build time (`Built: 2026-12-10 04:01:01` on this image), which differs per build,
and two runs of the same commit still differ by a few KiB. The image is not
byte-reproducible; whether the timestamp and the build time are the only
differences is not tested, and nothing here depends on it. Each summary names the
hash that its own machine booted.

## What the run proved

- SDDM rendered the `maui` greeter with the **Freebuff Desktop** session selected.
- The Freebuff shell rendered: the top panel with the product name, clock and date,
  the Apps button, the welcome card and the desktop background.
- The shell window has no title bar: the top-left 200x20 px of `08-shell.png` is
  the dark panel (mean brightness 0.126099).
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
| `07-splash.png` | The brightest text-free frame before the greeter: the `spinfinity` splash, `frame-009` on BIOS and `frame-011` on UEFI, mean brightness 0.303. |
| `01-greeter.png` | The frame that matched the greeter text: session "Freebuff Desktop", tile "DEBIAN LIVE USER", prompt "Select your user and enter password". |
| `08-shell.png` | The frame that matched the shell panel text: "Freebuff OS", clock, date, "Apps", "Welcome" card, and the dark panel at the very top of the screen. |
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
- The title bar is judged by pixels, not by OCR: the mean brightness of the
  top-left 200x20 px must be at most 0.5 (run #24 proved the check fails a real
  bar; run #29 passed a frame without one). Before run #24 the check read the
  title text with tesseract and never saw the light grey text, so run #22 passed a
  frame that still had the bar; the pixel check replaced it.

## What is committed here

`run-29-bios-summary.txt` and `run-29-uefi-summary.txt` are the exact
`summary.txt` files from this run's artifacts. `run-21-*`, `run-17-*` and
`run-14-*` are kept as history: run #21 is the previous full record, run #14's two
summaries are the evidence for the open BIOS failure above, and run #17 is the
record before the shell existed.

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
- The shell runs on Xwayland (Decision 55). The boot test proves that the top
  strip of the frame is dark and that the shell and the terminal both render; it
  measures one 200x20 px patch, not the decoration state, and it does not measure
  which window is on top.
- The GRUB menu can fall between samples or be misread: the run then writes no
  `00-grub.png` and an INFO line, so the menu is not claimed.
- One BIOS boot did not start the greeter (above), and the journal of that boot was
  not captured, so its cause is unknown.
