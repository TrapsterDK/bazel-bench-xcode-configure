"""Prints the duration in seconds of a repository's "Fetching repository" event in a Bazel JSON profile.

With a third argument, also writes the repository function's process runs (the
"Starlark repository function call" events) to that file as tab-separated
duration and description lines.
"""

import gzip
import json
import sys


def main(path, repo, calls_out=None):
    with gzip.open(path, "rt", encoding="utf-8") as f:
        data = json.load(f)
    events = data["traceEvents"] if isinstance(data, dict) else data
    fetch = [e for e in events if e.get("ph") == "X" and e.get("cat") == "Fetching repository" and e.get("name", "").lstrip("@") == repo]
    if not fetch:
        sys.exit(f"no fetch event for {repo} in {path}")
    print(f"{max(e['dur'] for e in fetch) / 1e6:.2f}")
    if calls_out:
        with open(calls_out, "w", encoding="utf-8") as out:
            for e in events:
                if e.get("ph") == "X" and e.get("cat") == "Starlark repository function call":
                    out.write(f"{e['dur'] / 1e6:.2f}\t{e.get('name', '')}\n")


if __name__ == "__main__":
    main(*sys.argv[1:])
