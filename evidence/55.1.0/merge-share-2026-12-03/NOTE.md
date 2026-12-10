# Note

Runs of 2026-12-03, stock `datafusion-cli` 55.1.0 (the binary of `../runs-2026-10-31/`), eight partitions, one process per run. Typed as shell loops; no runner script, no `.status` files.

```
$CLI -q -m <pool> --mem-pool-type <policy> --top-memory-consumers 40 -f sql/make_data.sql -f <query>
```

| files | query | pool, policy |
|---|---|---|
| `fair-<pool>-run<n>` | `historical/sort-merge-share.sql` | 9, 10, 12 MB, fair |
| `order-by/<policy>-<pool>-<n>` | `sql/order-by.sql` | as named |
| `order-by/fair-<pool>-1m-<n>` | `historical/order-by-merge-share.sql` (inferred from the file names, not recorded) | 10, 12 MB, fair |
| `group-by-order-by/nat-<pool>-<n>` | `historical/group-by-order-by-merge-share.sql` | 10 to 24 MB, fair |
| `group-by-order-by/natdef-<policy>` | `audit-extra/gbo-default-margin.sql` | 160 MB |
| `audit-extra/gb-<pool>-<n>` | `sql/group-by.sql` | 10, 12 MB, fair |
| `audit-extra/m0-<pool>-<n>` | `audit-extra/gbo-margin0.sql` | 10, 12 MB, fair |
| `audit-extra/m256k-<pool>-<n>` | `audit-extra/gbo-margin256k.sql` | 10, 12 MB, fair |
| `group-by-256m/<policy>-<n>` | `sql/group-by.sql` | 256 MB |
