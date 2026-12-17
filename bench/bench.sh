#!/usr/bin/env bash
# Times the base and patched xcode_configure repository rules in alternating order.
# Every measurement gets a new output base (so a new Bazel server), an emptied xcrun cache and a
# purged disk cache, like a fresh CI runner, and records the generated BUILD file.
# With mode "warm", the xcrun and disk caches are left as they are instead.
# Usage: bench.sh <bazel> <results_dir> <rounds> [cold|warm]
set -euo pipefail
bazel=$1 res=$2 rounds=$3 mode=${4:-cold}
ws=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
mkdir -p "$res"
printf 'round\tarm\twall_s\tfetch_s\n' > "$res/times.tsv"
: > "$res/identical.txt"

now() { python3 -I -c 'import time; print(f"{time.time():.3f}")'; }

measure() {
  local round=$1 arm=$2
  local ob="$scratch/ob-$round-$arm" tag="$round-$arm"
  if [[ "$mode" == cold ]]; then
    xcrun --kill-cache
    sudo purge
  fi
  local start end
  start=$(now)
  (cd "$ws" && "$bazel" --ignore_all_rc_files --output_base="$ob" fetch --lockfile_mode=off \
    --repo="@xc_$arm" --profile="$res/$tag.profile.gz" --color=no --curses=no) \
    > "$res/$tag.log" 2>&1
  end=$(now)
  cp "$ob/external/+ext+xc_$arm/BUILD" "$res/$tag.BUILD"
  ls -A "$ob/external/+ext+xc_$arm" > "$res/$tag.contents"
  (cd "$ws" && "$bazel" --ignore_all_rc_files --output_base="$ob" shutdown)
  rm -rf "$ob" || sudo rm -rf "$ob"
  local fetch
  fetch=$(python3 -I "$ws/bench/profsum.py" "$res/$tag.profile.gz" "+ext+xc_$arm" "$res/$tag.calls.tsv")
  printf '%s\t%s\t%s\t%s\n' "$round" "$arm" \
    "$(python3 -I -c 'import sys; print(f"{float(sys.argv[2]) - float(sys.argv[1]):.2f}")' "$start" "$end")" \
    "$fetch" >> "$res/times.tsv"
}

# The patched rule runs the xcode-locator that Bazel builds for its install base (and, with the
# patch, ships in @bazel_tools) instead of compiling one. Copy it from this Bazel's install base.
install_base=$("$bazel" --ignore_all_rc_files --output_base="$scratch/ob-info" info install_base)
"$bazel" --ignore_all_rc_files --output_base="$scratch/ob-info" shutdown
cp "$install_base/xcode-locator" "$ws/bench/xcode-locator-prebuilt"
file "$ws/bench/xcode-locator-prebuilt" > "$res/prebuilt.txt"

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
rm -rf "$scratch"
