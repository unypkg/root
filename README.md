# unypkg/root

> *Where the tree takes root.*

`unypkg/root` bootstraps the self-hosting `/uny` foundation from source (based on Linux From Scratch) and grows it through four stages—from raw upstream **seeds** to a cross-compiled **seedling**, a minimal self-hosting **sapling**, and a fruit-enriched **timber** rootfs ready for [`unypkg/tree`](https://github.com/unypkg/tree).

```
seeds (0) ──▶ seedling (1) ──▶ sapling (2) ──▶ timber (3) ──▶ unypkg/tree buds
```

## Growth Stages

| Stage | Script | Output | Description |
| :--- | :--- | :--- | :--- |
| **0. Seeds** | `unypkg-root-0-seeds.bash` | `/uny/sources/*` | Collects, verifies, and caches upstream source archives (`tar.zst` / `tar.xz`). |
| **1. Seedling** | `unypkg-root-1-grow-seedling.bash` | `seedling-*` | Cross-compiles the temporary bootstrap toolchain (`$UNY_TGT`) into `/uny`. |
| **2. Sapling** | `unypkg-root-2-grow-sapling.bash` | `sapling-*` | Enters the `unyc` chroot and builds the minimal self-hosting base system (`glibc`, `gcc`, `binutils`, `linux-api-headers`, `pkgconf`, core utilities) with `$ORIGIN/../dep` RPATH isolation and `/uny/ver/` generations. |
| **3. Timber** | `unypkg-root-3-grow-timber.bash` | `timber-*` | Fast-assembles the full build-ready rootfs in ~2 minutes by taking `sapling`, running `unyp upgrade` against [`harvest/fruits.idx`](https://github.com/unypkg/tree/blob/main/harvest/fruits.idx), and pre-installing the standard build-tool fruits (`m4`, `flex`, `bison`, `libtool`, `autoconf`, `automake`, `perl`, `gettext`, `bc`, `less`, `texinfo`)—this is the default image downloaded to build buds in `unypkg/tree`. |

## Workflows

- **`.github/workflows/unypkg-root-grow-seedling-and-sapling-test.yml`** — runs on `test` branch and publishes `seedling-test-*` / `sapling-test-*` prereleases to `unypkg/root`.
- **`.github/workflows/unypkg-root-grow-timber.yml`** — refreshes a `sapling` rootfs with updated toolchain/core fruits from `unypkg/fruits` and publishes `timber-*` (or `timber-test-*` prereleases).
- **`.github/workflows/unypkg-root-grow-seedling-and-sapling.yml`** — full production `seedling` → `sapling` build.
- **`.github/workflows/unypkg-root-grow-sapling-only.yml`** — rebuilds `sapling` from the latest `seedling` release.

## Ecosystem

- **[`unypkg/root`](https://github.com/unypkg/root)** — *the roots*: bootstrap toolchain and `/uny` base rootfs (`seedling`, `sapling`, `timber`).
- **[`unypkg/tree`](https://github.com/unypkg/tree)** — *the branches & buds*: package recipes (`buds/`), build helpers (`tend/`), and `harvest/fruits.idx`.
- **[`unypkg/fruits`](https://github.com/unypkg/fruits)** — *the harvest*: centralized split `.tar.zst` binary packages (`runtime`, `-dev`, `-doc`).
- **[`unypkg/unypkg`](https://github.com/unypkg/unypkg)** — *the gardener*: pure POSIX `sh` + `awk` package manager (`unyp`) and chroot runner (`unyc`).
