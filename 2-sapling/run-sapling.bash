#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
repo_root="$(cd "${script_dir}/.." && pwd)"

mkdir -p "${repo_root}/artifacts"
seedling_archive=""
if [[ -d "${repo_root}/_seedling" ]]; then
    seedling_archive="$(find "${repo_root}/_seedling" -maxdepth 1 -type f | head -n 1)"
fi

chmod +x "${script_dir}/grow-sapling.bash"
sudo env \
    UNY_UNYPKG_DIR="${repo_root}/_unypkg" \
    UNY_TREE_DIR="${repo_root}/_tree" \
    UNY_ARTIFACT_DIR="${repo_root}/artifacts" \
    UNY_SOURCES_DIR="${repo_root}/_sources_cache/sources" \
    UNY_SEEDLING_ARCHIVE="${seedling_archive}" \
    UNY_AUTO_PAT="${UNY_AUTO_PAT:-}" \
    GH_TOKEN="${GH_TOKEN:-}" \
    GITHUB_RUN_NUMBER="${GITHUB_RUN_NUMBER:-}" \
    UNY_TEST_MODE="${UNY_TEST_MODE:-no}" \
    UNY_TEST_REPO="${UNY_TEST_REPO:-unypkg/root}" \
    UNY_RUN_TESTS="${UNY_RUN_TESTS:-no}" \
    UNY_ARCHIVE_FORMAT="${UNY_ARCHIVE_FORMAT:-zst}" \
    UNY_PUBLISH_RELEASE="${UNY_PUBLISH_RELEASE:-yes}" \
    UNY_UNYPKG_REF="${UNY_UNYPKG_REF:-release}" \
    "${script_dir}/grow-sapling.bash"
