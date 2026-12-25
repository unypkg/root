# unypkg/root

> *Where the tree takes root.*

`unypkg/root` bootstraps the self-hosting `/uny` foundation from source (based on Linux From Scratch) and grows it through four stages—from raw upstream **seeds** to a cross-compiled **seedling**, a minimal self-hosting **sapling**, and a fruit-enriched **trunk** rootfs ready for [unypkg/tree](https://github.com/unypkg/tree).

```text
seeds (0) ──▶ seedling (1) ──▶ sapling (2) ──▶ trunk (3) ──▶ unypkg/tree bloom
```

## Growth Stages

| Stage | Script | Output | Description |
| :--- | :--- | :--- | :--- |
| **0. Seeds** | `unypkg-root-0-seeds.bash` | `/uny/sources/*` | Collects, verifies, and caches upstream source archives. |
| **1. Seedling** | `unypkg-root-1-grow-seedling.bash` | `seedling-*` | Cross-compiles the temporary bootstrap toolchain into `/uny`. |
| **2. Sapling** | `unypkg-root-2-grow-sapling.bash` | `sapling-*` | Enters `unyc` and builds the minimal self-hosting base system with relative RPATH isolation and `/uny/ver` generations. |
| **3. Trunk** | `unypkg-root-3-grow-trunk.bash` | `trunk-*` | Fast-assembles the build-ready rootfs from `sapling` using `assortments/trunk.fruits` from `unypkg/tree`, upgrades against [fresh-fruits.idx](https://github.com/unypkg/tree/blob/main/harvest/fresh-fruits.idx), prunes superseded `/uny/ver` generations (`unyp gc 1`), and runs a pre-publish `unyc` canary gate (including C/C++ compile tests). |

## Workflows

- **Grow Seedling and Sapling** (`.github/workflows/unypkg-root-grow-seedling-and-sapling.yml`): Unified workflow supporting both production releases and `test_mode` prereleases, with optional `auto_cascade` to trunk and tree.
- **Grow Seedling and Sapling (Test)** (`.github/workflows/unypkg-root-grow-seedling-and-sapling-test.yml`): Dedicated test-mode dispatch for `seedling-test-*` / `sapling-test-*`.
- **Grow Sapling Only** (`.github/workflows/unypkg-root-grow-sapling-only.yml`): Rebuilds `sapling` from the latest `seedling` release.
- **Grow Trunk** (`.github/workflows/unypkg-root-grow-trunk.yml`): Weekly (Sunday `04:41 UTC`), manual, and one-way `unypkg/tree` `gardener` refresh of `sapling` with updated fruits, publishing `trunk-*` (never dispatches `unypkg/tree`).
- **Watch LFS Toolchain** (`.github/workflows/watch-lfs.yml`): Daily (`03:23 UTC`) check of LFS `stable-lfs` and `trunk-lfs` toolchain versions; updates `.lfs-state` and triggers a full `seedling → sapling → trunk → tree` cascade when updated.

## Documentation

For repository rules, stage contracts, and CI details, see [AGENTS.md](AGENTS.md) and [docs/INDEX.md](docs/INDEX.md).

## Ecosystem

| Repository                                            | Role                                                                                                                    |
| :---------------------------------------------------- | :---------------------------------------------------------------------------------------------------------------------- |
| [`unypkg/root`](https://github.com/unypkg/root)       | _The roots_: bootstrap toolchain and `/uny` base rootfs (`seedling`, `sapling`, `trunk`).                               |
| [`unypkg/tree`](https://github.com/unypkg/tree)       | _The branches & bloom_: split package recipes (`bloom/`), build/DAG tooling (`tend/`), and signed indices (`harvest/`). |
| [`unypkg/pollen`](https://github.com/unypkg/pollen)   | _The pollen_: immutable, reproducible vendored source tarballs (GitHub Releases archive).                               |
| [`unypkg/fruits`](https://github.com/unypkg/fruits)   | _The harvest_: centralized, immutable split `.tar.zst` binary packages and `.sha256` checksums.                         |
| [`unypkg/unypkg`](https://github.com/unypkg/unypkg)   | _The gardener_: pure POSIX `sh` package manager (`unyp`) and chroot runner (`unyc`).                                    |
| [`unypkg/.github`](https://github.com/unypkg/.github) | _Org profile_: GitHub organization banner and profile README.                                                           |
