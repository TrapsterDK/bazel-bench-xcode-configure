#!/usr/bin/env bash
# Times apple_support's @local_config_xcode before and after a change, in alternating order.
# Every measurement gets a new output base (so a new Bazel server); in cold mode also an emptied
# xcrun cache and a purged disk cache, like a fresh CI runner. Records the generated BUILD file
# and the repository's file list, which must be byte-identical between the two arms of a round.
# Usage: bench.sh <bazel> <results_dir> <rounds> <cold|warm> <base_src> <patched_src>
set -euo pipefail
bazel=$1 res=$2 rounds=$3 mode=$4 base_src=$5 patched_src=$6
here=$(cd "$(dirname "$0")" && pwd)
scratch=$(mktemp -d)
mkdir -p "$res"
printf 'round\tarm\twall_s\tfetch_s\n' > "$res/times.tsv"
: > "$res/identical.txt"
"$here/consumer.sh" "$scratch/ws-base" "$base_src"
"$here/consumer.sh" "$scratch/ws-patched" "$patched_src"

now() { python3 -I -c 'import time; print(f"{time.time():.3f}")'; }

measure() {
  local round=$1 arm=$2
  local ob="$scratch/ob-$round-$arm" tag="$round-$arm" ws="$scratch/ws-$arm"
  if [[ "$mode" == cold ]]; then
    xcrun --kill-cache
    sudo purge
  fi
  local start end
  start=$(now)
  (cd "$ws" && "$bazel" --ignore_all_rc_files --output_base="$ob" fetch \
    --repository_cache="$scratch/repository-cache" --repo=@local_config_xcode \
    --profile="$res/$tag.profile.gz" --color=no --curses=no) > "$res/$tag.log" 2>&1
  end=$(now)
  local repo
  repo=$(ls -d "$ob"/external/*local_config_xcode)
  cp "$repo/BUILD" "$res/$tag.BUILD"
  ls -A "$repo" > "$res/$tag.contents"
  (cd "$ws" && "$bazel" --ignore_all_rc_files --output_base="$ob" shutdown)
  local fetch
  fetch=$(python3 -I "$here/../bench/profsum.py" "$res/$tag.profile.gz" "$(basename "$repo")" "$res/$tag.calls.tsv")
  rm -rf "$ob" || sudo rm -rf "$ob"
  printf '%s\t%s\t%s\t%s\n' "$round" "$arm" \
    "$(python3 -I -c 'import sys; print(f"{float(sys.argv[2]) - float(sys.argv[1]):.2f}")' "$start" "$end")" \
    "$fetch" >> "$res/times.tsv"
}

for round in $(seq 1 "$rounds"); do
  if (( round % 2 )); then order=(base patched); else order=(patched base); fi
  for arm in "${order[@]}"; do measure "$round" "$arm"; done
  if cmp -s "$res/$round-base.BUILD" "$res/$round-patched.BUILD" &&
     cmp -s "$res/$round-base.contents" "$res/$round-patched.contents"; then
    echo "$round identical" >> "$res/identical.txt"
  else
    echo "$round DIFFERENT" >> "$res/identical.txt"
    diff "$res/$round-base.BUILD" "$res/$round-patched.BUILD" >> "$res/identical.txt" || true
  fi
  tail -n 2 "$res/times.tsv"
done
rm -rf "$scratch" || sudo rm -rf "$scratch"
