# datafusion-memory-lab

Experiments on memory admission in Apache DataFusion's memory pools (`GreedyMemoryPool`, `FairSpillPool`) with the stock `datafusion-cli`.

Article: https://cdelmonte.dev/deep-dives/why-queries-spill-with-free-memory/

- DataFusion 56.0.0, commit `7e7ae72a820e2bf87da1205b96639fba334ed2f7`; Rust toolchain pinned by its tree (1.99.1).
- Data generated in memory by `sql/make_data.sql`.
- Saved runs: Linux x86_64, 32 hardware threads.

## Reproduce

Requires Git, `rustup`, Python 3, about 10 GB of disk; `strace` for E7, `zstd` for packaging.

```
CLI=$(scripts/get-datafusion.sh /path/to/datafusion-56.0.0)
CLI=$CLI OUT=out/common   scripts/run-common.sh
CLI=$CLI OUT=out/section4 scripts/run-section4.sh
python3 scripts/tally.py out/section4/*.err
(cd pool-test && cargo test --locked --test fair_pool -- --nocapture --test-threads=1)

DIAG=$(diagnostic/build-diagnostic.sh /path/to/datafusion-56.0.0-diag)
CLI=$DIAG OUT=out/diagnostic diagnostic/run-diagnostic.sh
```

Pool limit and policy are set on the command line (`-m`, `--mem-pool-type`); `SET datafusion.runtime.memory_limit` replaces the pool with a greedy one. The CLI exits with 0 also when a query fails: outcomes are read from the outputs.

## Layout

| path | content |
|---|---|
| `EVIDENCE.md` | experiments: configuration, command, outputs, results |
| `manifest.json` | parameters, outcome counts, checksums |
| `sql/` | data and queries |
| `scripts/` | build, runners, tally, recordings, manifest, packaging |
| `pool-test/` | deterministic tests of `FairSpillPool` |
| `diagnostic/` | instrumentation patch, diagnostic build and runs, reduced traces |
| `evidence/` | saved outputs: 56.0.0, 55.3.0, 55.1.0 |
| `historical/` | runner and queries of the 55.1.0 outputs |
| `recordings/` | terminal recordings |
| `validation/` | reproduction from empty directories |

The full release archive adds `diagnostic/raw/`, the complete diagnostic outputs.

## License

Apache-2.0. See `LICENSE` and `NOTICE`.
