#!/usr/bin/env python3
"""Tally of saved runs. Usage:
    python3 scripts/tally.py evidence/56.0.0/section4/*.err
Add --metrics to print, for completed runs, the spill_count and spilled_bytes of each
operator line of the plan.
One line per run, then one tally per directory. A run counts as completed only if its
stderr is empty and its .out holds a plan with metrics or a result; anything else that is
not a refused allocation is reported as 'other' with the first line of stderr.
For a refused allocation: the refused consumer, the size of the refused reservation (own),
the request, the consumer's total in the list, the value printed as "remain available",
the share recomputed from the list ((limit - bytes that cannot spill) / spillable
registrations), and the listed sum against the limit. The list is read after the refusal
and may be cut by --top-memory-consumers, so recomputed values are checks, not snapshots."""
import collections, os, re, sys

def kb(v, u): return float(v) * {'B': 1/1024, 'KB': 1, 'MB': 1024, 'GB': 1024*1024}[u]
ERR = re.compile(r'Failed to allocate additional ([\d.]+) (\w+) for (\S+) with ([\d.]+) (\w+) already allocated for this reservation - ([\d.]+) (\w+) remain available for the total memory pool: (\w+)\((?:used: [\d.]+ \w+, )?pool_size: ([\d.]+) (\w+)\)')
ROW = re.compile(r'^\s+(\S+?)#\d+\(can spill: (\w+)\) consumed ([\d.]+) (\w+),', re.M)
tally = collections.defaultdict(collections.Counter)
METRICS = '--metrics' in sys.argv
MET = re.compile(r'(SortExec|AggregateExec: mode=\w+)[^\n]*?spill_count=(\d+), spilled_bytes=([\d.]+ \w+)')
for f in [a for a in sys.argv[1:] if a != '--metrics']:
    d, name = os.path.split(f)
    if name == 'plans.err':
        continue
    t = open(f).read()
    m = ERR.search(t)
    if not m:
        out = f[:-4] + '.out'
        o = open(out).read() if os.path.exists(out) else ''
        if not t.strip() and ('Plan with Metrics' in o or 'row(s) fetched' in o or '+--' in o):
            tally[d]['completed'] += 1
            extra = ' | ' + '; '.join(f'{m[0]} spill_count={m[1]} spilled_bytes={m[2]}' for m in MET.findall(o)) if METRICS else ''
            print(f'{f}: completed{extra}')
        else:
            tally[d]['other'] += 1; print(f'{f}: OTHER {t.strip()[:100]!r}')
        continue
    req, who, own, avail, lim = kb(m[1], m[2]), m[3], kb(m[4], m[5]), kb(m[6], m[7]), kb(m[9], m[10])
    ns = sp = 0.0; n = 0; whotot = None; held = 0
    for c in ROW.finditer(t):
        k = kb(c[3], c[4])
        if c[1] == who: whotot = k
        if c[2] == 'true': sp += k; n += 1
        else:
            ns += k
            if k > 0: held += 1
    tally[d][re.sub(r'\[\d+\]', '', who)] += 1
    share = (lim - ns) / n if n else float('nan')
    print(f'{f}: {who} own {own:.1f} KB +{req:.1f} KB | consumer total {whotot} KB | printed {avail:.1f} KB | '
          f'share from list {share:.1f} KB over {n} spillable | cannot-spill held {ns:.1f} KB by {held} | listed sum {ns+sp:.1f}/{lim:.0f} KB')
for d in sorted(tally):
    print(d or '.', dict(tally[d]))
