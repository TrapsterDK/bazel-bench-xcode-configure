# apple_support's xcode_configure, before and after

`.github/workflows/apple-support.yml` checks a change to bazelbuild/apple_support's
`xcode/xcode_configure.bzl` (`@local_config_xcode`) on `macos-15` (arm64) and `macos-15-intel`
(x86_64). The `base` input is the upstream commit before the change, `patched` the change in
TrapsterDK/apple_support. Both are used through `local_path_override` from a workspace made by
`consumer.sh`, with the same Bazel (`bazel` input, upstream release via Bazelisk).

- `test`: apple_support's own tests for the change and for the Xcode rules, on Bazel 7.4.0 (the
  lowest it supports) and 9.3.3, then the BUILD file of `@local_config_xcode`.
- `bench`: `bench.sh` runs alternating rounds (base first in odd rounds, patched first in even
  ones). Every fetch uses a new output base, so a new server; in `cold` mode `xcrun --kill-cache`
  and `sudo purge` run before each fetch. Times are the "Fetching repository" profile event and
  the whole command's wall time. The generated BUILD file and the repository's file list must be
  byte-identical between the arms of a round.
- `faults`: `faults.sh` breaks a non-selected Xcode's `xcodebuild` (exits 1, missing, never exits
  with `BAZEL_OSX_EXECUTE_TIMEOUT=60`), requires byte-identical BUILD files from both sources, and
  checks that no process of the hung `xcodebuild` is left.

Raw results (profiles, logs, BUILD files, `times.tsv`, `faults.txt`) are the run's artifacts.
