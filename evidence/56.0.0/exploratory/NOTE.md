# Note

Runs of 2026-12-03, stock `datafusion-cli` 56.0.0 (the binary of `../common/`, see its `version.txt`). Typed as shell loops; no runner script, no `.status` files.

```
$CLI -q -m 2m     --mem-pool-type fair --top-memory-consumers 100 -f sql/make_data.sql -f sql/consumers.sql            # consumers-fair-2m-<n>, 3 runs
$CLI -q -m <pool> --mem-pool-type fair --top-memory-consumers 60  -f sql/make_data.sql -f sql/gbo-margin-<bytes>.sql  # pools 4m, 6m, 8m; <bytes> 1048576 and 0, alternated; 4 runs per cell
$CLI -q -m 4m     --mem-pool-type fair --top-memory-consumers 60  -f sql/make_data.sql -f sql/group-by.sql             # group-by-fair-4m-<n>, 4 runs
```
