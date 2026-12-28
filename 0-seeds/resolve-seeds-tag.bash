#!/usr/bin/env bash
set -euo pipefail

toolchain_source="${1:-stable-lfs}"
archive_format="${2:-zst}"
pollen_repo="${UNY_POLLEN_REPO:-unypkg/pollen}"

lfs_ref="pinned"
if [[ -f .lfs-state ]]; then
    sig="$(grep '^toolchain_sig=' .lfs-state | cut -d= -f2- || true)"
    [[ -n "$sig" ]] && lfs_ref="${sig%%|*}"
fi
if [[ "$toolchain_source" == "trunk-lfs" ]]; then
    lfs_ref="trunk"
fi

tag="seeds-${lfs_ref}-${archive_format}"
present="false"
if gh release view "$tag" -R "$pollen_repo" >/dev/null 2>&1; then
    present="true"
    echo "Release ${pollen_repo}@${tag} already exists."
fi

if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
    {
        echo "lfs_ref=${lfs_ref}"
        echo "tag=${tag}"
        echo "present=${present}"
    } >>"$GITHUB_OUTPUT"
else
    echo "lfs_ref=${lfs_ref}"
    echo "tag=${tag}"
    echo "present=${present}"
fi
