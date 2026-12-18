#!/usr/bin/env bash
# Creates a workspace that depends on the apple_support checkout at <apple_support_dir> and
# exposes its @local_config_xcode.
# Usage: consumer.sh <workspace_dir> <apple_support_dir>
set -euo pipefail
ws=$1 src=$2
mkdir -p "$ws"
cat > "$ws/MODULE.bazel" <<MOD
module(name = "bench_apple_support")

bazel_dep(name = "apple_support")
local_path_override(module_name = "apple_support", path = "$src")

xcode_configure = use_extension("@apple_support//xcode:xcode_configure.bzl", "xcode_configure_extension")
use_repo(xcode_configure, "local_config_xcode")
MOD
: > "$ws/BUILD.bazel"
