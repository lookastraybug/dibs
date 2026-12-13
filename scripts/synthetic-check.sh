#!/bin/zsh
# Runs direction A on computer-generated voices. Needs the models and a release build.
set -euo pipefail
cd "${0:A:h}/.."
bench=.build/release/lockbench
out=$(mktemp -d "${TMPDIR:-/tmp}/speaker-lock.XXXXXX")
say -v Samantha -o "$out/enroll.aiff" -f scripts/synthetic-enrollment.txt
say -v Samantha -o "$out/solo.aiff" -f scripts/speaker-a.txt
say -v Daniel -o "$out/other.aiff" -f scripts/speaker-b.txt
$bench mix "$out/solo.aiff" "$out/other.aiff" 0 -5 "$out/turns.wav" > /dev/null
$bench mix "$out/solo.aiff" "$out/other.aiff" 0.5 -5 "$out/half.wav" > /dev/null
$bench mix "$out/solo.aiff" "$out/other.aiff" 1 -5 "$out/full.wav" > /dev/null
$bench mix "$out/solo.aiff" "$out/other.aiff" 1 5 "$out/full-loud.wav" > /dev/null
for clip in solo.aiff turns.wav half.wav full.wav full-loud.wav; do
  for threshold in -1 0.5; do
    echo "== ${clip%%.*}, threshold $threshold"
    $bench run "$out/enroll.aiff" "$out/$clip" $threshold "$out/${clip%%.*}$threshold.txt" | tail -1
    $bench score "$out/${clip%%.*}$threshold.txt" scripts/speaker-a.txt scripts/speaker-b.txt
  done
done
