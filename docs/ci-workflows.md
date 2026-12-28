# CI Workflows — unypkg/root

All workflows are thin `.yaml` orchestrators with zero embedded scripts or heredocs; logic lives in `0-seeds/`, `1-seedling/`, `2-sapling/`, `3-trunk/`, and `watch-lfs.bash`.

| Workflow | Trigger | Purpose |
| :--- | :--- | :--- |
| `.github/workflows/0-collect-seeds.yaml` (`0 - Collect Seeds`) | `workflow_dispatch`, `workflow_call` | Collects Stage 0 LFS sources (`UNY_SEEDS_MODE=collect`), publishes immutable `seeds-<lfs_ref>-<fmt>` release to `unypkg/pollen`, and commits `0-seeds/seeds-vault.env` + `0-seeds/seeds-manifest.sha256`. |
| `.github/workflows/1-grow-seedling.yaml` (`1 - Grow Seedling`) | `workflow_dispatch`, `workflow_call` | Fetches vaulted seeds and runs `1-seedling/run-seedling.bash` (`self_host` default `true` for trunk chroot, `false` for Ubuntu host bootstrap). |
| `.github/workflows/2-grow-sapling.yaml` (`2 - Grow Sapling`) | `workflow_dispatch`, `workflow_call` | Fetches vaulted seeds and runs `2-sapling/run-sapling.bash` against the latest `seedling` release (or uploaded artifact). |
| `.github/workflows/3-grow-trunk.yaml` (`3 - Grow Trunk`) | `schedule` (`41 4 * * 0`), `workflow_dispatch`, `workflow_call` (also dispatched one-way by `unypkg/tree` `gardener`) | Resolves `assortments/trunk.fruits` via `3-trunk/resolve-assortment.bash` and runs `3-trunk/grow-trunk.bash`. Never dispatches `unypkg/tree`. |
| `.github/workflows/grow-root-to-trunk.yaml` (`Grow Root to Trunk`) | `workflow_dispatch` | Full orchestrator chaining `0-collect-seeds` (optional) → `1-grow-seedling` → `2-grow-sapling` → `3-grow-trunk` via `workflow_call`, with `build_mode` (`self-hosted` default or `ubuntu-bootstrap`). |
| `.github/workflows/watch-lfs.yaml` (`Watch LFS Toolchain`) | `schedule` (`23 3 * * *`), `workflow_dispatch` | Runs `./watch-lfs.bash` to check LFS `stable-lfs` / `trunk-lfs` against `.lfs-state` and dispatches `grow-root-to-trunk.yaml` when updated. |
