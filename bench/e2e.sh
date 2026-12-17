#!/usr/bin/env bash
# Fetches the real @local_config_xcode with two Bazel binaries, each with a new output base, and
# checks that the repositories match. Records times and the repository contents.
# Usage: e2e.sh <results_dir> <name>=<bazel> <name>=<bazel>
set -euo pipefail
res=$1; shift
ws=$(cd "$(dirname "$0")/../e2e" && pwd)
scratch=$(mktemp -d)
mkdir -p "$res"
names=()
for spec in "$@"; do
  name=${spec%%=*} bazel=${spec#*=}
  names+=("$name")
  ob="$scratch/ob-$name"
  start=$(python3 -I -c 'import time; print(time.time())')
  (cd "$ws" && "$bazel" --ignore_all_rc_files --output_base="$ob" fetch --lockfile_mode=off \
    --repo=@local_config_xcode --color=no --curses=no) > "$res/e2e-$name.log" 2>&1
  end=$(python3 -I -c 'import time; print(time.time())')
  repo=$(ls -d "$ob"/external/*local_config_xcode)
  cp "$repo/BUILD" "$res/e2e-$name.BUILD"
  ls -lA "$repo" | awk 'NR > 1 {print $1, $NF}' > "$res/e2e-$name.contents"
  readlink "$repo/xcode-locator-bin" > "$res/e2e-$name.link" || true
  printf '%s\t%.2f\n' "$name" "$(python3 -I -c 'import sys; print(float(sys.argv[2]) - float(sys.argv[1]))' "$start" "$end")" \
    | tee -a "$res/e2e-times.tsv"
  (cd "$ws" && "$bazel" --ignore_all_rc_files --output_base="$ob" shutdown)
done
cmp "$res/e2e-${names[0]}.BUILD" "$res/e2e-${names[1]}.BUILD"
echo "BUILD identical"
cat "$res/e2e-${names[1]}.contents" "$res/e2e-${names[1]}.link"
rm -rf "$scratch" || sudo rm -rf "$scratch"
