#!/usr/bin/env bash
set -euo pipefail

target="${1:-stable-lfs}"
force_rebuild="${2:-false}"
dry_run="${3:-false}"
lfs_repo="https://git.linuxfromscratch.org/lfs.git"

stable_ref="$(git ls-remote --heads "$lfs_repo" | awk '{print $2}' | sed 's|^refs/heads/||' | grep -E '^[0-9]+\.[0-9]+$' | sort -V | tail -n 1)"
[[ -n "$stable_ref" ]] || stable_ref="trunk"

resolve_lfs() {
    local ref="$1"
    local tmp commit entities glibc binutils gcc
    tmp="$(mktemp -d)"
    git clone --depth=1 --filter=blob:none --no-checkout -b "$ref" "$lfs_repo" "$tmp" >/dev/null 2>&1
    commit="$(git -C "$tmp" rev-parse HEAD)"
    entities="$(git -C "$tmp" show HEAD:packages.ent 2>/dev/null || true)"
    rm -rf "$tmp"
    glibc="$(printf '%s\n' "$entities" | sed -n 's/.*<!ENTITY glibc-version "\([^"]*\)">.*/\1/p' | head -n 1)"
    binutils="$(printf '%s\n' "$entities" | sed -n 's/.*<!ENTITY binutils-version "\([^"]*\)">.*/\1/p' | head -n 1)"
    gcc="$(printf '%s\n' "$entities" | sed -n 's/.*<!ENTITY gcc-version "\([^"]*\)">.*/\1/p' | head -n 1)"
    printf '%s|%s|%s|%s|%s\n' "$ref" "$commit" "$glibc" "$binutils" "$gcc"
}

stable_info="$(resolve_lfs "$stable_ref")"
trunk_info="$(resolve_lfs trunk)"

if [[ "$target" == "trunk-lfs" ]]; then
    active_info="$trunk_info"
else
    active_info="$stable_info"
fi

IFS='|' read -r cur_ref cur_commit cur_glibc cur_binutils cur_gcc <<<"$active_info"
cur_sig="${cur_ref}|${cur_glibc}|${cur_binutils}|${cur_gcc}"

prev_sig=""
prev_commit=""
if [[ -f .lfs-state ]]; then
    prev_sig="$(grep '^toolchain_sig=' .lfs-state | cut -d= -f2- || true)"
    prev_commit="$(grep '^commit=' .lfs-state | cut -d= -f2- || true)"
fi

changed="false"
state_dirty="false"
if [[ -z "$prev_sig" || "$cur_sig" != "$prev_sig" || "$cur_commit" != "$prev_commit" ]]; then
    state_dirty="true"
fi
if [[ "$force_rebuild" == "true" || (-n "$prev_sig" && "$cur_sig" != "$prev_sig") ]]; then
    changed="true"
fi

if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
    {
        echo "stable_info=${stable_info}"
        echo "trunk_info=${trunk_info}"
        echo "cur_ref=${cur_ref}"
        echo "cur_commit=${cur_commit}"
        echo "cur_sig=${cur_sig}"
        echo "state_dirty=${state_dirty}"
        echo "changed=${changed}"
    } >>"$GITHUB_OUTPUT"
fi

if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
    {
        echo "### LFS Toolchain Status"
        echo "- **stable-lfs**: \`${stable_info}\`"
        echo "- **trunk-lfs**: \`${trunk_info}\`"
        echo "- **Previous tracked**: \`${prev_sig:-none}\` (\`${prev_commit:-none}\`)"
        echo "- **Rebuild triggered**: \`${changed}\`"
    } >>"$GITHUB_STEP_SUMMARY"
fi

if [[ "$dry_run" != "true" && "$state_dirty" == "true" ]]; then
    cat >.lfs-state <<EOF
toolchain_sig=${cur_sig}
commit=${cur_commit}
EOF
    git config user.name "uny-auto"
    git config user.email "uny-auto@unyqly.com"
    git add .lfs-state
    if ! git diff --cached --quiet; then
        git commit -m "watch-lfs: update tracked toolchain (${cur_sig})"
        git push
    fi
fi
