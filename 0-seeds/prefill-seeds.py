#!/usr/bin/env python3
"""Prefill Stage 0 source cache from existing unypkg/pollen assets."""

import hashlib
import os
import re
import subprocess
import sys


def main() -> int:
    if len(sys.argv) != 5:
        print(
            f"Usage: {sys.argv[0]} <collect-seeds.bash> <pollen.idx> <out_dir> <pollen_repo>",
            file=sys.stderr,
        )
        return 1

    seeds_script, idx_path, out_dir, pollen_repo = sys.argv[1:5]
    os.makedirs(out_dir, exist_ok=True)

    with open(seeds_script, encoding="utf-8") as sf:
        seeds_text = sf.read()
    seed_pkgs = set(re.findall(r'^\s*pkgname="([^"]+)"', seeds_text, re.M))

    latest: dict[str, dict[str, str]] = {}
    with open(idx_path, encoding="utf-8") as idxf:
        text = idxf.read().strip()
    for block in text.split("\n\n"):
        d = dict(line.split(":", 1) for line in block.splitlines() if ":" in line)
        p = d.get("P", "")
        if p in seed_pkgs and d.get("F") and d.get("V"):
            latest[p] = d

    for p in sorted(latest):
        d = latest[p]
        fname = d["F"]
        ver = d["V"]
        cid = d.get("C", "")
        want_sha = d.get("H", "")
        dest = os.path.join(out_dir, fname)
        url = f"https://github.com/{pollen_repo}/releases/download/{p}/{fname}"
        rc = subprocess.run(
            ["curl", "-4", "-fsSL", "--retry", "3", "--retry-delay", "2", url, "-o", dest],
            check=False,
        ).returncode
        if rc != 0:
            print(f"WARN: could not prefill {p}/{fname} from {pollen_repo}")
            if os.path.exists(dest):
                os.remove(dest)
            continue
        if want_sha:
            with open(dest, "rb") as df:
                got = hashlib.sha256(df.read()).hexdigest()
            if got != want_sha:
                print(f"WARN: sha256 mismatch for {p}/{fname}; removing")
                os.remove(dest)
                continue
        with open(os.path.join(out_dir, f"vdet-{p}"), "w", encoding="utf-8") as vf:
            vf.write(f"{ver}\n{cid}\n")
        print(f"Prefilled from pollen: {p} ({ver}) -> {fname}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
