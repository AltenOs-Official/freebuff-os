# Boot-test evidence and run record

The single record of the current Freebuff OS image and its boot test. A new run
replaces this file; what each run taught stays in
[`../phase-3-build-feasibility.md`](../phase-3-build-feasibility.md).

## Run #14

Workflow run [#14](https://github.com/AltenOs-Official/freebuff-os/actions/runs/48202296751),
commit `9885c47`, 9 December 2026.

| Field | BIOS (rerun) | UEFI |
|---|---|---|
| Result | **PASS**, 0 failures | **PASS**, 0 failures |
| Job duration | 221 s | 193 s |
| Harness duration | 195 s | 160 s |
| Greeter recognised | 124 s | 91 s |
| Splash frame | `frame-008`, mean brightness 0.303023 | `frame-008`, mean brightness 0.303051 |
| GRUB frame kept | `frame-001` (9 s) | `frame-002` (8 s) |
| GRUB needed a keypress | no | no |
| Frames captured | 28 | 26 |
| Serial console | 3 lines | 5 lines |

| Image | Value |
|---|---|
| File | `freebuff-os-v0.1-amd64.hybrid.iso` |
| Size | 496,089,540 bytes (473.1 MiB) |
| SHA-256 | `05e53739bebe7512696cfe3df066e8a1ede4b53d1b6e09f528a3199853403792` |
| Packages | 549 |
| Kernel | `6.12.121+deb13-amd64` |
| Build job | 7 min 36 s (01:09:02 to 01:16:38 UTC) |

Both boot tests name that hash, so both firmwares booted the image above.

### The first BIOS attempt failed

The BIOS job's first attempt never reached the greeter: 69 captures over 600 s
were text-free after the splash, and the serial console printed a `debian login:`
prompt, so the system was up but no greeter drew. The job failed with 5 FAIL
lines; its exact summary is committed as `run-14-bios-attempt-1-summary.txt`.

The job was rerun without any change, and the rerun passed (the figures above).
The cause is not diagnosed: the serial console does not carry the journal, so
there is no record of whether SDDM ran. One failed BIOS boot in the last six is
treated as an open intermittent defect, not as noise.

### Reproducibility

Runs #13 and #14 had the same 549-package manifest and the same size but
different hashes. The GRUB menu embeds the build time (`Built: 2026-12-09
01:11:15 UTC` on this image), which differs per build. The image is not
byte-reproducible; whether the timestamp is the only difference is not tested, and
nothing here depends on it. Each summary names the hash that its own machine
booted.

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
| `00-grub.png` | The frame whose own OCR text matched the GRUB menu: `frame-001` on BIOS (9 s) and `frame-002` on UEFI (8 s). Both show the Debian swirl, "Debian GNU/Linux 13 (trixie) amd64", the build time, the entries, the countdown, and `enter: boot, 'e': options, 'c': cmd-line`. The file is absent when no frame matched; the summary then carries an INFO line. |
| `07-splash.png` | The brightest text-free frame before the greeter: the `spinfinity` splash, `frame-008` on both. |
| `01-greeter.png` | The frame that matched the greeter text: session "Freebuff Desktop", tile "DEBIAN LIVE USER", prompt "Select your user and enter password". |
| `02-after-login-1.png` | The frame 12 s after the password. On this run it is black (282 bytes): the screen sits between the greeter and the session. The name says when the frame was taken, not what it shows; the frames below carry the session proof. |
| `03-boot-ok.png`, `04-uname.png`, `05-os-release.png`, `06-session-type.png` | The terminal after each typed command. `05` shows the chain `freebuff_boot_ok`, `6.12.121+deb13-amd64`, `PRETTY_NAME="Debian GNU/Linux 13 (trixie)"`, `BUILD_ID=20261209T011115Z`. |
| `frames/frame-NNN.png` | Every capture; `frames.log` holds `seconds<TAB>OCR text` for each. |

## Test integrity

- A named frame comes from the capture it describes. `00-grub.png` and
  `01-greeter.png` are the frames whose own text matched, `07-splash.png` is the
  frame the brightness check chose, and the rest are the frames taken after each
  action (Decision 53).
- A copy that fails is a FAIL line; the GRUB copy is retried on the next matching
  frame, and the run fails if no copy is kept. Before this rule, a dangling target
  still produced PASS with 0 failures (run #14).
- A failed screendump clears the OCR text and the frame id, and the login phase
  retires that attempt instead of judging a missing frame (run #13).
- PASS requires zero FAIL lines (run #12).
- The login is credited only by `uname -r` output, never by the echoed command
  line.
- The splash is a brightness proxy - a text-free frame brighter than 0.02 - not a
  pixel match.

## What is committed here

`run-14-bios-summary.txt`, `run-14-uefi-summary.txt` and
`run-14-bios-attempt-1-summary.txt` are the exact `summary.txt` files from the
artifacts.

The screenshots are not committed: the artifacts hold about 2.6 MB of PNGs and are
the right home for images a rerun regenerates. Each run uploads `boot-test-bios`
and `boot-test-uefi` with `summary.txt`, `frames.log`, `serial.log`, `qemu.log`,
`frames/frame-NNN.png` and the named frames above (7-day retention), plus the ISO
(`freebuff-os-v0.1-amd64`, 3 days) and `build-log`. Run the harness locally
(`scripts/qemu-boot-test.sh <iso> bios <outdir>`) to reproduce them.

## What this evidence does not show

- No hardware: everything is QEMU TCG, so the times are emulation times.
- No KVM, no Secure Boot, no firmware or GPU.
- The splash and greeter are stock Plymouth and SDDM themes, and the GRUB theme
  carries the Debian logo; none of it is a Freebuff design.
- The desktop is the placeholder: KWin plus one `foot` window, with no shell, panel,
  wallpaper or installer.
- One BIOS boot did not start the greeter (above), and the journal of that boot was
  not captured, so its cause is unknown.
