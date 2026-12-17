#!/usr/bin/env bash
# Fast USB change monitor for the Echo Dot Crumpet on macOS (ioreg-based).
# Shows every USB device that appears/disappears, highlighting the three
# relevant VID:PIDs. Fast enough to catch the brief preloader blip at boot.
# Usage: ./usb-poll.sh [interval_seconds]   (default 0.2; Ctrl-C to stop)

set -u
INTERVAL="${1:-0.2}"

snapshot() {
  ioreg -rc IOUSBHostDevice -l 2>/dev/null | awk '
    /^\+-o/       { vid=""; pid="" }
    /"idVendor"/  { vid=$NF }
    /"idProduct"/ { pid=$NF }
    (vid!="" && pid!="") { printf "%04x:%04x\n", vid, pid; vid=""; pid="" }' \
  | grep -v '^0000:0000$' | sort -u
}

label() {
  case "$1" in
    0bb4:0c01) echo "<-- STOCK LK FASTBOOT  ready: run_crumpet_fastboot.py --check" ;;
    0e8d:0003) echo "<-- BROM download mode  bonus rescue path" ;;
    0e8d:2000) echo "<-- PRELOADER USB  (data path works!)" ;;
    *)         echo "" ;;
  esac
}

ts() { date +%H:%M:%S; }

prev="$(snapshot)"
echo "[$(ts)] monitoring USB every ${INTERVAL}s (Ctrl-C to stop)"
echo "       targets: 0bb4:0c01 fastboot / 0e8d:0003 BROM / 0e8d:2000 preloader"
echo "       baseline devices:"
if [ -n "$prev" ]; then printf '%s\n' "$prev" | sed 's/^/         /'; else echo "         (none)"; fi

while true; do
  cur="$(snapshot)"
  if [ "$cur" != "$prev" ]; then
    while IFS= read -r id; do
      [ -z "$id" ] && continue
      lab="$(label "$id")"
      if [ -n "$lab" ]; then printf '[%s]  + %s  %s\a\n' "$(ts)" "$id" "$lab"
      else printf '[%s]  + %s\n' "$(ts)" "$id"; fi
    done < <(comm -13 <(printf '%s\n' "$prev") <(printf '%s\n' "$cur"))
    while IFS= read -r id; do
      [ -z "$id" ] && continue
      printf '[%s]  - %s\n' "$(ts)" "$id"
    done < <(comm -23 <(printf '%s\n' "$prev") <(printf '%s\n' "$cur"))
    prev="$cur"
  fi
  sleep "$INTERVAL"
done
