# Benchmark for the xcode_configure speedup

Times Bazel's `xcode_configure` repository rule (`@local_config_xcode`) before and after a change
that runs the per-Xcode `xcodebuild -version -sdk` queries and the default `xcodebuild -version`
query at the same time from one script instead of one `repository_ctx.execute` call after another.

- `bench/base.bzl`: `tools/osx/xcode_configure.bzl` from devhusdk/bazel `dx-9.4.0-dx31`.
- `bench/patched.bzl`: the same file from the `dx-xcode-configure-speed` branch.
- `bench/xcode_locator.m`: `tools/osx/xcode_locator.m`, unchanged.

Both rules are instantiated by one module extension, as `@xc_base` and `@xc_patched`, and run by
the same Bazel binary (devhusdk `9.4.0-dx31`).

## Method

`bench/bench.sh` runs alternating rounds (base first in odd rounds, patched first in even ones) on
`macos-15` (arm64) and `macos-15-intel` (x86_64). Each measurement:

1. in `cold` mode (the default), empties the xcrun cache (`xcrun --kill-cache`) and the disk
   cache (`sudo purge`); `warm` mode leaves both as the previous measurement left them;
2. runs `bazel fetch --repo=@xc_<arm>` with a new output base, so a new server;
3. takes the duration of the repository function's profile event ("Starlark repository function
   call" named after the repository), and the wall time
   of the whole command;
4. keeps the generated `BUILD` file and the repository's directory listing, which must be
   byte-identical between the two arms of a round.

`bench/diag.sh` then times each process the rule runs, one at a time and each after the same
cache resets, and checks whether `xcodebuild` run without `xcrun` prints the same.

Raw results (profiles, logs, BUILD files, `times.tsv`, `diag.tsv`) are uploaded as the `res-*`
artifacts of each run.
