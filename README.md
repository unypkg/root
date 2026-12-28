# unypkg/root

> *Where the tree takes root.*

`unypkg/root` bootstraps the self-hosting `/uny` foundation from source (based on Linux From Scratch) and grows it through four stages—from raw upstream **seeds** to a cross-compiled **seedling**, a minimal self-hosting **sapling**, and a fruit-enriched **trunk** rootfs ready for [unypkg/tree](https://github.com/unypkg/tree).

```text
0-seeds ──▶ 1-seedling ──▶ 2-sapling ──▶ 3-trunk ──▶ unypkg/tree bloom
```

## Growth Stages

| Stage | Folder / Script | Output | Description |
| :--- | :--- | :--- | :--- |
| **0. Seeds** | `0-seeds/collect-seeds.bash` | `/uny/sources/*` | Fetches SHA-256-verified seeds from `unypkg/pollen` (`vault` mode default), or collects from upstream (`collect` mode). |
| **1. Seedling** | `1-seedling/grow-seedling.bash` | `seedling-*` | Cross-compiles the temporary bootstrap toolchain into `/uny` (self-hosted in trunk chroot by default, or Ubuntu host bootstrap). |
| **2. Sapling** | `2-sapling/grow-sapling.bash` | `sapling-*` | Enters `unyc` and builds the minimal self-hosting base system with relative RPATH isolation and `/uny/ver` generations. |
| **3. Trunk** | `3-trunk/grow-trunk.bash` | `trunk-*` | Fast-assembles the build-ready rootfs from `sapling` using `assortments/trunk.fruits` from `unypkg/tree`, upgrades against [fresh-fruits.idx](https://github.com/unypkg/tree/blob/main/harvest/fresh-fruits.idx), prunes superseded `/uny/ver` generations (`unyp gc 1`), and runs a pre-publish `unyc` canary gate (including C/C++ compile tests). |

## Workflows

All workflows are thin orchestrators calling scripts in their corresponding stage folders:

- **0 - Collect Seeds** (`.github/workflows/0-collect-seeds.yaml`): Collects Stage 0 LFS sources (`UNY_SEEDS_MODE=collect`), publishes immutable `seeds-*` releases to `unypkg/pollen`, and updates `0-seeds/seeds-vault.env` + `0-seeds/seeds-manifest.sha256`.
- **1 - Grow Seedling** (`.github/workflows/1-grow-seedling.yaml`): Builds `seedling-*` (default `self_host: true`, or `false` for Ubuntu host bootstrap).
- **2 - Grow Sapling** (`.github/workflows/2-grow-sapling.yaml`): Builds `sapling-*` from the latest `seedling` release (or artifact).
- **3 - Grow Trunk** (`.github/workflows/3-grow-trunk.yaml`): Weekly (Sunday `04:41 UTC`), manual, and one-way `unypkg/tree` `gardener` refresh of `sapling` with updated fruits, publishing `trunk-*` (never dispatches `unypkg/tree`).
- **Grow Root to Trunk** (`.github/workflows/grow-root-to-trunk.yaml`): Full orchestrator chaining `0-collect-seeds` → `1-grow-seedling` → `2-grow-sapling` → `3-grow-trunk` via `workflow_call`, with `build_mode` (`self-hosted` default or `ubuntu-bootstrap`).
- **Watch LFS Toolchain** (`.github/workflows/watch-lfs.yaml`): Daily (`03:23 UTC`) check of LFS `stable-lfs` and `trunk-lfs` toolchain versions; updates `.lfs-state` and dispatches `grow-root-to-trunk.yaml` when updated.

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
