#!/bin/bash
# Tests for koictl.sh with a fake koi binary (a symlink to sleep with a unique
# name) and a fake hyprctl. Touches no real state and no real koi.
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
name="koitest$$"
trap 'pkill -u "$UID" -x "$name" 2>/dev/null; rm -rf "$tmp"' EXIT
ln -s "$(command -v sleep)" "$tmp/$name"
mkdir "$tmp/bin"
cat > "$tmp/bin/hyprctl" <<'FAKE'
#!/bin/bash
printf '{\n    "address": "0x1",\n    "id": %s,\n    "name": "x"\n}\n' "$(cat "$FAKE_WS")"
FAKE
chmod +x "$tmp/bin/hyprctl"
export PATH="$tmp/bin:$PATH" FAKE_WS="$tmp/ws"
export KOI_BIN="$tmp/$name" XDG_STATE_HOME="$tmp/state" KOI_ARGS=300
echo 1 > "$FAKE_WS"
fail=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: want '$3' got '$2'"; fail=1; fi; }
ctl() { "$here/koictl.sh" "$@"; }
procs() { pgrep -u "$UID" -cx "$name"; }
settle() { sleep 0.3; }

check "default is on, nothing running yet" "$(ctl status)" on
ctl apply; settle
check "apply starts it" "$(procs)" 1
ctl apply; settle
check "apply twice keeps one process" "$(procs)" 1

ctl toggle; settle
check "toggle turns this workspace off" "$(ctl status)" off
check "and stops koi" "$(procs)" 0
check "other workspace unaffected" "$(ctl status 2)" on
ctl toggle; settle
check "toggle turns it back on" "$(ctl status)" on
check "and starts koi" "$(procs)" 1

ctl off 1; settle
echo 2 > "$FAKE_WS"; ctl apply; settle
check "moving to workspace 2 (on) starts koi" "$(procs)" 1
echo 1 > "$FAKE_WS"; ctl apply; settle
check "moving back to workspace 1 (off) stops koi" "$(procs)" 0
ctl on 1; settle
check "explicit workspace argument" "$(ctl status 1)" on
check "on 1 starts koi while on workspace 1" "$(procs)" 1

ctl off 3; settle
check "off for a workspace we are not on keeps koi running" "$(procs)" 1
check "that workspace is off" "$(ctl status 3)" off

ctl all toggle; settle
check "all toggle flips what you see here (on -> off) everywhere" "$(ctl status 1)$(ctl status 2)$(ctl status 3)" offoffoff
check "and stops koi" "$(procs)" 0
ctl all toggle; settle
check "all toggle again turns every workspace on" "$(ctl status 1)$(ctl status 2)$(ctl status 3)" ononon
check "overrides were cleared" "$(ls "$XDG_STATE_HOME/omarchy-koi/ws" 2>/dev/null | wc -l)" 0
check "koi runs" "$(procs)" 1

ctl all off; settle
check "all off" "$(ctl status 7)" off
check "all off persists the default" "$([ -e "$XDG_STATE_HOME/omarchy-koi/off" ] && echo yes || echo no)" yes
ctl on 2; settle
check "a pinned workspace beats the off default" "$(ctl status 2)$(ctl status 1)" onoff
ctl autostart; settle
check "autostart on workspace 1 (off) starts nothing" "$(procs)" 0
echo 2 > "$FAKE_WS"; ctl autostart; settle
check "autostart on workspace 2 (pinned on) starts koi" "$(procs)" 1
ctl all on; settle
check "all on restores default" "$(ctl status 9)" on

check "bad workspace id is rejected" "$(ctl on '../x' >/dev/null 2>&1; echo $?)" 2
check "bad workspace id wrote nothing" "$(ls "$XDG_STATE_HOME/omarchy-koi/ws" 2>/dev/null | grep -c x)" 0
check "negative (special) ids are accepted" "$(ctl on -98 >/dev/null 2>&1; echo $?)" 0
KOI_BIN="$tmp/missing" ctl apply 2>/dev/null; check "missing binary fails" "$?" 1
check "unknown command fails" "$(ctl bogus >/dev/null 2>&1; echo $?)" 2
exit $fail
