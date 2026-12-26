# CI Workflows — unypkg/root

| Workflow | Trigger | Purpose |
| :--- | :--- | :--- |
| `.github/workflows/unypkg-root-grow-seedling-and-sapling.yml` | `workflow_dispatch` | Unified production and `test_mode` builder for `seedling-*` and `sapling-*`, with optional `run_seedling`, `refresh_sources`, `run_tests` (`no`/`core`/`yes`), and `auto_cascade`. |
| `.github/workflows/unypkg-root-grow-seedling-and-sapling-test.yml` | `workflow_dispatch` | Dedicated test-mode dispatch publishing `seedling-test-*` / `sapling-test-*` prereleases. |
| `.github/workflows/unypkg-root-grow-sapling-only.yml` | `workflow_dispatch` | Runs `unypkg-root-2-grow-sapling.bash` directly against the latest `seedling` release. |
| `.github/workflows/unypkg-root-grow-trunk.yml` | `schedule` (`41 4 * * 0`) + `workflow_dispatch` (also triggered one-way by `unypkg/tree` `gardener`) | Refreshes `sapling` with `assortments/trunk.fruits` and updated fruits, supporting `test_mode`, `unypkg_ref` (default `release`), `upgrade_packages`, `trunk_fruits_override`, `release_prefix`, and `publish_release`. Does not dispatch `unypkg/tree`. |
| `.github/workflows/vault-seeds.yml` | `workflow_dispatch` | Collects Stage 0 LFS sources (`UNY_SEEDS_MODE=collect`), publishes immutable `seeds-<lfs_ref>-<fmt>` release to `unypkg/pollen`, and commits `seeds-vault.env` + `seeds-manifest.sha256`. |
| `.github/workflows/watch-lfs.yml` | `schedule` (`23 3 * * *`) + `workflow_dispatch` | Checks LFS `stable-lfs` / `trunk-lfs` toolchain versions against `.lfs-state`; supports `force_rebuild` and `dry_run`. |
