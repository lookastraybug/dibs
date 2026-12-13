#!/bin/zsh
# Runs direction A on a quick session. Usage: real-check.sh [folder] [threshold]
set -euo pipefail
cd "${0:A:h}/.."
bench=.build/release/lockbench
session=${1:-recordings}
threshold=${2:-0.5}

find_clip() {
  local extension
  for extension in wav m4a mp3; do
    if [[ -f "$session/$1.$extension" ]]; then echo "$session/$1.$extension"; return; fi
  done
}
enroll=$(find_clip me_enroll)
solo=$(find_clip me_solo)
other=$(find_clip other_solo)
both=$(find_clip both)
natural=$(find_clip both_natural)
[[ -n $enroll && -n $solo ]] || { echo "Need me_enroll and me_solo in $session" >&2; exit 1; }
out=$(mktemp -d "$session/results.XXXXXX")

check() {
  local value
  for value in -1 $threshold; do
    echo "\n== $1, threshold $value"
    $bench run "$enroll" "$2" $value "$out/$1$value.txt"
    if [[ $1 != both_natural ]]; then
      $bench score "$out/$1$value.txt" scripts/recording-a.txt scripts/recording-b.txt
    fi
  done
}

check me_solo "$solo"
if [[ -n $other ]]; then check other_solo "$other"; fi
if [[ -n $both ]]; then check both "$both"; fi
if [[ -n $natural ]]; then check both_natural "$natural"; fi
if [[ -n $other ]]; then
  for level in -10 -5 0 5; do
    $bench mix "$solo" "$other" 1 $level "$out/mix$level.wav" > /dev/null
    check "mix$level" "$out/mix$level.wav"
  done
fi
echo "\nTranscripts: $out"
