# Docs Index — unypkg/root

## Docs Map

| File | Scope / When to Read |
| :--- | :--- |
| [bootstrap-stages.md](bootstrap-stages.md) | The four growth stages (`0-seeds` through `3-grow-trunk`), `trunk.fruits` consumption, pruning, and `unyc` canary gate invariants. |
| [ci-workflows.md](ci-workflows.md) | Triggers, schedules, inputs, and cascade behavior for all `.github/workflows/*.yml` files. |

## Context Log (Reverse-Chronological)

- **2026-12-28** — Added `/uny/nux/glibc/<arch-loader>` check to `3-trunk/grow-trunk.bash` pre-publish `unyc` canary (`a1e2863`, verified on `trunk-2026.12-b62`).
- **2026-12-28** — Derived monotonic `b<N>` release tags from existing GitHub releases (`gh release list`) in `1-seedling/run-seedling.bash`, `2-sapling/grow-sapling.bash`, and `3-trunk/grow-trunk.bash` so workflow renames never reset build numbers.
- **2026-12-28** — Reorganized `unypkg/root` into stage folders (`0-seeds/`, `1-seedling/`, `2-sapling/`, `3-trunk/`), dropped `unypkg-root-` prefixes, extracted all inline scripts/heredocs (incl. `0-seeds/prefill-seeds.py`, `1-seedling/run-seedling.bash`, `watch-lfs.bash`), and split workflows into thin orchestrators (`0-collect-seeds.yaml`, `1-grow-seedling.yaml`, `2-grow-sapling.yaml`, `3-grow-trunk.yaml`, `grow-root-to-trunk.yaml`, `watch-lfs.yaml`).
- **2026-12-26** — Vaulted Stage 0 seeds in `unypkg/pollen`: added `.github/workflows/vault-seeds.yml` (`UNY_SEEDS_MODE=collect`) and switched `unypkg-root-0-seeds.bash` default to `UNY_SEEDS_MODE=vault` (SHA-256 verified against `seeds-manifest.sha256`, zero upstream fetches during builds).
- **2026-12-26** — Seeded `meta/splits` with `run` for monolithic `sapling` package dirs lacking `meta/splits` / `meta/parts` in `unypkg-root-3-grow-trunk.bash` before overlaying split fruits so `unyp verify` does not lose `:run`.
- **2026-12-26** — Published `seedling`, `sapling`, and `trunk` releases atomically as `--draft` then `gh release edit --draft=false` so downstream `grow-fruit.yml` runs never see an in-flight archive upload.
- **2026-12-26** — Seeded `/uny/cache/` from `$UNY_TREE_DIR/harvest/` in `unypkg-root-3-grow-trunk.bash` before `unyp upgrade` / `unyp install` so fresh `sapling` rootfs builds bootstrap cleanly without requiring `rsign2` beforehand.
- **2026-12-26** — Re-copied `$UNY_TREE_DIR/tend/pollinate.sh` after extracting the seedling tarball in `unypkg-root-2-grow-sapling.bash` so the tarball's stale `pollinate.sh` cannot overwrite the checked-out version.
- **2026-12-26** — Sparse-checked out `unypkg/tree` `tend/` to `_tree` and passed `UNY_TREE_DIR` across `collect-sources`, `grow-seedling`, and `grow-sapling` in `unypkg-root-grow-seedling-and-sapling.yml` to eliminate `raw.githubusercontent.com` CDN lag on `pollinate.sh`.
- **2026-12-25** — Wrapped production `gh release create` branches in `unypkg-root-1-grow-seedling.bash` and `unypkg-root-2-grow-sapling.bash` with `UNY_PUBLISH_RELEASE=yes && -n GH_TOKEN` so self-host `unyc` chroot builds never invoke `gh`.
- **2026-12-25** — Removed `trigger_tree_full` input and `grow-tree.yml` callback from `.github/workflows/unypkg-root-grow-trunk.yml` to enforce strict one-way `tree` → `root` trunk refreshes.
- **2026-12-19** — Reverted experimental `lug` build/publish commit (`de31ec8`, reverting `4aedd92`). `lug` is not built by `root` on `main`.
- **2026-12-19** — Fixed `cleanup_canary` `EXIT` trap non-zero exit code (`b76a08e`) and pruned superseded `/uny/ver` generations via `unyp gc 1` in `grow-trunk` (`d064345`).
- **2026-12-18** — Stabilized `unyc` C/C++ canary compile checks (`9313dba`, `d06205b`, `0b77219`, `d8d6ca5`, `73c4c78`).
- **2026-12-18** — Switched `grow-trunk` to read checked-out `_tree/assortments/trunk.fruits` (`4f07342`) and added pre-publish `unyc` canary gate (`ac11144`).
- **2026-12-17** — Guarded `/etc/uny` symlink with `cd -P` for standalone `unynux` (`2f92b99`).
