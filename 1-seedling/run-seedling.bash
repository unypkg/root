#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
repo_root="$(cd "${script_dir}/.." && pwd)"
self_host="${UNY_SELF_HOST:-true}"

next_build_num() {
    local repo="$1" prefix="$2" ym="$3" max_b
    max_b="$(gh release list -R "$repo" --limit 100 --json tagName -q '.[] | .tagName' 2>/dev/null | sed -n "s|^${prefix}-${ym}-b\([0-9][0-9]*\)\$|\1|p" | sort -n | tail -n 1 || true)"
    echo "$((${max_b:-0} + 1))"
}

seedling_prefix="seedling"
[[ "${UNY_TEST_MODE:-no}" == "yes" ]] && seedling_prefix="seedling-test"
ym_now="$(date -u +%Y.%m)"
if [[ -n "${GH_TOKEN:-}" ]]; then
    seedling_build_num="$(next_build_num "${UNY_TEST_REPO:-unypkg/root}" "$seedling_prefix" "$ym_now")"
else
    seedling_build_num="${GITHUB_RUN_NUMBER:-0}"
fi
export GITHUB_RUN_NUMBER="$seedling_build_num"

mkdir -p "${repo_root}/artifacts"

if [[ "$self_host" == "true" ]]; then
    echo "Bootstrapping self-hosting trunk chroot..."
    sudo mkdir -p /uny-host /uny-target/sources /uny-target-artifacts
    sudo mv "${repo_root}/_sources_cache/sources/"* /uny-target/sources/

    trunk_tag="$(gh release list -R unypkg/root --limit 50 --json tagName,isPrerelease -q '[.[] | select((.isPrerelease | not) and (.tagName | startswith("trunk-")))][0].tagName')"
    gh release download "$trunk_tag" -R unypkg/root -p "unypkg-*.tar.*" -D /tmp/uny-trunk-dl
    trunk_arc="$(find /tmp/uny-trunk-dl -maxdepth 1 -type f ! -name '*-logs-*' | head -n 1)"
    sudo tar --auto-compress -xf "$trunk_arc" -C /uny-host
    sudo ln -sfn /uny-host /uny
    # trunk ships /uny/pkg/unypkg/{bin,lib} as symlinks; unlink before overlaying _unypkg.
    for entry in "${repo_root}/_unypkg/"*; do
        name="$(basename "$entry")"
        if [[ -L "/uny-host/pkg/unypkg/${name}" ]]; then
            sudo rm -f "/uny-host/pkg/unypkg/${name}"
        fi
    done
    sudo cp -a "${repo_root}/_unypkg/"* /uny-host/pkg/unypkg/
    sudo chmod +x /uny-host/pkg/unypkg/bin/unyp /uny-host/pkg/unypkg/bin/unyc
    sudo ln -sf /uny-host/pkg/unypkg/bin/unyp /bin/unyp
    sudo ln -sf /uny-host/pkg/unypkg/bin/unyc /bin/unyc

    for dep in gperf python pkgconf git rsync ninja util-linux meson patchelf; do
        if [[ ! -d "/uny-host/pkg/${dep}" ]]; then
            sudo unyp si "$dep" || true
        fi
    done

    if [[ -L /uny-host/nux ]]; then
        nux_target="$(readlink /uny-host/nux)"
        sudo ln -sfn "${nux_target#/uny}" /uny-host/nux
    fi
    [[ -L /uny-host/usr/bin ]] && sudo rm -f /uny-host/usr/bin
    sudo mkdir -p /uny-host/usr/bin
    [[ -L /uny-host/bin ]] || sudo mkdir -p /uny-host/bin
    sudo ln -sfn /nux/bin/env /uny-host/usr/bin/env
    sudo ln -sfn /nux/bin/bash /uny-host/usr/bin/bash
    sudo ln -sfn /nux/bin/sh /uny-host/usr/bin/sh
    sudo ln -sfn /uny/pkg/unypkg/bin/unyc /uny-host/usr/bin/unyc
    sudo ln -sfn /uny/pkg/unypkg/bin/unyp /uny-host/usr/bin/unyp

    for tool in mount umount mountpoint chroot; do
        if [[ ! -e "/uny-host/usr/bin/${tool}" ]]; then
            found="$(sudo find /uny-host/pkg /uny-host/usr /uny-host/bin /uny-host/sbin -maxdepth 5 \( -type f -o -type l \) -name "$tool" 2>/dev/null | head -n 1 || true)"
            if [[ -n "$found" ]]; then
                sudo ln -sfn "${found#/uny-host}" "/uny-host/usr/bin/${tool}"
                echo "Linked ${tool} -> ${found#/uny-host}"
            fi
        fi
    done
    sudo ls -la /uny-host/usr/bin/mount /uny-host/usr/bin/umount /uny-host/usr/bin/mountpoint /uny-host/usr/bin/unyc

    if [[ -d /uny-host/bin && ! -L /uny-host/bin ]]; then
        sudo ln -sfn /nux/bin/bash /uny-host/bin/bash
        sudo ln -sfn /nux/bin/sh /uny-host/bin/sh
    fi

    sudo mkdir -p /uny-host/self-host-bin
    glibc_dir="$(find /uny-host/pkg/glibc -mindepth 1 -maxdepth 1 -type d | sort | head -n 1)"
    glibc_rel="/uny/pkg/glibc/$(basename "$glibc_dir")"
    gcc_dir="$(find /uny-host/pkg/gcc -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort | head -n 1 || true)"
    gcc_rel=""
    [[ -n "$gcc_dir" ]] && gcc_rel="/uny/pkg/gcc/$(basename "$gcc_dir")"
    lib_paths="${glibc_rel}/lib${gcc_rel:+:${gcc_rel}/lib:${gcc_rel}/lib64}"
    lah_dir="$(find /uny-host/pkg/linux-api-headers -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort | head -n 1 || true)"
    lah_rel=""
    [[ -n "$lah_dir" ]] && lah_rel="/uny/pkg/linux-api-headers/$(basename "$lah_dir")"

    for cc_name in gcc g++ cc c++; do
        target_bin="/nux/bin/${cc_name}"
        [[ "$cc_name" == "cc" ]] && target_bin="/nux/bin/gcc"
        [[ "$cc_name" == "c++" ]] && target_bin="/nux/bin/g++"
        {
            printf '#!/bin/sh\n'
            printf 'export LIBRARY_PATH="%s"\n' "$lib_paths"
            printf 'for _a in "$@"; do\n'
            # shellcheck disable=SC2016
            printf '  case "$_a" in\n'
            printf '  -c|-S|-E|-M|-MM) exec %s -idirafter "%s/include" %s "$@" ;;\n' "$target_bin" "$glibc_rel" "${lah_rel:+-idirafter \"${lah_rel}/include\"}"
            printf '  esac\n'
            printf 'done\n'
            printf 'exec %s -idirafter "%s/include" %s -Wl,-rpath,"%s" -Wl,--dynamic-linker="%s/lib/ld-linux-x86-64.so.2" "$@"\n' "$target_bin" "$glibc_rel" "${lah_rel:+-idirafter \"${lah_rel}/include\"}" "$lib_paths" "$glibc_rel"
        } | sudo tee "/uny-host/self-host-bin/${cc_name}" >/dev/null
        sudo chmod +x "/uny-host/self-host-bin/${cc_name}"
    done

    sudo rm -rf /uny-host/uny
    sudo mkdir -p /uny-host/uny /uny-host/artifacts /uny-host/build /uny-target/pkg /uny-target/git/tree/tend /uny-host/etc/ssl/certs
    sudo cp -L /etc/resolv.conf /uny-host/etc/resolv.conf 2>/dev/null || true
    sudo cp -L /etc/ssl/certs/ca-certificates.crt /uny-host/etc/ssl/certs/ca-certificates.crt 2>/dev/null || true
    sudo cp -a "${repo_root}/_tree/tend/pollinate.sh" /uny-target/git/tree/tend/pollinate.sh
    # Sanitized /nux/bin/* scripts in trunk use #!/uny/nux/bin/<interp>; point /uny/nux at host /nux during self-host build.
    sudo ln -sfn /nux /uny-target/nux
    sudo mount --bind /uny-target /uny-host/uny
    sudo mount --bind /uny-host/pkg /uny-target/pkg
    sudo mount --bind "${repo_root}/artifacts" /uny-host/artifacts
    sudo cp "${script_dir}/grow-seedling.bash" /uny-host/build/seedling.bash
    sudo chmod +x /uny-host/build/seedling.bash

    {
        printf 'set -e\n'
        printf 'export PATH="/nux/bin:/usr/bin:/bin:/usr/sbin:/sbin"\n'
        printf 'export UNY_SELF_HOST=yes\n'
        printf 'export UNY_ARTIFACT_DIR=/artifacts\n'
        printf 'export UNY_SEPARATE_SOURCES=yes\n'
        printf 'export UNY_AUTO_PAT=%q\n' "${UNY_AUTO_PAT:-}"
        printf 'export GH_TOKEN=%q\n' "${GH_TOKEN:-}"
        printf 'export GITHUB_RUN_NUMBER=%q\n' "${GITHUB_RUN_NUMBER:-}"
        printf 'export UNY_TEST_MODE=%q\n' "${UNY_TEST_MODE:-no}"
        printf 'export UNY_TEST_REPO=%q\n' "${UNY_TEST_REPO:-unypkg/root}"
        printf 'export UNY_CREATE_REPOS=%q\n' "${UNY_CREATE_REPOS:-no}"
        printf 'export UNY_CHECK_NEWER=%q\n' "${UNY_CHECK_NEWER:-no}"
        printf 'export UNY_RUN_TESTS=%q\n' "${UNY_RUN_TESTS:-no}"
        printf 'export UNY_ARCHIVE_FORMAT=%q\n' "${UNY_ARCHIVE_FORMAT:-zst}"
        printf 'export UNY_PUBLISH_RELEASE=no\n'
        printf 'export UNY_UNYPKG_REF=%q\n' "${UNY_UNYPKG_REF:-release}"
        printf 'export UNY_TOOLCHAIN_SOURCE=%q\n' "${UNY_TOOLCHAIN_SOURCE:-stable-lfs}"
        printf '/build/seedling.bash\n'
    } | sudo unyc

    sudo umount /uny-host/artifacts /uny-target/pkg /uny-host/uny
    sudo rm -f /uny

    if [[ "${UNY_PUBLISH_RELEASE:-yes}" == "yes" && -n "${GH_TOKEN:-}" ]]; then
        seedling_archive="$(find "${repo_root}/artifacts" -maxdepth 1 -type f -name 'unypkg-seedling-*.tar.*' | head -n 1)"
        if [[ -n "$seedling_archive" ]]; then
            arc_base="$(basename "$seedling_archive")"
            arc_ver="${arc_base#unypkg-seedling-}"
            arc_ver="${arc_ver#test-}"
            arc_ver="${arc_ver%.tar.*}"
            if [[ "${UNY_TEST_MODE:-no}" == "yes" ]]; then
                seedling_tag="seedling-test-${arc_ver}"
                gh -R "${UNY_TEST_REPO:-unypkg/root}" release create "$seedling_tag" --prerelease --generate-notes "$seedling_archive"
            else
                seedling_tag="seedling-${arc_ver}"
                gh -R "${UNY_TEST_REPO:-unypkg/root}" release create "$seedling_tag" --generate-notes "$seedling_archive"
            fi
        fi
    fi
else
    echo "Bootstrapping seedling on Ubuntu host..."
    sudo mkdir -p /uny/sources
    sudo mv "${repo_root}/_sources_cache/sources/"* /uny/sources/
    chmod +x "${script_dir}/grow-seedling.bash"
    sudo env \
        UNY_UNYPKG_DIR="${repo_root}/_unypkg" \
        UNY_TREE_DIR="${repo_root}/_tree" \
        UNY_ARTIFACT_DIR="${repo_root}/artifacts" \
        UNY_SEPARATE_SOURCES="yes" \
        UNY_AUTO_PAT="${UNY_AUTO_PAT:-}" \
        GH_TOKEN="${GH_TOKEN:-}" \
        GITHUB_RUN_NUMBER="${GITHUB_RUN_NUMBER:-}" \
        UNY_TEST_MODE="${UNY_TEST_MODE:-no}" \
        UNY_TEST_REPO="${UNY_TEST_REPO:-unypkg/root}" \
        UNY_CREATE_REPOS="${UNY_CREATE_REPOS:-no}" \
        UNY_CHECK_NEWER="${UNY_CHECK_NEWER:-no}" \
        UNY_RUN_TESTS="${UNY_RUN_TESTS:-no}" \
        UNY_ARCHIVE_FORMAT="${UNY_ARCHIVE_FORMAT:-zst}" \
        UNY_PUBLISH_RELEASE="${UNY_PUBLISH_RELEASE:-yes}" \
        UNY_UNYPKG_REF="${UNY_UNYPKG_REF:-release}" \
        UNY_TOOLCHAIN_SOURCE="${UNY_TOOLCHAIN_SOURCE:-stable-lfs}" \
        "${script_dir}/grow-seedling.bash"
fi
