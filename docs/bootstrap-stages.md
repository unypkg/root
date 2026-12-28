# Bootstrap Stages — unypkg/root

```text
0-seeds ──▶ 1-seedling ──▶ 2-sapling ──▶ 3-trunk ──▶ unypkg/tree bloom
```

| Stage | Folder / Script | Output | Role |
| :--- | :--- | :--- | :--- |
| 0 | `0-seeds/collect-seeds.bash` | `/uny/sources/*` | Fetches vaulted Stage 0 seeds from `unypkg/pollen` (`vault` mode default) or collects from upstream (`collect` mode). Supporting scripts: `resolve-seeds-tag.bash`, `prefill-seeds.py`, `publish-seeds.bash`. Manifests: `seeds-vault.env`, `seeds-manifest.sha256`. |
| 1 | `1-seedling/grow-seedling.bash` | `seedling-*` | Cross-compiles the temporary bootstrap toolchain into `/uny`. Invoked by `1-seedling/run-seedling.bash` (`self_host=true` trunk chroot or `false` Ubuntu host bootstrap). |
| 2 | `2-sapling/grow-sapling.bash` | `sapling-*` | Enters `unyc` and builds the minimal self-hosting base system with relative RPATH isolation and `/uny/ver` generations. Invoked by `2-sapling/run-sapling.bash`. |
| 3 | `3-trunk/grow-trunk.bash` | `trunk-*` | Fast-assembles the build-ready rootfs from `sapling` with fruits and runs a pre-publish `unyc` canary gate. Assortment resolved by `3-trunk/resolve-assortment.bash`. |

## Stage 3 (`3-trunk/grow-trunk.bash`) Invariants

- **Assortment input:** `3-trunk/resolve-assortment.bash` reads `_tree/assortments/trunk.fruits` directly from the checked-out `unypkg/tree` repository to avoid `raw.githubusercontent.com` CDN lag.
- **Upgrade & prune:** Optionally runs `unyp upgrade` against `harvest/fresh-fruits.idx`, prunes superseded `/uny/ver` generations, and runs `unyp gc 1` before packing the release archive.
- **Pre-publish `unyc` canary gate:**
  - Checks `curl` fetch explicitly before `unyp u`.
  - Runs C and C++ compile tests inside `unyc` against pure `/uny` headers/libs (with `-idirafter` for glibc/linux-api-headers and `-Wl,-rpath` for `libstdc++.so.6`).
  - `cleanup_canary` `EXIT` trap must exit cleanly without turning a passing run into a failure.
- **Self-hosting `/etc/uny`:** Symlink guard uses `cd -P` comparison for standalone `unynux` compatibility.
