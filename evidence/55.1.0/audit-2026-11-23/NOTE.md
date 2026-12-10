# Note

Second run of the configurations of `../runs-2026-10-31/`, 2026-11-23.

- Binary: stock `datafusion-cli` 55.1.0 (`version.txt`), the same binary as `../runs-2026-10-31/`.
- Command: `CLI=<datafusion-cli 55.1.0> OUT=<new directory> historical/run_all.sh`; three runs per configuration, one process per run.
- Machine: Linux x86_64, 32 hardware threads.
- `run<n>.status` is the CLI's exit status, 0 also when the query fails.
