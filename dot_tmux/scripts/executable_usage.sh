#!/bin/sh
# CPU or RAM usage in percent, with one decimal, for tmux's status bar: usage.sh cpu|ram
# On Linux it reads /proc with shell builtins only, so a refresh costs one process per value,
# which matters on a slow machine such as a Raspberry Pi.
set -eu

# Sets result to numerator/denominator in percent with one decimal, from integers,
# without a command substitution, which would fork
percent() {
  tenths=$(((1000 * $1 + $2 / 2) / $2))
  result=$((tenths / 10)).$((tenths % 10))
}

# Busy share of the CPU time since the previous call, from /proc/stat's first line.
# The previous counters and result are kept in a state file; a call less than about
# a second after it (another tmux client) prints the previous result again.
linux_cpu() {
  state="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/tmux-usage-cpu-${LOGNAME:-$(id -u)}"
  read -r _ user nice system idle iowait irq softirq steal _ </proc/stat
  total=$((user + nice + system + idle + iowait + irq + softirq + steal))
  idle=$((idle + iowait))
  last_total=0 last_idle=0 last=
  if [ -r "$state" ]; then read -r last_total last_idle last <"$state" || :; fi
  elapsed=$((total - last_total))
  if [ -n "$last" ] && [ "$elapsed" -lt 100 ]; then
    printf '%s\n' "$last"
    return
  fi
  percent $((elapsed - (idle - last_idle))) "$elapsed"
  printf '%s %s %s\n' "$total" "$idle" "$result" >"$state"
  printf '%s\n' "$result"
}

# Memory in use: all of it but what the kernel can hand out without swapping
linux_ram() {
  while read -r key value _; do
    case $key in
      MemTotal:) total=$value ;;
      MemAvailable:) available=$value && break ;;
    esac
  done </proc/meminfo
  percent $((total - available)) "$total"
  printf '%s\n' "$result"
}

# Busy share of the CPU over one second: iostat's second sample
macos_cpu() {
  iostat -n0 -C -c 2 -w 1 | awk 'END { printf "%.1f\n", 100 - $3 }'
}

# Memory in use: active, inactive, speculative, wired and compressed pages but the
# purgeable and file-backed ones, out of all of them and the free ones (page size cancels out)
macos_ram() {
  vm_stat | awk -F: '{ gsub(/[ .]/, "", $2); pages[$1] = $2 } END {
    used = pages["Pages active"] + pages["Pages inactive"] + pages["Pages speculative"] \
      + pages["Pages wired down"] + pages["Pages occupied by compressor"] \
      - pages["Pages purgeable"] - pages["File-backed pages"]
    total = used + pages["Pages purgeable"] + pages["File-backed pages"] + pages["Pages free"]
    printf "%.1f\n", 100 * used / total
  }'
}

case ${1:-} in
  cpu | ram) ;;
  *)
    echo "usage: $0 cpu|ram" >&2
    exit 2
    ;;
esac
if [ -r /proc/stat ]; then "linux_$1"; else "macos_$1"; fi
