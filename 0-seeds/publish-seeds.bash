#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
tag="$1"
lfs_ref="$2"
archive_format="$3"
src_dir="$4"
force="${5:-false}"
present="${6:-false}"
pollen_repo="${UNY_POLLEN_REPO:-unypkg/pollen}"

manifest_file="${script_dir}/seeds-manifest.sha256"
env_file="${script_dir}/seeds-vault.env"

(
    cd "$src_dir"
    find . -maxdepth 1 -type f -printf '%f\n' | sort | xargs sha256sum
) >"$manifest_file"

count="$(wc -l <"$manifest_file" | tr -d ' ')"
cat >"$env_file" <<EOF
SEEDS_TAG=${tag}
LFS_REF=${lfs_ref}
ARCHIVE_FORMAT=${archive_format}
POLLEN_REPO=${pollen_repo}
SEED_COUNT=${count}
EOF

cp -f "$manifest_file" "${src_dir}/seeds-manifest.sha256"

if [[ "$force" == "true" && "$present" == "true" ]]; then
    gh release delete "$tag" -R "$pollen_repo" -y
fi

mapfile -t assets < <(find "$src_dir" -maxdepth 1 -type f | sort)
gh release create "$tag" -R "$pollen_repo" --draft \
    --title "Stage 0 Seeds (${lfs_ref}, ${archive_format})" \
    --notes "Immutable SHA-256-verified Stage 0 bootstrap seeds for unypkg/root (${count} files)." \
    "${assets[@]}"
gh release edit "$tag" -R "$pollen_repo" --draft=false
echo "Published ${pollen_repo}@${tag} (${count} files)."
