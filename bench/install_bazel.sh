#!/usr/bin/env bash
# Downloads the devhusdk Bazel release for this Mac and checks its checksum.
# Usage: install_bazel.sh <tag> <dest_dir>
set -euo pipefail
tag=$1 dest=$2
case "$(uname -m)" in
  arm64) arch=arm64 ;;
  x86_64) arch=x86_64 ;;
  *) echo "unsupported machine $(uname -m)" >&2; exit 1 ;;
esac
name="bazel-$tag-darwin-$arch"
url="https://github.com/devhusdk/bazel/releases/download/$tag/$name"
mkdir -p "$dest"
curl -fsSL --retry 5 -o "$dest/$name" "$url"
curl -fsSL --retry 5 -o "$dest/$name.sha256" "$url.sha256"
want=$(awk '{print $1}' "$dest/$name.sha256")
got=$(shasum -a 256 "$dest/$name" | awk '{print $1}')
[[ "$want" == "$got" ]] || { echo "checksum mismatch: $got != $want" >&2; exit 1; }
mv "$dest/$name" "$dest/bazel"
chmod +x "$dest/bazel"
"$dest/bazel" --ignore_all_rc_files version | head -1
