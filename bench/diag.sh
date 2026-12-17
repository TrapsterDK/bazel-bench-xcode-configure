#!/usr/bin/env bash
# Times each process xcode_configure runs, one at a time, each after emptying the xcrun cache and
# purging the disk cache, and checks whether running xcodebuild without xcrun prints the same.
# Usage: diag.sh <results_dir>
set -euo pipefail
res=$1
src=$(cd "$(dirname "$0")" && pwd)/xcode_locator.m
work=$(mktemp -d)
out="$res/diag.tsv"
mkdir -p "$res"
printf 'step\tseconds\tdetail\n' > "$out"

now() { python3 -I -c 'import time; print(f"{time.time():.3f}")'; }
cold() { xcrun --kill-cache; sudo purge; }
timed() {
  local step=$1 detail=$2; shift 2
  local start end
  start=$(now)
  "$@"
  end=$(now)
  printf '%s\t%s\t%s\n' "$step" \
    "$(python3 -I -c 'import sys; print(f"{float(sys.argv[2]) - float(sys.argv[1]):.2f}")' "$start" "$end")" \
    "$detail" >> "$out"
}

sysctl -n hw.ncpu hw.memsize machdep.cpu.brand_string > "$res/host.txt" 2>/dev/null || true
sw_vers >> "$res/host.txt"
xcode-select -p >> "$res/host.txt"

cold
timed default_version "" env -i DEVELOPER_DIR= xcrun xcodebuild -version > "$work/default.txt"
cold
timed compile_locator "" env -i DEVELOPER_DIR= xcrun --sdk macosx clang -mmacosx-version-min=10.13 \
  -fobjc-arc -framework CoreServices -framework Foundation -o "$work/xcode-locator-bin" "$src"
cold
timed find_clang "" env -i DEVELOPER_DIR= xcrun --sdk macosx --find clang > "$work/clang.txt"
sdk_path=$(env -i DEVELOPER_DIR= xcrun --sdk macosx --show-sdk-path)
sudo purge
timed compile_locator_without_xcrun "" "$(cat "$work/clang.txt")" -isysroot "$sdk_path" \
  -mmacosx-version-min=10.13 -fobjc-arc -framework CoreServices -framework Foundation \
  -o "$work/xcode-locator-bin2" "$src"
cold
timed run_locator "" "$work/xcode-locator-bin" -v > "$work/locator.txt" 2> "$work/locator.err"
cp "$work/locator.txt" "$res/locator.txt"

i=0
while IFS=: read -r version _ dir; do
  [[ -n "$dir" ]] || continue
  i=$((i + 1))
  cold
  timed sdk_xcrun "$version" env DEVELOPER_DIR="$dir" xcrun xcodebuild -version -sdk > "$work/$i.xcrun.txt"
  cold
  timed sdk_direct "$version" env DEVELOPER_DIR="$dir" "$dir/usr/bin/xcodebuild" -version -sdk > "$work/$i.direct.txt"
  if cmp -s "$work/$i.xcrun.txt" "$work/$i.direct.txt"; then
    same=same
  else
    same=DIFFERENT
    diff "$work/$i.xcrun.txt" "$work/$i.direct.txt" > "$res/diag-sdk-$version.diff" || true
  fi
  printf 'sdk_output_xcrun_vs_direct\t0\t%s %s\n' "$version" "$same" >> "$out"
  cold
  timed find_xcodebuild "$version" env DEVELOPER_DIR="$dir" xcrun --find xcodebuild > /dev/null
done < "$work/locator.txt"
cat "$out"
rm -rf "$work"
