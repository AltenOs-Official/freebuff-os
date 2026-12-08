# Boot-test evidence

Machine-readable record of the QEMU boot test of run
[#11](https://github.com/AltenOs-Official/freebuff-os/actions/runs/48152418868)
(commit `ab25f9a`), ISO SHA-256
`158a9f5000edf8a032aee0c7f874dd260adcdd95841fbb9adf87a20a3dfbf2f3`.

The harness boots the ISO under TCG, screenshots through the QEMU monitor every
~10 s, reads each frame with `tesseract`, logs in as `user`/`live` by sending real
key events, and types commands into the session.

## What is committed here

| File | Contents |
|---|---|
| `run-11-bios-summary.txt` | PASS/FAIL lines and the result block for the BIOS run: PASS, greeter at 99 s, splash painted, logged in, 15 frames, 170 s |
| `run-11-uefi-summary.txt` | The same for UEFI: PASS, greeter at 98 s, 16 frames, 167 s, and INFO for the uncaptured GRUB menu |

The screenshots are not committed: the two artifacts hold 568 KB of PNGs, and
artifacts are the right home for images that a rerun regenerates. Each run uploads
`boot-test-bios` and `boot-test-uefi` with `summary.txt`, `frames.log` (every
capture as `seconds<TAB>OCR text`), `serial.log`, `qemu.log` and
`frames/frame-NNN.png` (7-day retention). Run the harness locally
(`scripts/qemu-boot-test.sh <iso> bios <outdir>`) to reproduce them.

## What the screenshots in the artifacts show

| File in the artifact | What it shows |
|---|---|
| `00-grub.png` (captured at 10 s) | The GRUB menu with its theme loaded: "Live system (amd64)", the fail-safe entry, Utilities, and the `enter: boot` / `e: options` / `c: cmd-line` hint. The summary records that the ISO booted without a keypress. |
| `frames/frame-004.png` (27 s) | Plymouth's `spinfinity` splash: full-screen blue with the red spinner. Mean brightness 0.303, which is how the splash check passes. |
| `01-greeter.png` (99 s BIOS, 98 s UEFI) | SDDM with the `maui` theme: the session selector reads "Freebuff Desktop", the user tile "DEBIAN LIVE USER", the prompt "Select your user and enter password". |
| `05-os-release.png` | The `foot` terminal after `echo freebuff_boot_ok`, `uname -r` and `cat /etc/os-release`: `freebuff_boot_ok`, `6.12.121+deb13-amd64`, Debian 13 (trixie), `VERSION_ID="13"`, `BUILD_ID=20261208T202212Z`. The compositor is bare KWin: no wallpaper or panel exists yet. |
| `06-session-type.png` | The same terminal after `echo $XDG_SESSION_TYPE`: `wayland`. |

## What this evidence does not show

- No hardware: everything is QEMU TCG, so the times are emulation times.
- No KVM, no Secure Boot, no firmware or GPU.
- The splash and greeter are stock Plymouth and SDDM themes, not Freebuff designs.
- The desktop is the placeholder: KWin plus one `foot` window, with no shell, panel,
  wallpaper or installer.
