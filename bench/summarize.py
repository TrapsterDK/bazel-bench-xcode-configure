"""Prints a Markdown summary of bench.sh and diag.sh results."""

import csv
import statistics
import sys
from collections import defaultdict


def main(res):
    rows = list(csv.DictReader(open(f"{res}/times.tsv", encoding="utf-8"), delimiter="\t"))
    by_arm = defaultdict(lambda: defaultdict(list))
    for r in rows:
        for k in ("wall_s", "fetch_s"):
            by_arm[r["arm"]][k].append(float(r[k]))
    print("| arm | n | fetch median s | fetch min s | fetch max s | wall median s |")
    print("|---|---|---|---|---|---|")
    for arm in ("base", "patched"):
        f, w = by_arm[arm]["fetch_s"], by_arm[arm]["wall_s"]
        if f:
            print(f"| {arm} | {len(f)} | {statistics.median(f):.2f} | {min(f):.2f} | {max(f):.2f} | {statistics.median(w):.2f} |")
    identical = open(f"{res}/identical.txt", encoding="utf-8").read().split("\n")
    rounds = [l for l in identical if l.endswith(" identical") or l.endswith(" DIFFERENT")]
    print(f"\nBUILD byte-identical in {sum(l.endswith(' identical') for l in rounds)} of {len(rounds)} rounds\n")
    try:
        diag = list(csv.DictReader(open(f"{res}/diag.tsv", encoding="utf-8"), delimiter="\t"))
    except FileNotFoundError:
        return
    print("| step | seconds | detail |\n|---|---|---|")
    for d in diag:
        print(f"| {d['step']} | {d['seconds']} | {d['detail']} |")


if __name__ == "__main__":
    main(sys.argv[1])
