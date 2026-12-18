# apple_support's xcode_configure, before and after

`.github/workflows/apple-support.yml` checks a change to bazelbuild/apple_support's
`xcode/xcode_configure.bzl` (`@local_config_xcode`) on `macos-15` (arm64) and `macos-15-intel`
(x86_64). The `base` input is the upstream commit before the change, `patched` the change in
TrapsterDK/apple_support. Both are used through `local_path_override` from a workspace made by
`consumer.sh`, with the same Bazel (`bazel` input, upstream release via Bazelisk).

- `test`: the change's tests in apple_support, on Bazel 7.4.0 (the lowest it supports) and 9.3.3,
  then the fetched BUILD file of `@local_config_xcode`.
- `bench`: `bench.sh` runs alternating rounds (base first in odd rounds, patched first in even
  ones). Every fetch uses a new output base, so a new server; in `cold` mode `xcrun --kill-cache`
  and `sudo purge` run before each fetch. Times are the "Fetching repository" profile event and
  the whole command's wall time. The generated BUILD file and the repository's file list must be
  byte-identical between the arms of a round.
- `faults`: `faults.sh` breaks a non-selected Xcode's `xcodebuild` (exits 1, missing, never exits
  with `BAZEL_OSX_EXECUTE_TIMEOUT=60`). The BUILD files from both sources must be byte-identical
  apart from the broken Xcode's `# Error:` comment, which embeds the failed query's output and is
  printed for both. No process of the hung `xcodebuild` may be left.

Raw results (profiles, logs, BUILD files, `times.tsv`, `faults.txt`) are the run's artifacts.
