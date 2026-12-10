# Anonymisation of the diagnostic outputs

`raw/` (full release archive only) holds the 26 outputs of the diagnostic runs with the home-directory prefix of the source paths replaced, by `anonymise.sh <directory> <home directory>`:

| original prefix | public prefix |
|---|---|
| `<home>/Workspace/datafusion-56.0.0-diag` | `/build/datafusion-56.0.0-diag` |
| `<home>/.cargo/registry` | `/cargo/registry` |
| any other `<home>` | `/home/user` (no occurrence) |

Nothing else changes: values, sizes, addresses, consumer names and ids, order and number of lines.

- `checksums-original.sha256`: the 26 files as produced (originals not published).
- `checksums-public.sha256`: the files in `raw/`.
- `instrumentation.original.patch`: the patch as produced by `git diff`; `instrumentation.patch`: the same diff with an attribution header.
- `diag-*.txt`: reductions of `raw/gbo-margin-0-fair-4m-2.err` and `raw/gbo-margin-1048576-fair-4m-5.err` to one partition, by `extract-trace.py`.

In `validation/` the working directory is written `/work`, with the same cache prefixes replaced.
