#!/bin/bash
# Tests for koictl.sh using a fake "koi" binary with a unique name. Touches no real state.
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d); trap 'pkill -u "$UID" -x "$name" 2>/dev/null; rm -rf "$tmp"' EXIT
name="koitest$$"
ln -s "$(command -v sleep)" "$tmp/$name"
export KOI_BIN="$tmp/$name" XDG_STATE_HOME="$tmp/state" KOI_ARGS=300
fail=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: want '$3' got '$2'"; fail=1; fi; }
ctl() { "$here/koictl.sh" "$@"; }
settle() { sleep 0.3; }

check "status when stopped" "$(ctl status)" off
ctl on; settle
check "on starts it" "$(ctl status)" on
ctl on; settle
check "on twice keeps one process" "$(pgrep -u "$UID" -cx "$name")" 1
ctl toggle; settle
check "toggle stops it" "$(ctl status)" off
check "off persists a flag" "$([ -e "$XDG_STATE_HOME/omarchy-koi/off" ] && echo yes || echo no)" yes
ctl autostart; settle
check "autostart respects the flag" "$(ctl status)" off
ctl toggle; settle
check "toggle starts it" "$(ctl status)" on
check "on clears the flag" "$([ -e "$XDG_STATE_HOME/omarchy-koi/off" ] && echo yes || echo no)" no
ctl off; settle; ctl on; ctl off; settle
check "off then on then off" "$(ctl status)" off
rm -rf "$XDG_STATE_HOME"; ctl autostart; settle
check "autostart starts when no flag" "$(ctl status)" on
ctl off; settle
KOI_BIN="$tmp/missing" ctl on 2>/dev/null; rc=$?
check "missing binary fails" "$rc" 1
check "unknown command fails" "$(ctl bogus >/dev/null 2>&1; echo $?)" 2
exit $fail
