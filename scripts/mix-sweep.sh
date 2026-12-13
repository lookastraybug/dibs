#!/bin/zsh
# Scores offline mixes of me_solo and other_solo. Usage: mix-sweep.sh [folder] [threshold...]
set -euo pipefail
cd "${0:A:h}/.."
bench=.build/release/lockbench
session=${1:-recordings}
(( $# )) && shift
thresholds=(${@:-0.5})
out=$(mktemp -d "$session/sweep.XXXXXX")
echo "overlap level threshold own-WER leak kept"
for overlap in 0 0.25 0.5 1; do
  for level in -10 -5 0 5; do
    mix="$out/$overlap,$level.wav"
    $bench mix "$session/me_solo.m4a" "$session/other_solo.m4a" $overlap $level "$mix" > /dev/null
    for threshold in -1 $thresholds; do
      text="$out/$overlap,$level,$threshold.txt"
      log=$($bench run "$session/me_enroll.m4a" "$mix" $threshold "$text")
      result=$($bench score "$text" scripts/recording-a.txt scripts/recording-b.txt | awk '{print $(NF-1)}' | paste -sd' ' -)
      echo "$overlap $level $threshold $result $(grep -c ' keep ' <<< "$log" || true)/$(grep -c ' match ' <<< "$log")"
    done
  done
done
