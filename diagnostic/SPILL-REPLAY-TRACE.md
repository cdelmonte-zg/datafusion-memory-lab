# Spill replay trace

Where the 256 KB request refused on `FinalHashAggregateStream[n]` is made, at 4 MB, fair pool, `GROUP BY k ORDER BY k`, eight partitions, DataFusion 56.0.0 (`7e7ae72a820e2bf87da1205b96639fba334ed2f7`).

## Builds

| | stock | diagnostic |
|---|---|---|
| binary | `datafusion-cli`, release profile, stripped | same commit + `instrumentation.patch` (26 lines, stderr only), line tables, not stripped |
| build | `scripts/get-datafusion.sh` | `diagnostic/build-diagnostic.sh` |
| runs | `evidence/56.0.0/section4/`, `section4-rerun/` | `diagnostic/raw/` (full release archive only) |
| call stacks | none | on every refused 262144-byte request of a final aggregate |

File names in `diagnostic/raw/` repeat those of the stock runs; they are different runs. Below, "diagnostic run N" means `diagnostic/raw/gbo-margin-<bytes>-fair-4m-N`.

## Configurations

`sql/gbo-margin-0.sql` (sort reservation 0) and `sql/gbo-margin-1048576.sql` (1 MB), `-m 4m --mem-pool-type fair --top-memory-consumers 60`.

```
CLI=$(diagnostic/build-diagnostic.sh <new directory>) OUT=<new directory> diagnostic/run-diagnostic.sh
```

## Stock runs, reservation 0

16 runs, 16 failed:

| refused | runs | request, held | share |
|---|---|---|---|
| `FinalHashAggregateStream[n]` | 14 | 256.0 KB, 0.0 B | 186.2 to 240.9 KB = 4096 KB / 17 to 22 |
| `ExternalSorterMerge[n]` | 2 (`section4/…-1`, `section4-rerun/…-6`) | 198.9, 199.3 KB, 0.0 B | 28.7, 39.1 KB |

In the 14 aggregate refusals: no non-spillable bytes listed, every `ExternalSorter[n]` peak 0 B. `section4/gbo-margin-0-fair-4m-5.err`: 17 spillable registrations, 6.1 KB listed in total. The list is built after the refusal.

## Diagnostic runs

| margin | run | refused | partition | spills during input | spill files at read-back | zero-held requests, bytes (registrations, share) | stacks at `multi_level_merge.rs:739` |
|---|---|---|---|---|---|---|---|
| 0 | 1 | aggregate | 6 | 31 | 31 | 1048576 (19, 220752); 524288, 262144 (17, 246723) | 3 |
| 0 | 2 | aggregate | 6 | 31 | 31 | 1048576, 524288, 262144 (17, 246723) | 2 |
| 0 | 3 | `ExternalSorterMerge[2]`, 199.1 KB | | | | | 0 |
| 0 | 4 | aggregate | 0 | 31 | 31 | 1048576 (20, 209715); 524288, 262144 (18, 233016) | 2 |
| 0 | 5 | aggregate | 2 | 31 | 31 | 1048576, 524288, 262144 (17, 246723) | 1 |
| 0 | 6 | `ExternalSorterMerge[1]`, 198.7 KB | | | | | 0 |
| 1 MB | 1 | `ExternalSorterMerge[1]`, 1024.0 KB | | | | | 0 |
| 1 MB | 2 | aggregate | 6 | 31 | 31 | 1048576, 524288, 262144 (17, 246723) | 4 |
| 1 MB | 3 | aggregate | 5 | 31 | 31 | same (18, 233016) | 3 |
| 1 MB | 4 | aggregate | 3 | 31 | 31 | same (19, 220752) | 2 |
| 1 MB | 5 | aggregate | 5 | 31 | 31 | same (17, 246723) | 1 |
| 1 MB | 6 | aggregate | 0 | 31 | 31 | same (17, 246723) | 2 |

All aggregate failures: no non-spillable bytes held at any refusal, read-back table 5560 bytes, `can_spill_here=false`. Runs failing on `ExternalSorterMerge` contain 471 to 480 refusals of 262144 bytes from `sorts/builder.rs:284`, handled inside the merge. Produced by `diagnostic/summarize.py`.

## Execution path

`diag-margin-0-run-2-partition-6.txt` (diagnostic run 2, margin 0) and `diag-margin-1048576-run-5-partition-5.txt` (diagnostic run 5, margin 1 MB), made by `extract-trace.py`. Line numbers of the patched tree; `multi_level_merge.rs:741` there is line 739 of the stock tree.

1. Input: the main reservation is refused 31 times; each refusal is followed by a spill.
2. End of input: the main reservation (104 bytes) is reset; read-back starts with 31 spill files.
3. Read-back table: 5560 bytes on its own reservation.
4. Merge admission: 1048576, then 524288 bytes, refused.
5. `split_spill_file_in_half`: a new reservation asks 262144 bytes, refused; the error is returned.

Stack of step 5, stock line numbers:

```
memory_pool/pool.rs            FairSpillPool::try_grow
memory_pool/mod.rs:468         MemoryReservation::try_grow
sorts/multi_level_merge.rs:739 split_spill_file_in_half: reservation.try_grow(...)?
sorts/multi_level_merge.rs:257 create_stream
aggregates/clustered_final_stream.rs:324
aggregates/hash_stream.rs:779  produce_output_from_spills
aggregates/hash_stream.rs:626
sorts/sort.rs:1844             SortExec input
```

## The 256 KB request

`get_reserved_bytes_for_record_batch_size(old_max, old_max)` = `old_max + old_max`, with `old_max` the largest batch of the file to split: 2 × 131072 = 262144. The read-back stream has no spill context (`aggregates/spill.rs` line 333: `None`); the error is propagated with `?` at lines 739 and 257.

## Source

Base `https://github.com/apache/datafusion/blob/7e7ae72a820e2bf87da1205b96639fba334ed2f7/datafusion/`

| | |
|---|---|
| refused request | `physical-plan/src/sorts/multi_level_merge.rs#L736-L739` |
| caller, fallback order | `physical-plan/src/sorts/multi_level_merge.rs#L237-L264` |
| merge admission | `physical-plan/src/sorts/multi_level_merge.rs#L562-L692` |
| request size | `physical-plan/src/sorts/sort.rs#L1174-L1182` |
| read-back without spill context | `physical-plan/src/aggregates/spill.rs#L279-L337` |
| read-back table reservation | `physical-plan/src/aggregates/clustered_final_stream.rs#L186-L189` |
| end of input, read-back | `physical-plan/src/aggregates/hash_stream.rs#L750-L805` |
| refusal during input, spill | `physical-plan/src/aggregates/hash_stream.rs#L695-L744` |
| fair admission | `execution/src/memory_pool/pool.rs#L223-L262` |

## Limits

Stacks exist only for the diagnostic build; the stock binary is stripped. The diagnostic build prints to stderr while it runs, which can change scheduling. Twelve diagnostic runs, one machine.
