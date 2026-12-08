# unypkg/root

> *Where the tree takes root.*

`unypkg/root` bootstraps the self-hosting `/uny` foundation from source (based on Linux From Scratch) and grows it through four stages—from raw upstream **seeds** to a cross-compiled **seedling**, a minimal self-hosting **sapling**, and a fruit-enriched **trunk** rootfs ready for [unypkg/tree](https://github.com/unypkg/tree).

```
seeds (0) ──▶ seedling (1) ──▶ sapling (2) ──▶ trunk (3) ──▶ unypkg/tree buds
```

## Growth Stages

| Stage | Script | Output | Description |
| :--- | :--- | :--- | :--- |
| **0. Seeds** | `unypkg-root-0-seeds.bash` | `/uny/sources/*` | Collects, verifies, and caches upstream source archives. |
| **1. Seedling** | `unypkg-root-1-grow-seedling.bash` | `seedling-*` | Cross-compiles the temporary bootstrap toolchain into `/uny`. |
| **2. Sapling** | `unypkg-root-2-grow-sapling.bash` | `sapling-*` | Enters `unyc` and builds the minimal self-hosting base system with relative RPATH isolation and `/uny/ver` generations. |
| **3. Trunk** | `unypkg-root-3-grow-trunk.bash` | `trunk-*` | Fast-assembles the build-ready rootfs from `sapling` by running `unyp upgrade` against [fresh-fruits.idx](https://github.com/unypkg/tree/blob/main/harvest/fresh-fruits.idx) and pre-installing standard build tools. |

## Workflows

- **Grow Seedling and Sapling** (`unypkg-root-grow-seedling-and-sapling.yml`): Unified workflow supporting both production releases and `test_mode` prereleases, with optional `auto_cascade` to trunk and tree.
- **Grow Sapling Only** (`unypkg-root-grow-sapling-only.yml`): Rebuilds `sapling` from the latest `seedling` release.
- **Grow Trunk** (`unypkg-root-grow-trunk.yml`): Refreshes a `sapling` rootfs with updated fruits and publishes `trunk-*`.
- **Watch LFS Toolchain** (`watch-lfs.yml`): Daily check of LFS `stable-lfs` and `trunk-lfs` toolchain versions; triggers a full `seedling → sapling → trunk → tree` cascade when updated.

## Ecosystem

- **[unypkg/root](https://github.com/unypkg/root)** — *the roots*: bootstrap toolchain and `/uny` base rootfs (`seedling`, `sapling`, `trunk`).
- **[unypkg/tree](https://github.com/unypkg/tree)** — *the branches & buds*: package recipes, build tooling, and harvest indices.
- **[unypkg/fruits](https://github.com/unypkg/fruits)** — *the harvest*: centralized split `.tar.zst` binary packages.
- **[unypkg/unypkg](https://github.com/unypkg/unypkg)** — *the gardener*: `unyp` and `unyc`.
