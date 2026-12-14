#!/bin/sh
# Trains at low priority, and stops on a macOS heat warning or a low battery.
# Usage: scripts/cool-train.sh <train.py> <log> <minutes> <parquet>... [--resume]
cd "$(dirname "$0")/.." || exit 1
script=$1; log=$2; shift 2
export OMP_NUM_THREADS=2
nice -n 19 bench/.venv/bin/python -u -W ignore "$script" "$@" > "$log" 2>&1 &
pid=$!
trap 'kill $pid 2>/dev/null' EXIT INT TERM
while kill -0 $pid 2>/dev/null; do
  sleep 15
  battery=$(pmset -g batt)
  percent=$(echo "$battery" | grep -oE '[0-9]+%' | tr -d %)
  if ! pmset -g therm | grep -q "No thermal warning"; then echo "Stopped: heat warning" >> "$log"; break; fi
  if echo "$battery" | grep -q "Battery Power" && [ "$percent" -lt 30 ]; then echo "Stopped: battery at $percent%" >> "$log"; break; fi
done
