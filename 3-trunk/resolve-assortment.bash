#!/usr/bin/env bash
set -euo pipefail

override="${TRUNK_FRUITS_OVERRIDE:-}"
assortment_file="_tree/assortments/trunk.fruits"

if [[ -n "$override" ]]; then
    specs="$override"
    echo "Using trunk_fruits_override."
elif [[ -f "$assortment_file" ]]; then
    specs="$(awk '{ sub(/#.*/, ""); gsub(/^[[:space:]]+|[[:space:]]+$/, ""); if ($0 != "") print $0 }' "$assortment_file" | tr '\n' ' ' | sed 's/ $//')"
    echo "Loaded ${assortment_file} (unypkg/tree@main)."
else
    specs="$(curl -fsSL --retry 4 --retry-delay 3 https://raw.githubusercontent.com/unypkg/tree/main/assortments/trunk.fruits | awk '{ sub(/#.*/, ""); gsub(/^[[:space:]]+|[[:space:]]+$/, ""); if ($0 != "") print $0 }' | tr '\n' ' ' | sed 's/ $//')"
    echo "Fetched assortments/trunk.fruits from unypkg/tree@main."
fi

if [[ -z "$specs" ]]; then
    echo "ERROR: Failed to resolve non-empty assortments/trunk.fruits." >&2
    exit 1
fi

echo "Resolved trunk fruits: ${specs}"
if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
    echo "trunk_fruits=${specs}" >>"$GITHUB_OUTPUT"
fi
