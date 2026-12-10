#!/usr/bin/env python3
"""Reduces one diagnostic run to the refused partition of the final aggregate.
Usage: python3 diagnostic/extract-trace.py raw/<run>.err > <trace>.txt

Keeps, in file order, every diagnostic line of that partition (by consumer id, or by
partition for the read-back events), then the first call stack captured for the refused
262144-byte request, reduced to the frames inside the DataFusion tree, then the engine's
error. The list of the largest batch of each spill file is written as `[value xN]` when all
values are equal. Nothing else is changed."""
import re, sys

src = sys.argv[1]
t = open(src, errors='replace').read()
err = re.search(r'^Error: Failed to allocate additional [\d.]+ \w+ for FinalHashAggregateStream\[(\d+)\].*$', t, re.M)
if not err:
    sys.exit(f'{src}: the error is not on a final aggregate')
pid = err[1]
cid = re.search(rf'input-done-start-replay consumer=FinalHashAggregateStream\[{pid}\] id=(\d+)', t)[1]

def compress(line):
    m = re.search(r'max_batch_memory=\[([^\]]*)\]', line)
    if m:
        vals = [v.strip() for v in m[1].split(',') if v.strip()]
        if vals and len(set(vals)) == 1:
            line = line.replace(m[0], f'max_batch_memory=[{vals[0]} x{len(vals)}]')
    return line

keep = []
for line in t.splitlines():
    if not line.startswith('DIAG ') or line.startswith('DIAG backtrace'):
        continue
    if (re.search(rf'\bid={cid}\b|consumer_id={cid}\b', line)
            or re.search(rf'partition={pid}\b', line)):
        keep.append(compress(line))

stack = None
for m in re.finditer(r'(DIAG backtrace id=(\d+) reservation=(\S+))\n(.*?)DIAG backtrace end', t, re.S):
    if m[2] != cid:
        continue
    frames = [re.sub(r'.*/(?=datafusion/[a-z-]+/src/)', '', x)
              for x in re.findall(r'at (\S+)', m[4])
              if re.search(r'/datafusion/[a-z-]+/src/', x) and '/registry/' not in x and '/rustc/' not in x]
    stack = [m[1]] + ['   ' + f for f in frames] + ['DIAG backtrace end']
    break

name = src.rsplit('/', 1)[-1]
print(f'# Excerpt of {name} (diagnostic build): every diagnostic line of partition {pid} (consumer id {cid}), in file order,')
print('# then the call stack of the refused 262144-byte request, reduced to the frames inside DataFusion.')
print('# Line numbers are those of the patched tree; multi_level_merge.rs:741 there is line 739 of the stock tree.')
print()
print('\n'.join(keep))
if stack:
    print('\n'.join(stack))
print(err[0])
