# Experiments

All runs: `sql/make_data.sql` (2,000,000 rows, eight partitions, in memory), one process per run, Linux x86_64 with 32 hardware threads. Outcomes are read from the outputs by `scripts/tally.py` (the CLI exits with 0 also when a query fails). Counts are recomputed by `python3 scripts/make-manifest.py --check`.

## DataFusion 56.0.0, stock binary

| id | configuration | command | outputs | result |
|---|---|---|---|---|
| E1 | `sql/group-by.sql`, 120 MB, greedy and fair | `scripts/run-common.sh` | `evidence/56.0.0/common/group-by-*-120m-*` | final aggregate: greedy `spill_count=0`, 3 of 3; fair `spill_count=16`, 30.6 MB, 3 of 3 |
| E2 | `sql/order-by.sql`, 40 MB, fair and greedy | `scripts/run-common.sh` | `evidence/56.0.0/common/order-by-*` | refused on `ExternalSorterMerge[n]` asking 10 MB: 3 of 3 per policy |
| E3 | `FairSpillPool` tests, crate `datafusion-execution` 56.0.0 | `cd pool-test && cargo test --locked --test fair_pool -- --nocapture --test-threads=1` | `pool-test/result-56.0.0.txt` | 5 passed |
| E4 | `sql/gbo-margin-10485760.sql`, `sql/gbo-margin-0.sql`, 160 MB | `scripts/run-section4.sh` | `evidence/56.0.0/section4/`, `section4-rerun/` | sort `spill_count`: greedy, reservation 10 MB: 0, 6 of 6; fair, 10 MB: 16, 16 of 16; fair, 0: 0, 16 of 16 |
| E5 | `sql/group-by.sql`, `sql/gbo-margin-1048576.sql`, `sql/gbo-margin-0.sql`, 4 MB, fair | `scripts/run-section4.sh` | `evidence/56.0.0/section4/`, `section4-rerun/` | `GROUP BY` alone: completed 16 of 16. Reservation 1 MB: failed 16 of 16 (12 `FinalHashAggregateStream`, 4 `ExternalSorterMerge`). Reservation 0: failed 16 of 16 (14 and 2). The 26 aggregate refusals: 256.0 KB asked, 0.0 B held, share 186.2 to 240.9 KB = 4096 KB / 17 to 22 |
| E6 | `sql/group-by.sql`, `sql/gbo-margin-{0,262144,1048576}.sql`, 10 and 12 MB, fair | `scripts/run-common.sh` | `evidence/56.0.0/common/` | `GROUP BY` alone: completed 16 of 16. With `ORDER BY`: failed 48 of 48 (43 `ExternalSorterMerge`, 5 `SortPreservingMergeExec`) |
| E7 | `sql/gbo-margin-1048576.sql`, 4 MB, fair, under `strace` | `evidence/56.0.0/trace-timed/NOTE.md` | `evidence/56.0.0/trace-timed/` | 3 of 3 refused on a final aggregate; 248 aggregate spill files created before the error in each |
| E8 | `sql/gbo-margin-0.sql`, `sql/gbo-margin-1048576.sql`, 4 MB, fair, diagnostic build | `diagnostic/run-diagnostic.sh` | `diagnostic/raw/` (full release archive), `diagnostic/SPILL-REPLAY-TRACE.md` | reservation 0: 4 aggregate, 2 `ExternalSorterMerge`; 1 MB: 5 and 1. Every aggregate failure: 31 spills, refused request at `multi_level_merge.rs:739` |
| X1 | `sql/consumers.sql` 2 MB; `sql/gbo-margin-{0,1048576}.sql` 4, 6, 8 MB; `sql/group-by.sql` 4 MB; fair | `evidence/56.0.0/exploratory/NOTE.md` | `evidence/56.0.0/exploratory/` | exploratory, 3 or 4 runs per cell |

## DataFusion 55.x, stock binaries

| id | configuration | command | outputs | result |
|---|---|---|---|---|
| E6 | as E6 above, DataFusion 55.3.0 | `scripts/run-common.sh` | `evidence/55.3.0/common/` | `GROUP BY` alone: completed 16 of 16. With `ORDER BY`: failed 48 of 48 (27 `FinalHashAggregateStream`, 21 `ExternalSorterMerge`) |
| H1 | `sql/group-by.sql` 120 MB greedy and fair, 80 MB fair at 2, 4, 8, 16 partitions; `historical/sort-window.sql` 40 MB; `sql/consumers.sql` 2 MB; DataFusion 55.1.0 | `historical/run_all.sh` | `evidence/55.1.0/runs-2026-10-31/` | `summary.tsv`. Final aggregate `spill_count`: 120 MB greedy 0, fair 16; 80 MB fair 8, 16, 24, 48 (one run 45) |
| H2 | as H1 | `historical/run_all.sh` | `evidence/55.1.0/audit-2026-11-23/` | `summary.tsv`. As H1, except 80 MB at 4 partitions 12 in one run of three |
| H3 | `GROUP BY k ORDER BY k` and sorts with the reservation at 0, 256 KB, 1 MB, 9 to 24 MB; DataFusion 55.1.0 | `evidence/55.1.0/merge-share-2026-12-03/NOTE.md` | `evidence/55.1.0/merge-share-2026-12-03/` | reservation 1 MB, 10 to 24 MB: failed 33 of 33 (9 `FinalHashAggregateStream`, 24 `ExternalSorterMerge`). Reservation 0, 10 and 12 MB: failed 16 of 16 (15 and 1). `GROUP BY` alone, 10 and 12 MB: completed 16 of 16 |

`version.txt` in each output directory names the binary. `.status` files hold the CLI's exit status.

## Validation

`validation/clean-2026-12-03/`: the build and run instructions repeated from fresh directories.
