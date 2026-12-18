"""Prints the duration in seconds of a repository's repository function run in a Bazel JSON profile.

That is the "Starlark repository function call" event named after the repository.
The "Fetching repository" events don't cover the whole run: when the function
needs a Skyframe value that isn't ready, Bazel 9 ends that event and starts a new
one once the value is there, while the function keeps running on its own thread.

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
    fetch = [e for e in events if e.get("ph") == "X" and e.get("cat") == "Starlark repository function call" and e.get("name", "") == repo]
    if not fetch:
        sys.exit(f"no repository function event for {repo} in {path}")
    print(f"{max(e['dur'] for e in fetch) / 1e6:.2f}")
    if calls_out:
        with open(calls_out, "w", encoding="utf-8") as out:
            for e in events:
                if e.get("ph") == "X" and e.get("cat") == "Starlark repository function call":
                    out.write(f"{e['dur'] / 1e6:.2f}\t{e.get('name', '')}\n")


if __name__ == "__main__":
    main(*sys.argv[1:])
