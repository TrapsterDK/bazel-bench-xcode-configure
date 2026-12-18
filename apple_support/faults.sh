#!/usr/bin/env bash
# Breaks one installed Xcode that is not the selected one in each of these ways, fetches
# apple_support's @local_config_xcode with the base and patched sources (new output base each).
# The BUILD files must be byte-identical apart from the "# Error:" comment of the broken Xcode,
# which embeds the failed query's output and is printed for both:
#   fail:    its xcodebuild prints to stderr and exits 1
#   missing: its xcodebuild does not exist (the patched rule falls back to xcrun)
#   hang:    its xcodebuild never exits, with BAZEL_OSX_EXECUTE_TIMEOUT=60; afterwards no
#            process of it may be left running
# Usage: faults.sh <bazel> <results_dir> <base_src> <patched_src>
set -euo pipefail
bazel=$1 res=$2 base_src=$3 patched_src=$4
here=$(cd "$(dirname "$0")" && pwd)
scratch=$(mktemp -d)
mkdir -p "$res"
"$here/consumer.sh" "$scratch/ws-base" "$base_src"
"$here/consumer.sh" "$scratch/ws-patched" "$patched_src"

selected=$(cd -P "$(xcode-select -p)" && pwd)
victim=
for app in /Applications/Xcode_*.app; do
  dev=$(cd -P "$app/Contents/Developer" && pwd)
  if [[ "$dev" != "$selected" && -x "$dev/usr/bin/xcodebuild" ]]; then victim=$dev; break; fi
done
[[ -n "$victim" ]] || { echo "no Xcode besides the selected one" >&2; exit 1; }
xcodebuild="$victim/usr/bin/xcodebuild"
echo "selected $selected, breaking $xcodebuild" | tee "$res/faults.txt"
sudo mv "$xcodebuild" "$xcodebuild.orig"
restore() { sudo rm -f "$xcodebuild"; sudo mv "$xcodebuild.orig" "$xcodebuild"; }
trap restore EXIT

fake() {
  printf '#!/bin/sh\n%s\n' "$1" > "$scratch/fake"
  sudo cp "$scratch/fake" "$xcodebuild"
  sudo chmod 755 "$xcodebuild"
}

status=0
for fault in fail missing hang; do
  sudo rm -f "$xcodebuild"
  timeout=600
  case $fault in
    fail) fake "echo run >> '$scratch/runs'; echo 'fake xcodebuild failure' >&2; exit 1" ;;
    missing) ;;
    hang) fake 'exec sleep 987'; timeout=60 ;;
  esac
  for arm in base patched; do
    : > "$scratch/runs"
    ob="$scratch/ob-$fault-$arm"
    start=$(python3 -I -c 'import time; print(time.time())')
    (cd "$scratch/ws-$arm" && BAZEL_OSX_EXECUTE_TIMEOUT=$timeout "$bazel" --ignore_all_rc_files \
      --output_base="$ob" fetch --repository_cache="$scratch/repository-cache" \
      --repo_env=BAZEL_OSX_EXECUTE_TIMEOUT=$timeout --repo=@local_config_xcode \
      --color=no --curses=no) > "$res/$fault-$arm.log" 2>&1
    end=$(python3 -I -c 'import time; print(time.time())')
    sleep 1
    left=$(pgrep -f "sleep 987" || true)
    repo=$(ls -d "$ob"/external/*local_config_xcode)
    cp "$repo/BUILD" "$res/$fault-$arm.BUILD"
    ls -A "$repo" > "$res/$fault-$arm.contents"
    (cd "$scratch/ws-$arm" && "$bazel" --ignore_all_rc_files --output_base="$ob" shutdown)
    rm -rf "$ob" || sudo rm -rf "$ob"
    printf '%s %s: %.2f s, error lines: %s, fake xcodebuild runs: %s, leftover processes: %s\n' "$fault" "$arm" \
      "$(python3 -I -c 'import sys; print(float(sys.argv[2]) - float(sys.argv[1]))' "$start" "$end")" \
      "$(grep -c '^# Error' "$res/$fault-$arm.BUILD" || true)" "$(wc -l < "$scratch/runs" | tr -d ' ')" \
      "${left:-none}" | tee -a "$res/faults.txt"
    grep -h '^# Error' "$res/$fault-$arm.BUILD" | sed "s/^/  $arm: /" | tee -a "$res/faults.txt" || true
    if [[ -n "$left" ]]; then status=1; pkill -f "sleep 987" || true; fi
  done
  if cmp -s "$res/$fault-base.BUILD" "$res/$fault-patched.BUILD"; then
    echo "$fault: BUILD identical" | tee -a "$res/faults.txt"
  elif cmp -s <(grep -v '^# Error' "$res/$fault-base.BUILD") <(grep -v '^# Error' "$res/$fault-patched.BUILD"); then
    echo "$fault: BUILD identical apart from the error comment" | tee -a "$res/faults.txt"
  else
    echo "$fault: BUILD DIFFERENT" | tee -a "$res/faults.txt"
    diff "$res/$fault-base.BUILD" "$res/$fault-patched.BUILD" | tee -a "$res/faults.txt" || true
    status=1
  fi
  if ! cmp -s "$res/$fault-base.contents" "$res/$fault-patched.contents"; then
    echo "$fault: repository files DIFFERENT" | tee -a "$res/faults.txt"
    status=1
  fi
done
rm -rf "$scratch" || sudo rm -rf "$scratch"
exit $status
