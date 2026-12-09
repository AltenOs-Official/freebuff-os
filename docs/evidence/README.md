# Boot-test evidence and run record

The single record of the current Freebuff OS image and its boot test. A new run
replaces this file; what each run taught stays in
[`../phase-3-build-feasibility.md`](../phase-3-build-feasibility.md).

## Run #17

Workflow run [#17](https://github.com/AltenOs-Official/freebuff-os/actions/runs/48215166596),
commit `837b8fe`, 9 December 2026.

| Field | BIOS | UEFI |
|---|---|---|
| Result | **PASS**, 0 failures | **PASS**, 0 failures |
| Job duration | 237 s | 237 s |
| Harness duration | 194 s | 174 s |
| Greeter recognised | 123 s | 104 s |
| Splash frame | `frame-018`, mean brightness 0.303051 | `frame-015`, mean brightness 0.303051 |
| GRUB frame kept | `frame-001` (5 s) | `frame-003` (17 s) |
| GRUB needed a keypress | no | no |
| Frames captured | 27 | 27 |
| Serial console | 3 lines | 5 lines |

| Image | Value |
|---|---|
| File | `freebuff-os-v0.1-amd64.hybrid.iso` |
| Size | 496,089,540 bytes (473.1 MiB) |
| SHA-256 | `c194bda70294fe25803f44b3be654b397b0be4588483cfd14db8eeac06b9d16d` |
| Packages | 549 |
| Kernel | `6.12.121+deb13-amd64` |
| Build job | 9 min 29 s (02:42:05 to 02:51:34 UTC), including the stub evidence test |

Both boot tests name that hash, so both firmwares booted the image above.

### The evidence test

`scripts/test-boot-evidence.sh` runs in the build job before the image is built
(step "Test boot-test evidence rules (stubs)", success in this run). It feeds the
harness a scripted screen through stub QEMU, screendump, convert and tesseract,
and checks six cases in about 80 s: the happy path, a stale `00-grub.png`, dangling
symlinks, the OCR-mangled GRUB footer, the no-menu INFO path, and a named path that
cannot be removed. Its rules are quoted under "Test integrity" below.

### The open BIOS failure from run #14

Run #14's first BIOS attempt never reached the greeter: 67 captures with no text
out of 69 over 600 s, with a `debian login:` prompt on the serial console. The job
passed when it was rerun (that summary is committed as `run-14-bios-summary.txt`),
and every BIOS boot since has passed, including this one (its summary is committed
below). The failure is still open: the serial console
does not carry the journal, so there is no record of whether SDDM ran. The failed
summary is committed as `run-14-bios-attempt-1-summary.txt`.

### Reproducibility

Runs #14 to #17 had the same 549-package manifest and the same size, 496,089,540
bytes, but four different hashes (`05e53739`, `f1a6cdb6`, `608a9fa6`, `c194bda7` -
prefixes). The GRUB menu embeds the build time (`Built: 2026-12-09 02:45:19 UTC`
on this image), which differs per build. The image is not byte-reproducible;
whether the timestamp is the only difference is not tested, and nothing here
depends on it. Each summary names the hash that its own machine booted.

## What the run proved

- SDDM rendered the `maui` greeter with the **Freebuff Desktop** session selected.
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
| `00-grub.png` | The frame whose own OCR text matched the GRUB menu: `frame-001` on BIOS (5 s) and `frame-003` on UEFI (17 s). Both show the Debian swirl, "Debian GNU/Linux 13 (trixie) amd64", the build time, the entries, the countdown and `enter: boot, 'e': options, 'c': cmd-line`. No other file is used. The file is absent when no frame matched; the summary then carries an INFO line. |
| `07-splash.png` | The brightest text-free frame before the greeter: the `spinfinity` splash, `frame-018` on BIOS and `frame-015` on UEFI, mean brightness 0.303. |
| `01-greeter.png` | The frame that matched the greeter text: session "Freebuff Desktop", tile "DEBIAN LIVE USER", prompt "Select your user and enter password". `frame-022` on both firmwares. |
| `02-after-login-1.png` | The frame 12 s after the password. On this run it is black (282 bytes) on both firmwares: the screen sits between the greeter and the session. The name says when the frame was taken, not what it shows; the frames below carry the session proof. |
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

## What is committed here

`run-17-bios-summary.txt` and `run-17-uefi-summary.txt` are the exact
`summary.txt` files from this run's artifacts. `run-14-bios-attempt-1-summary.txt`
is kept because it is the evidence for the open BIOS failure above, and
`run-14-bios-summary.txt` is the passing rerun that followed it.

The screenshots are not committed: the artifacts hold about 2.7 MB of PNGs and are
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
- The desktop is the placeholder: KWin plus one `foot` window, with no shell, panel,
  wallpaper or installer.
- The GRUB menu can fall between samples or be misread: the run then writes no
  `00-grub.png` and an INFO line, so the menu is not claimed. Run #15 shows that
  case.
- One BIOS boot did not start the greeter (above), and the journal of that boot was
  not captured, so its cause is unknown.
