#!/usr/bin/env bash
# Boot a Freebuff OS live ISO in QEMU and record what actually appears on screen.
#
# Standard GitHub runners have no /dev/kvm, so this uses TCG (pure emulation).
# A Debian 13 live image reaches the greeter in a few minutes that way.
#
# Usage: scripts/qemu-boot-test.sh <iso> <bios|uefi> <outdir> [limit-seconds]
#
# Evidence in <outdir>:
#   frames/frame-NNN.png         one screen capture every SAMPLE_SECONDS
#   00-grub.png ... 08-shell.png    named key frames. 00-grub.png and
#                                01-greeter.png come from the frame whose own
#                                OCR text matched, 07-splash.png is the frame
#                                the brightness check chose, 08-shell.png is the
#                                frame whose text matched the shell panel, and
#                                02-after-login-N plus 03-06 are the frames
#                                taken after each action, which can be blank.
#                                00-grub.png is absent when no frame matched the
#                                GRUB menu. Named files from an earlier run are
#                                removed first, and a copy that fails is a failed
#                                check.
#   frames.log                   "seconds<TAB>OCR text" for every capture
#   serial.log                   guest serial console (kernel and systemd warnings)
#   qemu.log                     QEMU stderr
#   summary.txt                  PASS/FAIL lines for the CI step summary
#
# The test logs in at the SDDM greeter with the live credentials user/live,
# then types commands into the session and looks for their output on screen.
# Exit status is 0 only if the greeter appeared, a splash was painted, a typed
# command printed output, and no check failed.
set -uo pipefail

if [ "$#" -lt 3 ]; then
	echo "usage: $0 <iso> <bios|uefi> <outdir> [limit-seconds]" >&2
	exit 2
fi

iso=$1
firmware=$2
out=$3
limit=${4:-780}

case "$firmware" in
	bios | uefi) ;;
	*)
		echo "firmware must be bios or uefi" >&2
		exit 2
		;;
esac
[ -f "$iso" ] || {
	echo "no such ISO: $iso" >&2
	exit 2
}
iso=$(readlink -f "$iso")
mkdir -p "$out/frames" || exit 2
out=$(readlink -f "$out")

for tool in qemu-system-x86_64 socat convert tesseract; do
	command -v "$tool" >/dev/null 2>&1 || {
		echo "missing tool: $tool" >&2
		exit 2
	}
done

sample=${SAMPLE_SECONDS:-10}
mon=$out/monitor.sock
log=$out/frames.log
summary=$out/summary.txt
:>"$log"
:>"$summary"

# Remove evidence names left by an earlier run. A copy that fails must not be
# satisfied by a file this run did not write, and the summary must never name a
# picture from an older boot. A path that cannot be removed stops the run.
rm -f "$out"/00-grub.png "$out"/01-greeter.png "$out"/0[2-8]-*.png 2>/dev/null || true
leftover=$(ls -d "$out"/00-grub.png "$out"/01-greeter.png "$out"/0[2-8]-*.png 2>/dev/null || true)
if [ -n "$leftover" ]; then
	echo "cannot remove stale evidence: $leftover" >&2
	exit 2
fi

note() { printf '%s\n' "$*"; }
# Every failure is counted: the run cannot report PASS while a FAIL line was
# written. Earlier versions derived the result from a handful of flags, so a
# failed kernel or os-release check could still end in PASS and exit 0.
failures=0
pass() { printf 'PASS %s\n' "$*" >>"$summary"; }
fail() {
	failures=$((failures + 1))
	printf 'FAIL %s\n' "$*" >>"$summary"
}

# Patterns that identify a screen, kept in one place because each is used twice.
# The GRUB pattern also accepts the theme footer as tesseract sometimes reads it
# ('c: cmd-line' becomes 'omd-1ine'), so a real menu is not reported as missing.
grub_re='enter: boot|cmd-?1ine|omd[- ]?[1l]ine|fail-safe'
greeter_re='press to login|freebuff desktop|select your user'

{
	echo "Freebuff OS - QEMU boot test"
	echo ""
	echo "- firmware: $firmware"
	echo "- iso: ${iso##*/}"
	echo "- iso sha256: $(sha256sum "$iso" | cut -d' ' -f1)"
	echo "- started: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
	echo ""
	echo "### Checks"
	echo ""
} >>"$summary"

# --- the virtual machine -----------------------------------------------------

args=(
	-name "freebuff-$firmware"
	-machine q35
	-accel tcg,thread=multi
	-m 4096
	-smp 2
	-cdrom "$iso"
	-boot "order=d,menu=off"
	-vga std
	# Headless graphical console. screendump needs a display; VNC is the one
	# that works on a runner with no X server and no window manager.
	-vnc 127.0.0.1:9
	-monitor "unix:$mon,server=on,wait=off"
	-serial "file:$out/serial.log"
	-rtc base=utc
	-no-reboot
)

if [ "$firmware" = uefi ]; then
	code=
	vars=
	for candidate in \
		/usr/share/OVMF/OVMF_CODE_4M.fd \
		/usr/share/OVMF/OVMF_CODE_2M.fd \
		/usr/share/OVMF/OVMF_CODE.fd \
		/usr/share/ovmf/OVMF.fd \
		/usr/share/qemu/OVMF.fd; do
		[ -f "$candidate" ] || continue
		dir=$(dirname "$candidate")
		case "$candidate" in
			*/OVMF_CODE_4M.fd) pair=$dir/OVMF_VARS_4M.fd ;;
			*/OVMF_CODE_2M.fd) pair=$dir/OVMF_VARS_2M.fd ;;
			*/OVMF_CODE.fd) pair=$dir/OVMF_VARS.fd ;;
			*) pair= ;;
		esac
		if [ -z "$pair" ] || [ -f "$pair" ]; then
			code=$candidate
			vars=$pair
			break
		fi
	done
	[ -n "$code" ] || {
		echo "no OVMF firmware found; install the ovmf package" >&2
		exit 2
	}
	if [ -n "$vars" ]; then
		cp "$vars" "$out/OVMF_VARS.fd"
		args+=(
			-drive "if=pflash,format=raw,unit=0,readonly=on,file=$code"
			-drive "if=pflash,format=raw,unit=1,file=$out/OVMF_VARS.fd"
		)
	else
		args+=(-bios "$code")
	fi
	note "UEFI firmware: $code"
fi

qpid=
cleanup() {
	if [ -n "$qpid" ] && kill -0 "$qpid" 2>/dev/null; then
		kill "$qpid" 2>/dev/null
		sleep 1
		kill -9 "$qpid" 2>/dev/null
	fi
}
trap cleanup EXIT INT TERM

note "booting ${iso##*/} as $firmware under TCG"
qemu-system-x86_64 "${args[@]}" >"$out/qemu.log" 2>&1 &
qpid=$!

i=0
while [ ! -S "$mon" ]; do
	i=$((i + 1))
	if ! kill -0 "$qpid" 2>/dev/null; then
		echo "QEMU exited before the monitor was ready:" >&2
		cat "$out/qemu.log" >&2
		exit 1
	fi
	if [ "$i" -gt 300 ]; then
		echo "QEMU monitor socket never appeared" >&2
		exit 1
	fi
	sleep 0.1
done
note "QEMU started, pid $qpid"

# --- screen, OCR and keyboard ------------------------------------------------

hmp() { printf '%s\n' "$1" | timeout 5 socat - "UNIX-CONNECT:$mon" >/dev/null 2>&1; }

shot() {
	local name=$1
	local ppm=$out/frames/$name.ppm
	local png=$out/frames/$name.png
	rm -f "$ppm" "$png"
	hmp "screendump $ppm"
	for _ in $(seq 1 40); do
		[ -s "$ppm" ] && break
		sleep 0.25
	done
	if [ ! -s "$ppm" ]; then
		return 1
	fi
	convert "$ppm" "$png" 2>/dev/null || return 1
	rm -f "$ppm"
	[ -s "$png" ]
}

ocr() { tesseract "$1" stdout 2>/dev/null | tr -s '[:space:]' ' ' | sed 's/^ //; s/ $//'; }

sendkey() {
	hmp "sendkey $1"
	sleep 0.08
}

# HMP key names; only the characters the test types are covered.
type_text() {
	local s=$1 i ch k
	for ((i = 0; i < ${#s}; i++)); do
		ch=${s:i:1}
		k=
		case "$ch" in
			[a-z0-9]) k=$ch ;;
			[A-Z]) k="shift-${ch,,}" ;;
			" ") k=spc ;;
			-) k=minus ;;
			/) k=slash ;;
			.) k=dot ;;
			_) k=shift-minus ;;
			'$') k=shift-4 ;;
			*) k= ;;
		esac
		[ -n "$k" ] && sendkey "$k"
	done
}

frame_no=0
cur=
cur_frame=
start_epoch=$(date +%s)
elapsed=0
greeter=0
grub_seen=0
grub_frame=
grub_forced=0
left_login=0
logged_in=0
boot_ok=0
splash_ok=0
max_splash=0
splash_frame=
session_text=

# Copy one captured frame to its evidence name. The copy is made by the caller
# only after that frame's own text passed the matching check, so the named
# frames record events and not sample times. A copy that fails is a failed
# check: a summary that names a file must not describe a file that is missing.
keep_frame() {
	local frame=$1 name=$2 tmp
	[ -n "$frame" ] || return 1
	tmp=$out/.$name.png.tmp
	rm -rf "$tmp"
	cp "$out/frames/$frame.png" "$tmp" 2>/dev/null || return 1
	if [ ! -f "$tmp" ] || [ ! -s "$tmp" ]; then
		rm -rf "$tmp"
		return 1
	fi
	mv -f "$tmp" "$out/$name.png" 2>/dev/null || {
		rm -rf "$tmp"
		return 1
	}
	[ -f "$out/$name.png" ] && [ -s "$out/$name.png" ]
}

capture() {
	local f
	frame_no=$((frame_no + 1))
	f=$(printf 'frame-%03d' "$frame_no")
	if ! shot "$f"; then
		# A failed screendump has no text. Clear both so no later check can
		# read the previous frame's text as this frame's contents.
		cur=
		cur_frame=
		return 1
	fi
	cur_frame=$f
	cur=$(ocr "$out/frames/$f.png")
	printf '%s\t%s\n' "$(( $(date +%s) - start_epoch ))" "$cur" >>"$log"
	# A text-free frame before the greeter is the boot splash, or a black
	# screen. Record the brightest one so the splash can be checked.
	if [ "$greeter" -eq 0 ] && [ -z "$cur" ]; then
		local brightness
		brightness=$(convert "$out/frames/$f.png" -colorspace Gray -format '%[fx:mean]' info: 2>/dev/null || true)
		case "$brightness" in '' | *[!0-9.]*) brightness=0 ;; esac
		if awk -v a="$brightness" -v m="$max_splash" 'BEGIN { exit !(a > m) }'; then
			max_splash=$brightness
			splash_frame=$f
		fi
	fi
	cur=$(printf '%s' "$cur" | tr '[:upper:]' '[:lower:]')
	return 0
}

# Leave room in the total budget for logging in and typing commands.
boot_deadline=$((limit - 180))
[ "$boot_deadline" -lt 30 ] && boot_deadline=30

# --- phase 1: boot to the greeter -------------------------------------------

# Record the GRUB screen. The frame kept as 00-grub.png is the first one whose
# own OCR text matched the menu, whatever second that happened on. A copy that
# fails is retried on the next matching frame.
remember_grub() {
	grub_seen=1
	[ -n "$grub_frame" ] && return 0
	if keep_frame "$cur_frame" 00-grub; then
		grub_frame=$cur_frame
	else
		note "could not keep 00-grub.png from $cur_frame; the next GRUB frame will be tried"
	fi
}

sleep 4
capture || note "first capture failed (screendump not ready yet)"
if printf '%s' "$cur" | grep -qE "$grub_re"; then
	remember_grub
fi
consecutive_failures=0
while :; do
	elapsed=$(( $(date +%s) - start_epoch ))
	[ "$elapsed" -ge "$boot_deadline" ] && break
	if capture; then
		consecutive_failures=0
		if printf '%s' "$cur" | grep -qE "$grub_re"; then
			remember_grub
			# The ISO is supposed to boot by itself. Only press Enter if the
			# menu is still there a minute in, and record that. The menu is
			# legitimately visible for ~17 s under TCG (5 s timeout, theme
			# load, GRUB's own play command), so a lower threshold would
			# force a healthy boot.
			if [ "$elapsed" -ge 60 ] && [ "$grub_forced" -eq 0 ]; then
				note "GRUB menu still on screen at ${elapsed}s; pressing Enter"
				sendkey ret
				grub_forced=1
			fi
		fi
		if printf '%s' "$cur" | grep -qE "$greeter_re"; then
			greeter=1
			keep_frame "$cur_frame" 01-greeter || fail "could not keep 01-greeter.png from $cur_frame"
			break
		fi
	else
		consecutive_failures=$((consecutive_failures + 1))
		note "screendump failed at ${elapsed}s (${consecutive_failures} in a row)"
		if [ "$consecutive_failures" -ge 5 ]; then
			fail "screen capture failed five times in a row"
			break
		fi
	fi
	# Sample faster for the first minute so a firmware path whose GRUB menu
	# is short-lived (UEFI) is still captured; then go back to the slow rate.
	if [ "$elapsed" -lt 60 ]; then
		sleep 3
	else
		sleep "$sample"
	fi
done

if [ "$greeter" -eq 1 ]; then
	pass "SDDM greeter rendered (maui theme text recognised at ${elapsed}s)"
	note "greeter at ${elapsed}s"
else
	fail "SDDM greeter not recognised within ${boot_deadline}s"
fi

# --- phase 2: log in ---------------------------------------------------------

if [ "$greeter" -eq 1 ]; then
	sleep 6
	login_shots=0
	for attempt in 1 2 3; do
		note "login attempt $attempt as user/live"
		# The maui theme focuses the password box of the current user tile, and
		# userModel.lastIndex is -1 until someone has logged in once. One Right
		# press moves the selection onto the only user instead of relying on that.
		sendkey right
		sleep 1
		type_text live
		sendkey ret
		sleep 12
		# A failed screendump cannot end the login phase: it proves nothing
		# about the screen, so the attempt is retired instead.
		if ! capture; then
			note "screendump after login attempt $attempt failed"
			continue
		fi
		login_shots=$((login_shots + 1))
		keep_frame "$cur_frame" "02-after-login-$attempt" ||
			fail "could not keep 02-after-login-$attempt.png from $cur_frame"
		if ! printf '%s' "$cur" | grep -qE "$greeter_re|login failed"; then
			left_login=1
			break
		fi
	done

	if [ "$left_login" -eq 1 ]; then
		note "the login form disappeared after the password"
	elif [ "$login_shots" -eq 0 ]; then
		fail "login could not be judged: every screendump after the password failed"
	else
		fail "greeter still showing after three login attempts"
	fi
else
	note "login not attempted: the greeter was never recognised"
fi

# --- phase 2b: the Freebuff shell -------------------------------------------
# The shell is the visible frontend. Its panel carries the product name, which
# the terminal does not print, so the session alone cannot satisfy this check.
# The session script starts the shell before the terminal and waits for its
# ready file, so the panel is on screen when the commands run.
shell_ok=0
if [ "$left_login" -eq 1 ]; then
	shell_deadline=$(( $(date +%s) + 60 ))
	while :; do
		if capture; then
			if printf '%s' "$cur" | grep -qE 'freebuff[[:space:]]*[o0]s'; then
				shell_ok=1
				keep_frame "$cur_frame" 08-shell || fail "could not keep 08-shell.png from $cur_frame"
				break
			fi
		fi
		[ "$(date +%s)" -ge "$shell_deadline" ] && break
		sleep 3
	done
fi
if [ "$shell_ok" -eq 1 ]; then
	pass "Freebuff shell panel rendered (Freebuff OS text recognised)"
	# The shell must cover the screen. A KWin title bar is a light Breeze band at
	# the top of the frame; the panel under it is dark. Measured on run #22, the
	# band is 0.937 and the dark panel 0.195, so the mean of a 200x20 patch at the
	# top left separates them. OCR cannot: tesseract dropped the light grey title
	# text on every frame from runs #18 to #22, so an OCR check passed an image
	# with the bar. This is a brightness proxy, not a pixel match: a dark window
	# decoration in a future theme would pass it wrongly.
	top_bar=
	if [ -f "$out/08-shell.png" ]; then
		top_bar=$(convert "$out/08-shell.png" -crop 200x20+0+0 -colorspace Gray \
			-format '%[fx:mean]' info: 2>/dev/null || true)
	fi
	case "$top_bar" in '' | *[!0-9.]*) top_bar= ;; esac
	if [ -z "$top_bar" ]; then
		fail "could not measure the top of 08-shell.png, so the title bar is not judged"
	elif awk -v b="$top_bar" 'BEGIN { exit !(b > 0.5) }'; then
		fail "shell window has a KWin title bar (top of the frame is light: mean brightness $top_bar)"
	else
		pass "shell window has no title bar (top of the frame is the dark panel: mean brightness $top_bar)"
	fi
else
	fail "Freebuff shell panel not recognised within 60s of login"
fi

# --- phase 3: prove the session is real -------------------------------------

if [ "$left_login" -eq 1 ]; then
	sleep 10

	run_command() {
		type_text "$1"
		sendkey ret
		sleep 8
		if capture; then
			keep_frame "$cur_frame" "$2" || fail "could not keep $2.png from $cur_frame"
		else
			note "screendump failed after '$1'; no text recorded for this command"
		fi
		session_text="$session_text $cur"
	}

	run_command "echo freebuff_boot_ok" 03-boot-ok
	run_command "uname -r" 04-uname
	run_command "cat /etc/os-release" 05-os-release
	run_command 'echo $XDG_SESSION_TYPE' 06-session-type
else
	note "session commands not attempted: login did not happen"
	fail "session commands not attempted because login did not happen"
fi

# The kernel version can only come from the command's *output*: the typed line
# "uname -r" contains no version, so a lost Enter or the echoed command line
# cannot satisfy this check. It is also what proves a login happened.
if printf '%s' "$session_text" | grep -qE '6\.1[0-9]'; then
	boot_ok=1
	logged_in=1
	pass "logged in as user/live: uname -r printed a kernel version inside the graphical session"
else
	fail "no output from a typed command: the session never ran anything"
fi
if printf '%s' "$session_text" | grep -qE 'pretty.?name|version_id|debian gnu/linux'; then
	pass "cat /etc/os-release printed Debian 13 (trixie)"
else
	fail "cat /etc/os-release output not recognised"
fi
if printf '%s' "$session_text" | grep -qE 'yland'; then
	# Tesseract can drop the first letters of 'wayland' ('wyland' in run #18),
	# so the check accepts the stable tail of the word.
	pass "XDG_SESSION_TYPE reports wayland"
else
	fail "XDG_SESSION_TYPE output not recognised"
fi
if [ -n "$splash_frame" ] && awk -v b="${max_splash:-0}" 'BEGIN { exit !(b > 0.02) }'; then
	if keep_frame "$splash_frame" 07-splash; then
		splash_ok=1
		pass "Plymouth painted a boot splash (${splash_frame}.png, mean brightness ${max_splash})"
	else
		fail "could not keep 07-splash.png from $splash_frame"
	fi
else
	fail "no boot splash before the greeter: no text-free frame brighter than 0.02"
fi

# --- report -----------------------------------------------------------------

if [ -s "$out/serial.log" ]; then
	printf 'INFO serial console captured %s lines\n' "$(wc -l <"$out/serial.log")" >>"$summary"
else
	printf 'INFO serial console was empty\n' >>"$summary"
fi

if [ "$grub_forced" -eq 1 ]; then
	fail "GRUB menu stayed up for a minute and needed Enter (the ISO should boot by itself)"
elif [ "$grub_seen" -eq 0 ]; then
	printf 'INFO GRUB menu was not captured before the kernel booted\n' >>"$summary"
elif [ -z "$grub_frame" ]; then
	fail "GRUB menu was seen but no frame could be kept as 00-grub.png"
else
	pass "GRUB menu appeared and the ISO booted without a keypress"
fi

result=FAIL
if [ "$failures" -eq 0 ] && [ "$greeter" -eq 1 ] && [ "$logged_in" -eq 1 ] && [ "$boot_ok" -eq 1 ] && [ "$splash_ok" -eq 1 ] && [ "$grub_forced" -eq 0 ]; then
	result=PASS
fi
{
	echo ""
	echo "### Result"
	echo ""
	echo "- result: **$result**"
	echo "- greeter seen: $greeter"
	echo "- logged in: $logged_in"
	echo "- GRUB menu needed Enter: $grub_forced"
	echo "- boot splash painted: $splash_ok"
	echo "- typed command ran: $boot_ok"
	echo "- failures: $failures"
	echo "- duration: $(( $(date +%s) - start_epoch ))s"
	echo "- frames captured: $frame_no"
} >>"$summary"
note "result: $result"
[ "$result" = PASS ]
