# AGENTS.md — unypkg/root

## Purpose & Boundaries
- **Owns:** The four stage directories (`0-seeds/`, `1-seedling/`, `2-sapling/`, `3-trunk/`), `.lfs-state`, `watch-lfs.bash`, and thin orchestrator CI workflows (`.github/workflows/*.yaml`).
- **Does NOT own:** Package recipes or harvest indices (`unypkg/tree`), vendored source archives (`unypkg/pollen`), binary fruit releases (`unypkg/fruits`), or the package manager CLI (`unypkg/unypkg`).

## Engineering Philosophy
- KISS: self-contained stage scripts with explicit error checks and clean trap handling.
- Thin workflows: `.github/workflows/*.yaml` files are orchestrators only — no embedded Python scripts or multiline heredocs inside workflow YAML. Put all logic in the corresponding stage folder (`0-seeds/`, `1-seedling/`, `2-sapling/`, `3-trunk/`).
- Ground truth only: keep docs and workflows strictly aligned with the current `main` branch.

## Mandatory Verification Commands
Run before committing edits to scripts or workflows:
```bash
bash -n 0-seeds/*.bash 1-seedling/*.bash 2-sapling/*.bash 3-trunk/*.bash watch-lfs.bash
shellcheck -S warning 0-seeds/*.bash 1-seedling/*.bash 2-sapling/*.bash 3-trunk/*.bash watch-lfs.bash
```

## Core Invariants & Non-Obvious Gotchas
- **Sequential stage contract:** `0-seeds -> 1-seedling -> 2-sapling -> 3-trunk`. Do not skip stages without passing a matching upstream release (`seedling-*` / `sapling-*`).
- **Checked-out `trunk.fruits`:** `3-trunk/resolve-assortment.bash` reads `_tree/assortments/trunk.fruits` from the checked-out `unypkg/tree` repo to avoid raw CDN lag.
- **Pre-publish `unyc` canary gate:** `trunk` builds must pass the `unyc` canary checks (including C/C++ compile tests with explicit `/uny` paths and `-Wl,-rpath` for `libstdc++.so.6`) before publishing.
- **Generation pruning:** `3-trunk/grow-trunk.bash` prunes superseded `/uny/ver` generations and runs `unyp gc 1` before archiving.
- **Trap exit safety:** `cleanup_canary` `EXIT` trap must never mask a clean run with a non-zero exit code.
- **Standalone `/etc/uny` symlink:** Guard `/etc/uny` symlink comparisons with `cd -P` for standalone `unynux` compatibility.
- **One-way `tree` → `root` flow:** `3-grow-trunk.yaml` is dispatched one-way by `unypkg/tree`'s `gardener` when `assortments/trunk.fruits` packages update (plus weekly schedule / manual dispatch). `unypkg/root` must never dispatch `grow-tree.yml` or `gardener.yml` back into `unypkg/tree`.
- **`UNY_PUBLISH_RELEASE` chroot guard:** Both `UNY_TEST_MODE=yes` and production `else` branches of `gh release create` must sit inside `if [[ "${UNY_PUBLISH_RELEASE:-yes}" == "yes" && -n "${GH_TOKEN:-}" ]]` so self-hosted `unyc` chroot runs (`UNY_PUBLISH_RELEASE=no`) never call `gh`.
- **No CDN lag / seedling overwrite for `pollinate.sh`:** `1-grow-seedling.yaml` and `2-grow-sapling.yaml` sparse-checkout `unypkg/tree` (`tend/`) to `_tree` and pass `UNY_TREE_DIR="$PWD/_tree"`. In `2-sapling/grow-sapling.bash`, re-copy `$UNY_TREE_DIR/tend/pollinate.sh` **after** extracting the seedling tarball so the tarball's baked copy never overwrites it.
- **Seed `/uny/cache` from `_tree/harvest` in `grow-trunk`:** A fresh `sapling` rootfs does not yet contain `rsign2`, so `3-trunk/grow-trunk.bash` copies `_tree/harvest/*.idx*` into `/uny/cache/` before running `unyp upgrade` / `unyp install`.
- **Stage 0 pollen vault (`UNY_SEEDS_MODE=vault`):** `0-seeds/collect-seeds.bash` defaults to `vault` mode, fetching every Stage 0 tarball/patch strictly from `unypkg/pollen` (`0-seeds/seeds-vault.env` + `0-seeds/seeds-manifest.sha256`) with SHA-256 verification and zero upstream mirror fetches. Only `.github/workflows/0-collect-seeds.yaml` runs `UNY_SEEDS_MODE=collect`.

## Documentation & Context Maintenance
- Always read [docs/INDEX.md](docs/INDEX.md) first when touching a subsystem, then load only the specific `docs/*.md` file you need.
- Whenever bootstrap stages, canary checks, `.lfs-state`, or CI workflows change, **propose updates to `AGENTS.md`, the relevant `docs/*.md`, and `docs/INDEX.md` in your final message** (do not auto-update them unless explicitly asked).
