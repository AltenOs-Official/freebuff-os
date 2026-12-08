# Boot-test evidence

Machine-readable record of the QEMU boot test of run
[#12](https://github.com/AltenOs-Official/freebuff-os/actions/runs/48159800264)
(commit `8f0269d`), ISO SHA-256
`e3c9266ef5a52887fa13b3e0779e0201fc69e971df5cb036d1482a31233665fa`.

The harness boots the ISO under TCG, screenshots through the QEMU monitor every
~10 s (every 3 s until the greeter is found, so a short-lived GRUB menu is caught),
reads each frame with `tesseract`, logs in as `user`/`live` by sending real key
events, and types commands into the session. PASS requires zero FAIL lines; each
summary now carries a `failures:` count.

## What is committed here

| File | Contents |
|---|---|
| `run-12-bios-summary.txt` | BIOS result: PASS, 0 failures, greeter at 124 s, splash `frame-016` at brightness 0.303, 28 frames, 195 s |
| `run-12-uefi-summary.txt` | UEFI result: PASS, 0 failures, greeter at 93 s, splash `frame-014`, GRUB menu captured, 26 frames, 162 s |

The screenshots are not committed: the two artifacts hold ~2.6 MB of PNGs, and
artifacts are the right home for images that a rerun regenerates. Each run uploads
`boot-test-bios` and `boot-test-uefi` with `summary.txt`, `frames.log` (every
capture as `seconds<TAB>OCR text`), `serial.log`, `qemu.log`, `frames/frame-NNN.png`
and the named frames below (7-day retention). Run the harness locally
(`scripts/qemu-boot-test.sh <iso> bios <outdir>`) to reproduce them.

## Named frames in the artifacts

| File | What it shows |
|---|---|
| `00-grub.png` | The GRUB menu with its theme loaded: "Live system (amd64)", the fail-safe entry, Utilities, and the `enter: boot` / `e: options` / `c: cmd-line` hint. Captured on both firmwares in run #12. |
| `07-splash.png` | The brightest text-free frame before the greeter: Plymouth's `spinfinity` splash, full-screen blue with the red spinner, mean brightness 0.303. |
| `01-greeter.png` | SDDM with the `maui` theme: the session selector reads "Freebuff Desktop", the user tile "DEBIAN LIVE USER", the prompt "Select your user and enter password". |
| `05-os-release.png` | The `foot` terminal after `echo freebuff_boot_ok`, `uname -r` and `cat /etc/os-release`: `freebuff_boot_ok`, `6.12.121+deb13-amd64`, Debian 13 (trixie), `VERSION_ID="13"`, `BUILD_ID=20261208T210019Z`. The compositor is bare KWin: no wallpaper or panel exists yet. |
| `06-session-type.png` | The same terminal after `echo $XDG_SESSION_TYPE`: `wayland`. |

## What this evidence does not show

- No hardware: everything is QEMU TCG, so the times are emulation times.
- No KVM, no Secure Boot, no firmware or GPU.
- The splash and greeter are stock Plymouth and SDDM themes, not Freebuff designs.
- The desktop is the placeholder: KWin plus one `foot` window, with no shell, panel,
  wallpaper or installer.
