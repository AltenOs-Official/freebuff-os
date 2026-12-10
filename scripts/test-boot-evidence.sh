#!/usr/bin/env bash
# Test the evidence rules of scripts/qemu-boot-test.sh without QEMU.
#
# The boot test is the only proof that the image boots, so its evidence path is
# tested on its own: stub QEMU, screendump, ImageMagick and tesseract feed the
# harness a scripted screen, and every named-frame rule is checked in seconds.
# CI runs this before the QEMU jobs, so a later edit to keep_frame() or to the
# GRUB pattern cannot pass review unnoticed.
#
# Usage: scripts/test-boot-evidence.sh
# Exit status: 0 when every scenario behaves as stated.

set -uo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
harness=$root/scripts/qemu-boot-test.sh

[ -f "$harness" ] || {
	echo "missing harness: $harness" >&2
	exit 2
}

work=$(mktemp -d)
# shellcheck disable=SC2064
trap "rm -rf '$work'" EXIT

mkdir -p "$work/bin" "$work/base"

# --- stubs ------------------------------------------------------------------

cat >"$work/bin/qemu-system-x86_64" <<'STUB'
#!/bin/bash
mon=
serial=
while [ $# -gt 0 ]; do
	case $1 in
		-monitor) mon=$2; shift 2 ;;
		-serial) serial=${2#file:}; shift 2 ;;
		*) shift ;;
	esac
done
[ -n "$serial" ] && printf 'fake serial line\n' >"$serial"
path=${mon#unix:}; path=${path%%,*}
python3 - "$path" <<'PY'
import os, socket, sys
p = sys.argv[1]
try: os.unlink(p)
except OSError: pass
s = socket.socket(socket.AF_UNIX)
s.bind(p); s.listen(16)
while True:
    c, _ = s.accept(); c.close()
PY
STUB

# One "screendump" writes the next scripted frame; the harness converts it.
cat >"$work/bin/socat" <<'STUB'
#!/bin/bash
IFS= read -r cmd
: "${STUB_STATE:?}"; : "${STUB_PLAN:?}"
case $cmd in
	screendump\ *)
		p=${cmd#screendump }
		n=$(cat "$STUB_STATE/n" 2>/dev/null || echo 0)
		n=$((n + 1))
		printf '%s\n' "$n" >"$STUB_STATE/n"
		f=$(printf '%s/%03d' "$STUB_PLAN" "$n")
		# An empty plan is a text-free screen: the file must still be non-empty,
		# because the harness treats an empty screendump as a failed one.
		if [ -f "$f" ]; then cp "$f" "$p"; [ -s "$p" ] || printf '\n' >>"$p"; fi
		;;
	sendkey\ *) printf '%s\n' "$cmd" >>"$STUB_STATE/keys" ;;
esac
exit 0
STUB

# Copy a PPM to PNG. A crop answers with STUB_TOP (the top-of-frame probe),
# any other -format call with STUB_BRIGHT (the splash probe).
cat >"$work/bin/convert" <<'STUB'
#!/bin/bash
src=$1
shift
for a in "$@"; do
	[ "$a" = "-crop" ] && { printf '%s' "${STUB_TOP:-0.19}"; exit 0; }
	[ "$a" = "-format" ] && { printf '%s' "${STUB_BRIGHT:-0.5}"; exit 0; }

done
cp "$src" "${!#}"
STUB

cat >"$work/bin/tesseract" <<'STUB'
#!/bin/bash
cat "$1"
STUB

chmod +x "$work/bin/"*

# --- scripted screens -------------------------------------------------------
# Frame numbers count screendumps, so 002 is the second capture and so on.

plan() { printf '%s' "$2" >"$work/base/$1"; }
plan 001 'SeaBIOS (version 1.16.3-debian-1.16.3-2)'
plan 002 "Debian GNU/Linux 13 (trixie) amd64 Advanced options for Debian GNU/Linux 13 (trixie) amd64 enter: boot, 'e': options, 'c': cmd-line"
plan 003 ''
plan 004 'Select your user and enter password Session: Freebuff Desktop'
plan 005 ''
plan 006 'Freebuff OS v0.1 Tue 9 Dec 17:20 Apps'
plan 007 'user@freebuff:~$ echo freebuff_boot_ok freebuff_boot_ok'
plan 008 'user@freebuff:~$ uname -r 6.12.121+deb13-amd64'
plan 009 'PRETTY_NAME="Debian GNU/Linux 13 (trixie)" VERSION_ID="13"'
# The OCR reading of 'wayland' from run #18.
plan 010 'wyland'

# The UEFI footer as tesseract read it in run #15.
printf '%s' 'Debian GNU/Linux 13 (trixie) amd64 options, omd-1ine' >"$work/uefi-002"
# A firmware screen with no GRUB text anywhere.
printf '%s' 'BdsDxe: loading Boot0001 "UEFI QEMU DVD-ROM" from PciRoot' >"$work/firmware-002"

run_case() {
	local name=$1 mode=${2:-} top
	local dir=$work/$name
	mkdir -p "$dir/out" "$dir/plan" "$dir/state"
	cp "$work/base/"* "$dir/plan/"
	case "$mode" in
		uefi) cp "$work/uefi-002" "$dir/plan/002" ;;
		nomatch)
			cp "$work/firmware-002" "$dir/plan/002"
			printf '%s' '' >"$dir/plan/003"
			;;
	esac
	: >"$dir/fake.iso"
	case "$mode" in
		stale) printf 'STALE GRUB FROM AN OLDER RUN\n' >"$dir/out/00-grub.png" ;;
		dangling)
			ln -s "$work/does-not-exist" "$dir/out/00-grub.png"
			ln -s "$work/does-not-exist" "$dir/out/01-greeter.png"
			ln -s "$work/does-not-exist" "$dir/out/07-splash.png"
			;;
		blocked) mkdir -p "$dir/out/00-grub.png" ;;
	esac
	# The top-of-frame probe: a dark panel by default, the light title bar in the
	# titlebar case, and an unreadable value in the nomeasure case.
	case "$mode" in
		titlebar) top=0.94 ;;
		nomeasure) top=bad ;;
		*) top=0.19 ;;
	esac
	PATH="$work/bin:$PATH" STUB_STATE="$dir/state" STUB_PLAN="$dir/plan" \
		STUB_BRIGHT=0.5 STUB_TOP="$top" bash "$harness" "$dir/fake.iso" bios "$dir/out" \
		>"$dir/run.log" 2>&1
	echo $? >"$dir/exit"
}

# Eight scenarios, each with its own output directory and frame counter.
run_case happy &
run_case stale stale &
run_case dangling dangling &
run_case uefi uefi &
run_case nomatch nomatch &
run_case blocked blocked &
run_case titlebar titlebar &
run_case nomeasure nomeasure &
wait

bad=0
check() {
	if eval "$2"; then
		printf 'ok   %s\n' "$1"
	else
		printf 'FAIL %s\n' "$1"
		bad=1
	fi
}

E=$work
echo "== happy path: each named frame comes from the capture it describes =="
check "exit 0" '[ "$(cat $E/happy/exit)" = 0 ]'
check "PASS with zero failures" 'grep -q "result: \*\*PASS\*\*" $E/happy/out/summary.txt && grep -q "failures: 0" $E/happy/out/summary.txt'
check "00-grub = frame-002" 'cmp -s $E/happy/out/00-grub.png $E/happy/out/frames/frame-002.png'
check "01-greeter = frame-004" 'cmp -s $E/happy/out/01-greeter.png $E/happy/out/frames/frame-004.png'
check "07-splash = frame-003" 'cmp -s $E/happy/out/07-splash.png $E/happy/out/frames/frame-003.png'
check "02-after-login-1 = frame-005" 'cmp -s $E/happy/out/02-after-login-1.png $E/happy/out/frames/frame-005.png'
check "08-shell = frame-006" 'cmp -s $E/happy/out/08-shell.png $E/happy/out/frames/frame-006.png'
check "shell check passed" 'grep -q "PASS Freebuff shell panel rendered" $E/happy/out/summary.txt'
check "no title bar check passed" 'grep -q "PASS shell window has no title bar" $E/happy/out/summary.txt'
check "no temporary files left" '[ -z "$(ls -A $E/happy/out | grep "\.tmp$")" ]'

echo "== a stale file is replaced, not trusted =="
check "exit 0" '[ "$(cat $E/stale/exit)" = 0 ]'
check "PASS" 'grep -q "result: \*\*PASS\*\*" $E/stale/out/summary.txt'
check "00-grub = frame-002" 'cmp -s $E/stale/out/00-grub.png $E/stale/out/frames/frame-002.png'
check "stale text is gone" '! grep -q STALE $E/stale/out/00-grub.png'

echo "== dangling symlinks from an earlier run are replaced =="
check "exit 0" '[ "$(cat $E/dangling/exit)" = 0 ]'
check "PASS" 'grep -q "result: \*\*PASS\*\*" $E/dangling/out/summary.txt'
check "00-grub is a regular file" '[ -f $E/dangling/out/00-grub.png ] && [ ! -L $E/dangling/out/00-grub.png ]'
check "00-grub = frame-002" 'cmp -s $E/dangling/out/00-grub.png $E/dangling/out/frames/frame-002.png'

echo "== the GRUB pattern accepts the OCR reading of the footer =="
check "exit 0" '[ "$(cat $E/uefi/exit)" = 0 ]'
check "PASS" 'grep -q "result: \*\*PASS\*\*" $E/uefi/out/summary.txt'
check "00-grub = frame-002 (menu read as 'omd-1ine')" 'cmp -s $E/uefi/out/00-grub.png $E/uefi/out/frames/frame-002.png'

echo "== no menu, stale file present: INFO, no 00-grub.png, PASS =="
check "exit 0" '[ "$(cat $E/nomatch/exit)" = 0 ]'
check "PASS" 'grep -q "result: \*\*PASS\*\*" $E/nomatch/out/summary.txt'
check "INFO says the menu was not captured" 'grep -q "INFO GRUB menu was not captured" $E/nomatch/out/summary.txt'
check "stale 00-grub.png was removed" '[ ! -e $E/nomatch/out/00-grub.png ]'

echo "== a path that cannot be removed stops the run =="
check "exit 2" '[ "$(cat $E/blocked/exit)" = 2 ]'
check "explains the stale evidence" 'grep -q "cannot remove stale evidence" $E/blocked/run.log'
check "QEMU never started" '! grep -q "QEMU started" $E/blocked/run.log'

echo "== a light band at the top of the shell frame fails the run =="
check "exit 1" '[ "$(cat $E/titlebar/exit)" = 1 ]'
check "FAIL names the title bar" 'grep -q "FAIL shell window has a KWin title bar" $E/titlebar/out/summary.txt'
check "the panel still counts as rendered" 'grep -q "PASS Freebuff shell panel rendered" $E/titlebar/out/summary.txt'
check "result is FAIL" 'grep -q "result: \*\*FAIL\*\*" $E/titlebar/out/summary.txt'

echo "== a top that cannot be measured is a failure, not a pass =="
check "exit 1" '[ "$(cat $E/nomeasure/exit)" = 1 ]'
check "FAIL says the title bar was not judged" 'grep -q "FAIL could not measure the top of 08-shell.png" $E/nomeasure/out/summary.txt'
check "result is FAIL" 'grep -q "result: \*\*FAIL\*\*" $E/nomeasure/out/summary.txt'

echo "== result: $([ $bad -eq 0 ] && echo ALL-OK || echo SOME-FAILED) =="
exit $bad
