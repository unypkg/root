# Bootstrap Stages — unypkg/root

```text
seeds (0) ──▶ seedling (1) ──▶ sapling (2) ──▶ trunk (3) ──▶ unypkg/tree bloom
```

| Stage | Script | Output | Role |
| :--- | :--- | :--- | :--- |
| 0 | `unypkg-root-0-seeds.bash` | `/uny/sources/*` | Collects, verifies, and caches upstream LFS source archives. |
| 1 | `unypkg-root-1-grow-seedling.bash` | `seedling-*` | Cross-compiles the temporary bootstrap toolchain into `/uny`. |
| 2 | `unypkg-root-2-grow-sapling.bash` | `sapling-*` | Enters `unyc` and builds the minimal self-hosting base system with relative RPATH isolation and `/uny/ver` generations. |
| 3 | `unypkg-root-3-grow-trunk.bash` | `trunk-*` | Fast-assembles the build-ready rootfs from `sapling` with fruits and runs a pre-publish `unyc` canary gate. |

## Stage 3 (`grow-trunk`) Invariants

- **Assortment input:** Reads `_tree/assortments/trunk.fruits` directly from the checked-out `unypkg/tree` repository to avoid `raw.githubusercontent.com` CDN lag.
- **Upgrade & prune:** Optionally runs `unyp upgrade` against `harvest/fresh-fruits.idx`, prunes superseded `/uny/ver` generations, and runs `unyp gc 1` before packing the release archive.
- **Pre-publish `unyc` canary gate:**
  - Checks `curl` fetch explicitly before `unyp u`.
  - Runs C and C++ compile tests inside `unyc` against pure `/uny` headers/libs (with `-idirafter` for glibc/linux-api-headers and `-Wl,-rpath` for `libstdc++.so.6`).
  - `cleanup_canary` `EXIT` trap must exit cleanly without turning a passing run into a failure.
- **Self-hosting `/etc/uny`:** Symlink guard uses `cd -P` comparison for standalone `unynux` compatibility.
