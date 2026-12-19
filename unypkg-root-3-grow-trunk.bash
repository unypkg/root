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
export UNY_TRUNK_FRUITS="${UNY_TRUNK_FRUITS:-}"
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

if [[ -z "${UNY_TRUNK_FRUITS:-}" ]]; then
    if [[ -n "${UNY_TREE_DIR:-}" && -f "${UNY_TREE_DIR}/assortments/trunk.fruits" ]]; then
        UNY_TRUNK_FRUITS="$(awk '{ sub(/#.*/, ""); gsub(/^[[:space:]]+|[[:space:]]+$/, ""); if ($0 != "") print $0 }' "${UNY_TREE_DIR}/assortments/trunk.fruits" | tr '\n' ' ' | sed 's/ $//')"
    else
        UNY_TRUNK_FRUITS="$(curl -fsSL --retry 4 --retry-delay 3 "https://raw.githubusercontent.com/${UNY_TREE_REPO}/${UNY_TREE_REF}/assortments/trunk.fruits" | awk '{ sub(/#.*/, ""); gsub(/^[[:space:]]+|[[:space:]]+$/, ""); if ($0 != "") print $0 }' | tr '\n' ' ' | sed 's/ $//')"
    fi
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

unyc <<'EOFUNY_PRUNE'
active_gen="$(basename "$(readlink /nux 2>/dev/null || true)")"
if [ -z "$active_gen" ] || [ ! -d "/uny/ver/${active_gen}" ]; then
  printf 'unypkg-root: active generation is missing: %s\n' "${active_gen:-<empty>}" >&2
  exit 1
fi
for gen_dir in /uny/ver/*; do
  [ -d "$gen_dir" ] || continue
  gen_name="$(basename "$gen_dir")"
  [ "$gen_name" = "$active_gen" ] && continue
  rm -rf -- "$gen_dir"
done
/uny/pkg/unypkg/bin/unyp gc 1
EOFUNY_PRUNE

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

# 6. Pre-publish canary smoke test (extract staged trunk archive and test inside unyc)
echo ">>> Running pre-publish canary smoke test against staged trunk archive..."
canary_dir="$(mktemp -d)"
canary_backup=""
cleanup_canary() {
    if [[ -n "${canary_backup:-}" && -d "$canary_backup" ]]; then
        rm -rf /uny
        mv "$canary_backup" /uny
    fi
    if [[ -n "${canary_dir:-}" && -d "$canary_dir" ]]; then
        rm -rf "$canary_dir"
    fi
}
trap cleanup_canary EXIT

tar --auto-compress -xf "$out_archive" -C "$canary_dir"
mkdir -p "$canary_dir/etc/ssl/certs" "$canary_dir/tmp"
chmod 1777 "$canary_dir/tmp"
cp -L /etc/resolv.conf "$canary_dir/etc/resolv.conf" 2>/dev/null || true
if [[ ! -s "$canary_dir/etc/ssl/certs/ca-certificates.crt" && -s /etc/ssl/certs/ca-certificates.crt ]]; then
    cp -L /etc/ssl/certs/ca-certificates.crt "$canary_dir/etc/ssl/certs/ca-certificates.crt"
fi
canary_backup="$(mktemp -d -u)"
mv /uny "$canary_backup"
mv "$canary_dir" /uny

canary_rc=0
canary_report="${artifact_dir}/canary-${snapshot_ver}.txt"
unyc <<'EOFUNY_CANARY' >"$canary_report" 2>&1 || canary_rc=$?
set -eu
export PATH="/uny/nux/bin:/nux/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
export CURL_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt
export GIT_SSL_CAINFO=/etc/ssl/certs/ca-certificates.crt

echo "--- canary: rsign ---"
rsign --version
echo "--- canary: curl ---"
command -v curl wget || true
curl -fsSL -o /dev/null https://raw.githubusercontent.com/unypkg/tree/main/harvest/fresh-fruits.idx
echo "curl fetch OK"
echo "--- canary: unyp u ---"
/uny/pkg/unypkg/bin/unyp u
echo "--- canary: git ---"
git --version
echo "--- canary: python3 ---"
python3 --version
echo "--- canary: pkg-config ---"
pkg-config --version

echo "--- canary: gcc C test ---"
glibc_dir="$(find /uny/pkg/glibc -mindepth 1 -maxdepth 1 -type d | sort -V | tail -n 1)"
lah_dir="$(find /uny/pkg/linux-api-headers -mindepth 1 -maxdepth 1 -type d | sort -V | tail -n 1)"
gcc_dir="$(find /uny/pkg/gcc -mindepth 1 -maxdepth 1 -type d | sort -V | tail -n 1)"
tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT
printf '#include <stdio.h>\nint main(void) { puts("canary-c-ok"); return 0; }\n' > "$tmpdir/t.c"
gcc -isystem "${glibc_dir}/include" -isystem "${lah_dir}/include" -B"${glibc_dir}/lib" -L"${glibc_dir}/lib" "$tmpdir/t.c" -o "$tmpdir/tc"
"$tmpdir/tc"

echo "--- canary: g++ C++ test ---"
printf '#include <iostream>\nint main() { std::cout << "canary-cxx-ok" << std::endl; return 0; }\n' > "$tmpdir/t.cpp"
g++ -idirafter "${glibc_dir}/include" -idirafter "${lah_dir}/include" -B"${glibc_dir}/lib" -L"${glibc_dir}/lib" -L"${gcc_dir}/lib" -L"${gcc_dir}/lib64" -Wl,-rpath,"${gcc_dir}/lib64:${gcc_dir}/lib" "$tmpdir/t.cpp" -o "$tmpdir/tcpp"
"$tmpdir/tcpp"
echo "--- canary: ALL PASSED ---"
EOFUNY_CANARY

cat "$canary_report"
rm -rf /uny
if [[ -n "$canary_backup" && -d "$canary_backup" ]]; then
    mv "$canary_backup" /uny
    canary_backup=""
fi
canary_dir=""
if [[ "$canary_rc" -ne 0 ]]; then
    echo "ERROR: Pre-publish canary smoke test failed (rc=$canary_rc). Aborting trunk publication so N-1 remains live." >&2
    exit "$canary_rc"
fi

# 7. Build, verify, canary-test, and pack lug bootstrap rootfs
echo ">>> Building lug minimal bootstrap rootfs..."
if [[ -n "${UNY_TREE_DIR:-}" && -f "${UNY_TREE_DIR}/assortments/lug.fruits" ]]; then
    UNY_LUG_FRUITS="$(awk '{ sub(/#.*/, ""); gsub(/^[[:space:]]+|[[:space:]]+$/, ""); if ($0 != "") print $0 }' "${UNY_TREE_DIR}/assortments/lug.fruits" | tr '\n' ' ' | sed 's/ $//')"
else
    UNY_LUG_FRUITS="$(curl -fsSL --retry 4 --retry-delay 3 "https://raw.githubusercontent.com/${UNY_TREE_REPO}/${UNY_TREE_REF}/assortments/lug.fruits" | awk '{ sub(/#.*/, ""); gsub(/^[[:space:]]+|[[:space:]]+$/, ""); if ($0 != "") print $0 }' | tr '\n' ' ' | sed 's/ $//')"
fi
if [[ -z "${UNY_LUG_FRUITS:-}" ]]; then
    echo "ERROR: Failed to resolve non-empty assortments/lug.fruits." >&2
    exit 1
fi
echo ">>> lug fruits: ${UNY_LUG_FRUITS}"

lug_arch="$(uname -m)"
lug_backup="$(mktemp -d -u)"
mv /uny "$lug_backup"
canary_backup="$lug_backup"
mkdir -p /uny/pkg/unypkg /uny/git/unypkg/lib /uny/git/tree/tend /uny/build /uny/tmp /uny/ver /uny/etc/ssl/certs /uny/uny
chmod 1777 /uny/tmp

if [[ -n "${UNY_UNYPKG_DIR:-}" && -d "$UNY_UNYPKG_DIR" ]]; then
    cp -a "$UNY_UNYPKG_DIR"/* /uny/pkg/unypkg/
else
    cp -a "$lug_backup/pkg/unypkg"/* /uny/pkg/unypkg/
fi
chmod +x /uny/pkg/unypkg/bin/unyp /uny/pkg/unypkg/bin/unyc
ln -sf /uny/pkg/unypkg/bin/unyp /bin/unyp
ln -sf /uny/pkg/unypkg/bin/unyc /bin/unyc
ln -sf /uny/pkg/unypkg/lib/core.sh /uny/git/unypkg/lib/core.sh

if [[ -n "${UNY_TREE_DIR:-}" && -f "$UNY_TREE_DIR/tend/pollinate.sh" ]]; then
    cp -a "$UNY_TREE_DIR/tend/pollinate.sh" /uny/git/tree/tend/pollinate.sh
else
    cp -a "$lug_backup/git/tree/tend/pollinate.sh" /uny/git/tree/tend/pollinate.sh
fi
for dir in pkg git etc build ver; do
    ln -sfn "/$dir" "/uny/uny/$dir"
done
ln -sfn /nux /uny/uny/nux
cp -L /etc/resolv.conf /uny/etc/resolv.conf 2>/dev/null || true
if [[ -s /etc/ssl/certs/ca-certificates.crt ]]; then
    cp -L /etc/ssl/certs/ca-certificates.crt /uny/etc/ssl/certs/ca-certificates.crt
fi

# shellcheck disable=SC2086
UNY_REQUIRE_SIG=1 /uny/pkg/unypkg/bin/unyp install ${UNY_LUG_FRUITS}

: > /uny/ver/manifest
for pdir in /uny/pkg/*/*; do
    [[ -d "$pdir" ]] || continue
    pkg_name="$(basename "$(dirname "$pdir")")"
    [[ "$pkg_name" == "unypkg" ]] && continue
    printf '%s\n' "${pdir#/uny/pkg/}" >> /uny/ver/manifest
done
sort -u /uny/ver/manifest -o /uny/ver/manifest

# shellcheck source=/dev/null
source /uny/git/tree/tend/pollinate.sh
uny_materialize_generation "${snapshot_ver}-lug" /uny/ver/manifest /uny/ver/local

active_lug_gen="$(basename "$(readlink /uny/nux 2>/dev/null || true)")"
if [[ -z "$active_lug_gen" || ! -d "/uny/ver/${active_lug_gen}" ]]; then
    echo "ERROR: lug active generation is missing: ${active_lug_gen:-<empty>}" >&2
    exit 1
fi
for gen_dir in /uny/ver/*; do
    [[ -d "$gen_dir" ]] || continue
    gen_name="$(basename "$gen_dir")"
    [[ "$gen_name" == "$active_lug_gen" ]] && continue
    rm -rf -- "$gen_dir"
done

lug_verify_report="${artifact_dir}/lug-verify-${snapshot_ver}.txt"
lug_verify_rc=0
unyc <<'EOFUNY_LUG_VERIFY' >"$lug_verify_report" 2>&1 || lug_verify_rc=$?
/uny/pkg/unypkg/bin/unyp verify
EOFUNY_LUG_VERIFY
cat "$lug_verify_report"
if [[ "$lug_verify_rc" -ne 0 ]]; then
    echo "ERROR: lug unyp verify failed (rc=$lug_verify_rc)." >&2
    exit "$lug_verify_rc"
fi
for counter in broken_symlinks=0 missing_libs=0 missing_interps=0 bad_rpaths=0 missing_splits=0; do
    if ! grep -q "$counter" "$lug_verify_report"; then
        echo "ERROR: lug unyp verify missing expected $counter." >&2
        exit 1
    fi
done

lug_canary_report="${artifact_dir}/lug-canary-${snapshot_ver}.txt"
lug_canary_rc=0
unyc <<'EOFUNY_LUG_CANARY' >"$lug_canary_report" 2>&1 || lug_canary_rc=$?
set -eu
export PATH="/uny/nux/bin:/nux/bin:/usr/bin:/bin:/usr/sbin:/sbin"
echo "--- lug canary: zstd ---"
zstd --version
echo "--- lug canary: rsign ---"
rsign --version
echo "--- lug canary: curl ---"
curl --version
echo "--- lug canary: ALL PASSED ---"
EOFUNY_LUG_CANARY
cat "$lug_canary_report"
if [[ "$lug_canary_rc" -ne 0 ]]; then
    echo "ERROR: lug canary checks failed (rc=$lug_canary_rc)." >&2
    exit "$lug_canary_rc"
fi

lug_gz="${artifact_dir}/lug-${lug_arch}.tar.gz"
lug_zst="${artifact_dir}/lug-${lug_arch}.tar.zst"
tar -C /uny --exclude='./sources' --exclude='./build' --exclude='./cache' -cf - . | gzip -9 > "$lug_gz"
tar -C /uny --exclude='./sources' --exclude='./build' --exclude='./cache' -cf - . | zstd -T0 -19 -o "$lug_zst"
(
    cd "$artifact_dir"
    sha256sum "lug-${lug_arch}.tar.gz" > "lug-${lug_arch}.tar.gz.sha256"
    sha256sum "lug-${lug_arch}.tar.zst" > "lug-${lug_arch}.tar.zst.sha256"
)
ls -lh "$lug_gz" "$lug_zst" "${lug_gz}.sha256" "${lug_zst}.sha256"

rm -rf /uny
mv "$lug_backup" /uny
canary_backup=""

# Note: Old trunk releases are intentionally retained (N-1 rollback safety).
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
            "$out_archive" "$verify_report" "${artifact_dir}/manifest-${snapshot_ver}.txt" \
            "$lug_gz" "$lug_zst" "${lug_gz}.sha256" "${lug_zst}.sha256" "$lug_verify_report"
    else
        gh -R "$UNY_BASE_REPO" release create "$tag_name" --target main --generate-notes \
            "$out_archive" "$verify_report" "${artifact_dir}/manifest-${snapshot_ver}.txt" \
            "$lug_gz" "$lug_zst" "${lug_gz}.sha256" "${lug_zst}.sha256" "$lug_verify_report"
    fi
fi
