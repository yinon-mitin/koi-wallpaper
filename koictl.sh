#!/bin/bash
# koictl.sh status|on|off|toggle|autostart — runs the Koi wallpaper and remembers
# whether the user turned it off, so login autostart honours that choice.
set -u
bin=${KOI_BIN:-$HOME/.local/bin/koi}
args=${KOI_ARGS---size 480 --fps 60}
name=$(basename "$bin")
dir=${XDG_STATE_HOME:-$HOME/.local/state}/omarchy-koi
flag=$dir/off

running() { pgrep -u "$UID" -x -- "$name" >/dev/null; }

start() {
  running && return 0
  [ -x "$bin" ] || { echo "koi not found at $bin" >&2; return 1; }
  # shellcheck disable=SC2086  # args are deliberately split into words
  setsid "$bin" $args >/dev/null 2>&1 < /dev/null &
}

case ${1:-} in
  status) running && echo on || echo off ;;
  on) rm -f -- "$flag"; start ;;
  off) mkdir -p -- "$dir" && : > "$flag"; pkill -u "$UID" -x -- "$name"; exit 0 ;;
  toggle) if running; then exec "$0" off; else exec "$0" on; fi ;;
  autostart) [ -e "$flag" ] || start ;;
  *) echo "usage: ${0##*/} status|on|off|toggle|autostart" >&2; exit 2 ;;
esac
