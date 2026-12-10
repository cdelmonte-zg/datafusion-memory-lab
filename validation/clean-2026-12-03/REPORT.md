# Validation, 2026-12-03

The instructions repeated from an empty directory, with both DataFusion trees cloned by the scripts. Linux 7.0.0 x86_64, the machine of the saved runs. Working directory written `/work`. Shell trace: `log.txt`.

| command | result | output |
|---|---|---|
| `scripts/get-datafusion.sh /work/df-stock` | tag 56.0.0, commit `7e7ae72a820e2bf87da1205b96639fba334ed2f7`, 0 changed files, `datafusion-cli 56.0.0`, rustc 1.99.1 | `stock-build.txt` |
| `diagnostic/build-diagnostic.sh /work/df-diag` | same commit, patch applied (5 files, 26 insertions), rustc 1.99.1 | `diagnostic-build.txt` |
| `cd pool-test && cargo test --locked --test fair_pool -- --nocapture --test-threads=1` | 5 passed, rustc 1.99.1; output equal to `pool-test/result-56.0.0.txt` except timings | `pool-test.out`, `pool-test-toolchain.txt` |
| `sql/group-by.sql`, 120 MB, greedy and fair, one run each | greedy `spill_count=0`; fair `spill_count=16`, 30.6 MB | `group-by-*-120m-1.*`, `group-by.tally.txt` |
| `REPEAT=3 diagnostic/run-diagnostic.sh` | 6 failed: 4 `FinalHashAggregateStream` (31 spills, stack at `multi_level_merge.rs:741` patched = 739 stock), 2 `ExternalSorterMerge` | `diagnostic/`, `diagnostic.summary.txt` |

Limits: one machine. E2, E4 to E7 and the recordings not repeated. The two diagnostic outputs that fail on the sort (17 MB each) are not kept; sizes and checksums in `diagnostic/OMITTED.txt`. The compiler versions are those of this run, not of the saved runs.
