#!/bin/bash
# koictl.sh — runs the Koi wallpaper and remembers where it should be on.
#
#   status [ws]        print on|off for a workspace (default: the active one)
#   on|off|toggle [ws] pin the pond on or off for one workspace
#   all on|off|toggle  set every workspace at once (toggle flips what the
#                      workspace you are on shows) and drop the per-workspace pins
#   apply [ws]         make koi run exactly when that workspace wants it
#   autostart          apply, for login
#
# A workspace's answer is its pin if it has one, else the default (on, unless
# the `off` flag exists). Koi is one surface on every workspace, so "off here"
# means the process is stopped while you are there and started again elsewhere.
set -u
bin=${KOI_BIN:-$HOME/.local/bin/koi}
args=${KOI_ARGS---size 480 --fps 60}
name=$(basename "$bin")
dir=${XDG_STATE_HOME:-$HOME/.local/state}/omarchy-koi
flag=$dir/off          # exists = default off
pins=$dir/ws           # one file per pinned workspace, containing on or off

running() { pgrep -u "$UID" -x -- "$name" >/dev/null; }

usage() { echo "usage: ${0##*/} status|on|off|toggle [ws] | all on|off|toggle | apply [ws] | autostart" >&2; exit 2; }

# A workspace id is an integer; special workspaces are negative. Anything else
# never reaches a file name.
valid_ws() { [[ ${1:-} =~ ^-?[0-9]{1,9}$ ]]; }

active_ws() {
  hyprctl activeworkspace -j 2>/dev/null | sed -n 's/^ *"id": *\(-\?[0-9]*\),\?$/\1/p' | head -1
}

# Sets $ws from the argument or the active workspace.
pick_ws() {
  ws=${1:-$(active_ws)}
  valid_ws "$ws" || { echo "no valid workspace (${1:-active})" >&2; exit 2; }
}

wants() {
  local pin
  pin=$(cat -- "$pins/$1" 2>/dev/null)
  case $pin in
    on|off) echo "$pin" ;;
    *) [ -e "$flag" ] && echo off || echo on ;;
  esac
}

pin() { mkdir -p -- "$pins" && printf '%s\n' "$2" > "$pins/$1"; }

start() {
  running && return 0
  [ -x "$bin" ] || { echo "koi not found at $bin" >&2; return 1; }
  # shellcheck disable=SC2086  # args are deliberately split into words
  setsid "$bin" $args >/dev/null 2>&1 < /dev/null &
}

stop() { pkill -u "$UID" -x -- "$name"; return 0; }

# After changing a workspace's setting, koi follows the workspace you are on,
# not the one that was edited.
apply_here() {
  local here
  here=$(active_ws)
  valid_ws "$here" || here=$1
  apply "$here"
}

apply() {
  if [ "$(wants "$1")" = on ]; then start; else stop; fi
}

set_all() {
  rm -rf -- "$pins"
  if [ "$1" = off ]; then mkdir -p -- "$dir" && : > "$flag"; else rm -f -- "$flag"; fi
}

cmd=${1:-}; [ $# -gt 0 ] && shift
case $cmd in
  status) pick_ws "${1:-}"; wants "$ws" ;;
  on|off) pick_ws "${1:-}"; pin "$ws" "$cmd"; apply_here "$ws" ;;
  toggle)
    pick_ws "${1:-}"
    if [ "$(wants "$ws")" = on ]; then pin "$ws" off; else pin "$ws" on; fi
    apply_here "$ws" ;;
  all)
    sub=${1:-}; pick_ws "${2:-}"
    case $sub in
      on|off) set_all "$sub" ;;
      toggle) if [ "$(wants "$ws")" = on ]; then set_all off; else set_all on; fi ;;
      *) usage ;;
    esac
    apply_here "$ws" ;;
  apply) pick_ws "${1:-}"; apply "$ws" ;;
  autostart) pick_ws ""; apply "$ws" ;;
  *) usage ;;
esac
