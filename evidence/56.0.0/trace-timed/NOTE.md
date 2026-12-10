# Note

Three runs of `sql/gbo-margin-1048576.sql`, fair pool, 4 MB, stock `datafusion-cli` 56.0.0, under `strace`:

```
strace -f -tt -e trace=openat,write -e write=none -o run<n>.strace \
  $CLI -q -m 4m --mem-pool-type fair --top-memory-consumers 60 \
  -f sql/make_data.sql -f sql/gbo-margin-1048576.sql 2> run<n>.err
```

`run<n>.strace` keeps only the lines matching `grep -E '\.tmp\.|write\(2,'` (temporary files opened, writes to stderr), with pid and time of day. `summary.txt`: per run, the spill files created and reopened before and after the first write of the error to stderr.
