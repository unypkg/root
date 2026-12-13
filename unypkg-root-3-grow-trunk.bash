#!/usr/bin/env bash
# shellcheck disable=SC1091
set -euo pipefail

# Refresh a sapling/base rootfs with updated toolchain/core fruits from harvest/fruits.idx
# and optional common build-tool fruits, producing a new trunk (or base-test) release.

if [[ $EUID -gt 0 ]]; then
    echo "Not root, exiting..." >&2
    exit 1
fi

export UNY_TEST_MODE="${UNY_TEST_MODE:-yes}"
export UNY_BASE_REPO="${UNY_BASE_REPO:-unypkg/root}"
export UNY_TREE_REPO="${UNY_TREE_REPO:-unypkg/tree}"
export UNY_TREE_REF="${UNY_TREE_REF:-main}"
export UNY_FRUITS_REPO="${UNY_FRUITS_REPO:-unypkg/fruits}"
export UNY_UNYPKG_REF="${UNY_UNYPKG_REF:-test}"
export UNY_ARCHIVE_FORMAT="${UNY_ARCHIVE_FORMAT:-zst}"
export UNY_PUBLISH_RELEASE="${UNY_PUBLISH_RELEASE:-yes}"
export UNY_UPGRADE_PACKAGES="${UNY_UPGRADE_PACKAGES:-yes}"
export UNY_TRUNK_FRUITS="${UNY_TRUNK_FRUITS:-m4/latest/dev flex/latest/dev bison/latest/dev libtool/latest/dev autoconf/latest/dev automake/latest/dev perl/latest/dev gettext/latest/dev bc/latest/dev less/latest/dev texinfo/latest/dev rsign2/latest util-linux/latest gperf/latest python/latest pkgconf/latest git/latest rsync/latest ninja/latest}"
export UNY_RELEASE_PREFIX="${UNY_RELEASE_PREFIX:-trunk}"

if [[ -f UNY_AUTO_PAT ]]; then
    UNY_AUTO_PAT="$(cat UNY_AUTO_PAT)"
    export UNY_AUTO_PAT
fi
if [[ -f GH_TOKEN ]]; then
    GH_TOKEN="$(cat GH_TOKEN)"
    export GH_TOKEN
fi

if ! command -v gh >/dev/null 2>&1 || ! command -v zstd >/dev/null 2>&1; then
    apt-get update && apt-get install -y gh git zstd wget curl xz-utils tar
fi

# 1. Bootstrap /uny from latest sapling/base release
rm -rf /uny
mkdir -p /uny
if [[ "$UNY_TEST_MODE" == "yes" ]]; then
    base_tag="$(gh release list -R "$UNY_BASE_REPO" --limit 50 --json tagName -q '[.[] | select(.tagName | startswith("sapling-test-") or startswith("base-test-"))][0].tagName')"
    if [[ -z "$base_tag" || "$base_tag" == "null" ]]; then
        echo "ERROR: No sapling-test-* or base-test-* release found in $UNY_BASE_REPO." >&2
        exit 1
    fi
    echo "Bootstrapping /uny from $UNY_BASE_REPO ($base_tag)..."
    mkdir -p /tmp/uny-base-dl
    gh release download "$base_tag" -R "$UNY_BASE_REPO" -p "unypkg-*.tar.*" -D /tmp/uny-base-dl
    base_archive="$(find /tmp/uny-base-dl -maxdepth 1 -type f ! -name '*-logs-*' | head -n 1)"
    tar --auto-compress -xf "$base_archive" -C /uny
    rm -rf /tmp/uny-base-dl
else
    base_tag="$(gh release list -R "$UNY_BASE_REPO" --limit 50 --json tagName,isPrerelease -q '[.[] | select((.isPrerelease | not) and (.tagName | startswith("sapling-") or startswith("base-")))][0].tagName')"
    if [[ -z "$base_tag" || "$base_tag" == "null" ]]; then
        echo "ERROR: No production sapling-* or base-* release found in $UNY_BASE_REPO." >&2
        exit 1
    fi
    echo "Bootstrapping /uny from $UNY_BASE_REPO ($base_tag)..."
    mkdir -p /tmp/uny-base-dl
    gh release download "$base_tag" -R "$UNY_BASE_REPO" -p "unypkg-*.tar.*" -D /tmp/uny-base-dl
    base_archive="$(find /tmp/uny-base-dl -maxdepth 1 -type f ! -name '*-logs-*' | head -n 1)"
    tar --auto-compress -xf "$base_archive" -C /uny
    rm -rf /tmp/uny-base-dl
fi

# 2. Refresh unypkg runtime and pollinate.sh
mkdir -p /uny/pkg/unypkg /uny/git/unypkg/lib /uny/git/tree/tend /uny/build /uny/tmp
chmod 1777 /uny/tmp

if [[ -n "${UNY_UNYPKG_DIR:-}" && -d "$UNY_UNYPKG_DIR" ]]; then
    cp -a "$UNY_UNYPKG_DIR"/* /uny/pkg/unypkg/
else
    wget -q "https://github.com/unypkg/unypkg/archive/refs/heads/${UNY_UNYPKG_REF}.tar.gz" -O /tmp/unypkg.tar.gz
    tar -xzf /tmp/unypkg.tar.gz -C /tmp
    cp -a "/tmp/unypkg-${UNY_UNYPKG_REF}"/* /uny/pkg/unypkg/
    rm -rf /tmp/unypkg.tar.gz "/tmp/unypkg-${UNY_UNYPKG_REF}"
fi

chmod +x /uny/pkg/unypkg/bin/unyp /uny/pkg/unypkg/bin/unyc
ln -sf /uny/pkg/unypkg/bin/unyp /bin/unyp
ln -sf /uny/pkg/unypkg/bin/unyc /bin/unyc
ln -sf /uny/pkg/unypkg/lib/core.sh /uny/git/unypkg/lib/core.sh

if [[ -n "${UNY_TREE_DIR:-}" && -f "$UNY_TREE_DIR/tend/pollinate.sh" ]]; then
    cp -a "$UNY_TREE_DIR/tend/pollinate.sh" /uny/git/tree/tend/pollinate.sh
else
    curl -fsSL "https://raw.githubusercontent.com/${UNY_TREE_REPO}/${UNY_TREE_REF}/tend/pollinate.sh" -o /uny/git/tree/tend/pollinate.sh
fi

for dir in pkg git etc build ver; do
    ln -sfn "/$dir" "/uny/uny/$dir"
done
ln -sfn /nux /uny/uny/nux

source /uny/git/tree/tend/pollinate.sh

cp -L /etc/resolv.conf /uny/etc/resolv.conf 2>/dev/null || true

# 3. Upgrade toolchain/core packages and install trunk fruits (run on host so wget/curl & CA certs are available)
export UNY_AUTO_PAT="${UNY_AUTO_PAT:-}"
export GH_TOKEN="${GH_TOKEN:-}"
export UNY_TREE_REPO="${UNY_TREE_REPO:-unypkg/tree}"
export UNY_TREE_REF="${UNY_TREE_REF:-main}"
export UNY_FRUITS_REPO="${UNY_FRUITS_REPO:-unypkg/fruits}"

if [[ "${UNY_UPGRADE_PACKAGES:-yes}" == "yes" ]]; then
    echo ">>> Running unyp upgrade..."
    /uny/pkg/unypkg/bin/unyp upgrade || true
fi

if [[ -n "${UNY_TRUNK_FRUITS:-}" ]]; then
    echo ">>> Installing trunk fruits: ${UNY_TRUNK_FRUITS}"
    # shellcheck disable=SC2086
    /uny/pkg/unypkg/bin/unyp install ${UNY_TRUNK_FRUITS}
fi

# 4. Materialize updated generation & verify
snapshot_ver="$(date -u +%Y.%m)-b${GITHUB_RUN_NUMBER:-0}"
: > /uny/ver/manifest
for pdir in /uny/pkg/*/*; do
    [[ -d "$pdir" ]] || continue
    pkg_name="$(basename "$(dirname "$pdir")")"
    [[ "$pkg_name" == "unypkg" ]] && continue
    printf '%s\n' "${pdir#/uny/pkg/}" >> /uny/ver/manifest
done
sort -u /uny/ver/manifest -o /uny/ver/manifest

uny_materialize_generation "${snapshot_ver}-l0" /uny/ver/manifest /uny/ver/local

artifact_dir="${UNY_ARTIFACT_DIR:-$PWD/artifacts}"
mkdir -p "$artifact_dir"
verify_report="${artifact_dir}/verify-${snapshot_ver}.txt"
verify_rc=0
unyc <<'EOFUNY_VERIFY' >"$verify_report" 2>&1 || verify_rc=$?
/uny/pkg/unypkg/bin/unyp status
/uny/pkg/unypkg/bin/unyp verify
EOFUNY_VERIFY
cat "$verify_report"
if [[ "$verify_rc" -ne 0 ]]; then
    echo "ERROR: unyp verify failed (rc=$verify_rc)." >&2
    exit "$verify_rc"
fi

# 5. Pack & optionally publish
cp -f /uny/ver/manifest "${artifact_dir}/manifest-${snapshot_ver}.txt"
if [[ "$UNY_TEST_MODE" == "yes" ]]; then
    tag_prefix="${UNY_RELEASE_PREFIX}-test"
    archive_prefix="unypkg-${UNY_RELEASE_PREFIX}-test"
else
    tag_prefix="${UNY_RELEASE_PREFIX}"
    archive_prefix="unypkg-${UNY_RELEASE_PREFIX}"
fi

if [[ "$UNY_ARCHIVE_FORMAT" == "zst" ]]; then
    out_archive="${artifact_dir}/${archive_prefix}-${snapshot_ver}.tar.zst"
    tar --zstd -cf "$out_archive" -C /uny --exclude='./sources' --exclude='./build' --exclude='./cache' .
else
    out_archive="${artifact_dir}/${archive_prefix}-${snapshot_ver}.tar.xz"
    XZ_OPT="--threads=0" tar -cJpf "$out_archive" -C /uny --exclude='./sources' --exclude='./build' --exclude='./cache' .
fi

if [[ "$UNY_PUBLISH_RELEASE" == "yes" ]]; then
    tag_name="${tag_prefix}-${snapshot_ver}"
    if gh -R "$UNY_BASE_REPO" release view "$tag_name" >/dev/null 2>&1; then
        b_num=1
        ym_prefix="${snapshot_ver%-b*}"
        while gh -R "$UNY_BASE_REPO" release view "${tag_prefix}-${ym_prefix}-b${b_num}" >/dev/null 2>&1; do
            b_num=$((b_num + 1))
        done
        tag_name="${tag_prefix}-${ym_prefix}-b${b_num}"
    fi
    if [[ "$UNY_TEST_MODE" == "yes" ]]; then
        gh -R "$UNY_BASE_REPO" release create "$tag_name" --prerelease --target test --generate-notes \
            "$out_archive" "$verify_report" "${artifact_dir}/manifest-${snapshot_ver}.txt"
    else
        gh -R "$UNY_BASE_REPO" release create "$tag_name" --target main --generate-notes \
            "$out_archive" "$verify_report" "${artifact_dir}/manifest-${snapshot_ver}.txt"
    fi
fi
