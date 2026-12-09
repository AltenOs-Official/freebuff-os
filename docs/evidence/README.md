# Boot-test evidence and run record

The single record of the current Freebuff OS image and its boot test. A green run
replaces this file; what each run taught stays in
[`../phase-3-build-feasibility.md`](../phase-3-build-feasibility.md).

## Run #13

Workflow run [#13](https://github.com/AltenOs-Official/freebuff-os/actions/runs/48197434927),
commit `81d6dcf`, 9 December 2026.

| Field | BIOS | UEFI |
|---|---|---|
| Result | **PASS**, 0 failures | **PASS**, 0 failures |
| Job duration | 259 s | 246 s |
| Harness duration | 170 s | 205 s |
| Greeter recognised | 101 s | 134 s |
| Splash frame | `frame-014`, mean brightness 0.303051 | `frame-007`, mean brightness 0.303 |
| GRUB frame kept | `frame-001` (11 s) | `frame-003` (15 s) |
| GRUB needed a keypress | no | no |
| Frames captured | 25 | 29 |
| Serial console | 3 lines | 5 lines |

| Image | Value |
|---|---|
| File | `freebuff-os-v0.1-amd64.hybrid.iso` |
| Size | 496,089,540 bytes (473.1 MiB) |
| SHA-256 | `7cd34b6c24097578a578c89d192a8cb9da9591c9c1826a7e3f07c2c817c18d7d` |
| Packages | 549 |
| Kernel | `6.12.121+deb13-amd64` |
| Build job | 6 min 35 s (00:35:51 to 00:42:26 UTC) |

Both boot tests name that hash, so both firmwares booted the image above. The hash
differs from run #12 because the Plymouth hook changed between the builds, while
the size and the package count stayed the same. No run has shown that the same
inputs produce the same hash, and nothing here depends on that.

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
| `00-grub.png` | The frame whose own OCR text matched the GRUB menu: 11 s on BIOS (`frame-001`) and 15 s on UEFI (`frame-003`). Both show the Debian swirl, "Debian GNU/Linux 13 (trixie) amd64", "Built: 2026-12-09 00:37:14 UTC", the entries, "The highlighted entry will be executed automatically in 4s" (BIOS) or "2s" (UEFI), and `enter: boot, 'e': options, 'c': cmd-line`. The file is absent when no frame matched; the summary then carries an INFO line. |
| `07-splash.png` | The brightest text-free frame before the greeter: the `spinfinity` splash. |
| `01-greeter.png` | The frame that matched the greeter text: session "Freebuff Desktop", tile "DEBIAN LIVE USER", prompt "Select your user and enter password". |
| `02-login-1.png` | The frame 12 s after the password. On this run it is black: the screen sits between the greeter and the session. It shows that the form left, not that the session drew; the frames below carry that. |
| `03-boot-ok.png`, `04-uname.png`, `05-os-release.png`, `06-session-type.png` | The terminal after each typed command. `05` shows the chain `freebuff_boot_ok`, `6.12.121+deb13-amd64`, `PRETTY_NAME="Debian GNU/Linux 13 (trixie)"`, `BUILD_ID=20261209T0037142`. |
| `frames/frame-NNN.png` | Every capture; `frames.log` holds `seconds<TAB>OCR text` for each. |

## Test integrity

- A named frame is copied by the check that recognised that frame's own text, so
  no name describes a different screen (run #13; Decision 53).
- A failed screendump clears the OCR text and the frame id. The login phase
  retires that attempt, and if no capture after the password succeeds it fails
  with that cause instead of blaming the greeter (run #13).
- PASS requires zero FAIL lines (run #12).
- The login is credited only by `uname -r` output, never by the echoed command
  line.
- The splash is a brightness proxy - a text-free frame brighter than 0.02 - not a
  pixel match.

## What is committed here

`run-13-bios-summary.txt` and `run-13-uefi-summary.txt` are the exact
`summary.txt` files from each artifact.

The screenshots are not committed: the two artifacts hold about 2.6 MB of PNGs and
are the right home for images a rerun regenerates. Each run uploads
`boot-test-bios` and `boot-test-uefi` with `summary.txt`, `frames.log`, `serial.log`,
`qemu.log`, `frames/frame-NNN.png` and the named frames above (7-day retention),
plus the ISO (`freebuff-os-v0.1-amd64`, 3 days) and `build-log`. Run the harness
locally (`scripts/qemu-boot-test.sh <iso> bios <outdir>`) to reproduce them.

## What this evidence does not show

- No hardware: everything is QEMU TCG, so the times are emulation times.
- No KVM, no Secure Boot, no firmware or GPU.
- The splash and greeter are stock Plymouth and SDDM themes, and the GRUB theme
  carries the Debian logo; none of it is a Freebuff design.
- The desktop is the placeholder: KWin plus one `foot` window, with no shell, panel,
  wallpaper or installer.
