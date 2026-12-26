# AGENTS.md — unypkg/root

## Purpose & Boundaries
- **Owns:** The four-stage LFS-based bootstrap scripts (`unypkg-root-0-seeds.bash` through `unypkg-root-3-grow-trunk.bash`), `.lfs-state`, and rootfs build/watch CI workflows (`.github/workflows/`).
- **Does NOT own:** Package recipes or harvest indices (`unypkg/tree`), vendored source archives (`unypkg/pollen`), binary fruit releases (`unypkg/fruits`), or the package manager CLI (`unypkg/unypkg`).

## Engineering Philosophy
- KISS: self-contained Bash stage scripts with explicit error checks and clean trap handling.
- Ground truth only: keep docs and workflows strictly aligned with the current `main` branch.

## Mandatory Verification Commands
Run before committing edits to bootstrap scripts:
```bash
bash -n unypkg-root-*.bash
shellcheck -S warning unypkg-root-*.bash
```

## Core Invariants & Non-Obvious Gotchas
- **Sequential stage contract:** `seeds (0) -> seedling (1) -> sapling (2) -> trunk (3)`. Do not skip stages without passing a matching upstream release (`seedling-*` / `sapling-*`).
- **Checked-out `trunk.fruits`:** `unypkg-root-3-grow-trunk.bash` reads `_tree/assortments/trunk.fruits` from the checked-out `unypkg/tree` repo to avoid raw CDN lag.
- **Pre-publish `unyc` canary gate:** `trunk` builds must pass the `unyc` canary checks (including C/C++ compile tests with explicit `/uny` paths and `-Wl,-rpath` for `libstdc++.so.6`) before publishing.
- **Generation pruning:** `grow-trunk` prunes superseded `/uny/ver` generations and runs `unyp gc 1` before archiving.
- **Trap exit safety:** `cleanup_canary` `EXIT` trap must never mask a clean run with a non-zero exit code.
- **Standalone `/etc/uny` symlink:** Guard `/etc/uny` symlink comparisons with `cd -P` for standalone `unynux` compatibility.
- **One-way `tree` → `root` flow:** `unypkg-root-grow-trunk.yml` is dispatched one-way by `unypkg/tree`'s `gardener` when `assortments/trunk.fruits` packages update (plus weekly schedule / manual dispatch). `unypkg/root` must never dispatch `grow-tree.yml` or `gardener.yml` back into `unypkg/tree`.
- **`UNY_PUBLISH_RELEASE` chroot guard:** Both `UNY_TEST_MODE=yes` and production `else` branches of `gh release create` must sit inside `if [[ "${UNY_PUBLISH_RELEASE:-yes}" == "yes" && -n "${GH_TOKEN:-}" ]]` so self-hosted `unyc` chroot runs (`UNY_PUBLISH_RELEASE=no`) never call `gh`.
- **No CDN lag / seedling overwrite for `pollinate.sh`:** `unypkg-root-grow-seedling-and-sapling.yml` sparse-checkouts `unypkg/tree` (`tend/`) to `_tree` and passes `UNY_TREE_DIR="$PWD/_tree"`. In `unypkg-root-2-grow-sapling.bash`, re-copy `$UNY_TREE_DIR/tend/pollinate.sh` **after** extracting the seedling tarball so the tarball's baked copy never overwrites it.
- **Seed `/uny/cache` from `_tree/harvest` in `grow-trunk`:** A fresh `sapling` rootfs does not yet contain `rsign2`, so `unypkg-root-3-grow-trunk.bash` copies `_tree/harvest/*.idx*` into `/uny/cache/` before running `unyp upgrade` / `unyp install`.
- **Stage 0 pollen vault (`UNY_SEEDS_MODE=vault`):** `unypkg-root-0-seeds.bash` defaults to `vault` mode, fetching every Stage 0 tarball/patch strictly from `unypkg/pollen` (`seeds-vault.env` + `seeds-manifest.sha256`) with SHA-256 verification and zero upstream mirror fetches. Only `.github/workflows/vault-seeds.yml` runs `UNY_SEEDS_MODE=collect`.

## Documentation & Context Maintenance
- Always read [docs/INDEX.md](docs/INDEX.md) first when touching a subsystem, then load only the specific `docs/*.md` file you need.
- Whenever bootstrap stages, canary checks, `.lfs-state`, or CI workflows change, **update `AGENTS.md`, the relevant `docs/*.md`, and `docs/INDEX.md` in the same commit**.
