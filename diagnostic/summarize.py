#!/usr/bin/env python3
"""Summary of diagnostic runs. Usage: python3 diagnostic/summarize.py <dir>/gbo-margin-*.err
For each run: the engine's error; for a refused final aggregate, the history of that
partition (spills during input, spill files at the start of the read-back, the first
reservation of the read-back table, the requests refused with nothing held); and where the
captured call stacks were taken, as the first DataFusion frame outside the memory pool and
the frame in aggregates/hash_stream.rs."""
import collections, re, sys
for f in sys.argv[1:]:
    t = open(f, errors='replace').read()
    err = re.search(r'Error: Failed to allocate additional ([\d.]+ \w+) for (\S+) with ([\d.]+ \w+) already allocated for this reservation - ([\d.]+ \w+)', t)
    sites = collections.Counter()
    for m in re.finditer(r'DIAG backtrace id=(\d+) reservation=(\S+)\n(.*?)DIAG backtrace end', t, re.S):
        # frames inside the DataFusion tree, wherever it was checked out; not the crates of the
        # registry, not the standard library
        fr = [re.sub(r'.*/datafusion/(?=[a-z-]+/src/)', '', x.strip()) for x in re.findall(r'at (\S+)', m[3])
              if re.search(r'/datafusion/[a-z-]+/src/', x) and '/registry/' not in x and '/rustc/' not in x and 'memory_pool' not in x]
        if not fr: continue
        hs = next((x for x in fr if 'aggregates/hash_stream' in x), '(no hash_stream frame)')
        sites[f"{fr[0]} <- {hs}" + (' [read-back stream]' if any('clustered_final_stream' in x for x in fr) else '')] += 1
    who = err[2] if err else None
    line = ''
    if who and who.startswith('FinalHash'):
        pid = re.search(r'\[(\d+)\]', who)[1]
        cid = re.search(rf'input-done-start-replay consumer=FinalHashAggregateStream\[{pid}\] id=(\d+)', t)
        cid = cid[1] if cid else None
        spills = len(re.findall(rf'input-refusal-spill consumer_id={cid} ', t)) if cid else None
        files = re.search(rf'replay-init partition={pid} spill_files=(\d+)', t)
        tbl = re.search(rf'clustered-final-table-init consumer=FinalHashAggregateStream\[{pid}\] partition={pid} reservation=\S+ bytes=(\d+) can_spill_here=(\w+)', t)
        rej = re.findall(rf'DIAG reject consumer=FinalHashAggregateStream\[{pid}\] id={cid} reservation=\S+ held=0 additional=(\d+) num_spill=(\d+) unspillable=(\d+) spillable=\d+ share=(\d+)', t)
        line = (f"partition {pid}, consumer id {cid}: spills during input {spills}; spill files at read-back {files[1] if files else None}; "
                f"read-back table first reservation {tbl[1] if tbl else None} B, can spill there: {tbl[2] if tbl else None}; "
                f"requests refused with 0 held (bytes, spillable registrations, bytes that cannot spill, share): {[tuple(map(int, r)) for r in rej]}")
    print(f"{f}\n  error: {who} asks {err[1] if err else ''}, share {err[4] if err else ''}\n  {line}\n  call stacks: {dict(sites)}")
