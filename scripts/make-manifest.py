#!/usr/bin/env python3
"""Writes manifest.json and evidence/SHA256SUMS from the files in the repository.
Usage, from the repository root:  python3 scripts/make-manifest.py [--check]
Outcome distributions are computed from the saved outputs, never typed in. With --check the
script also compares them with the stated figures and fails on any difference.
Metadata that was not recorded when a run was made is marked "unavailable" with the reason."""
import collections, glob, hashlib, json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
ERR = re.compile(r'Error: Failed to allocate additional ([\d.]+ \w+) for (\S+?)(?:\[\d+\])? with ([\d.]+ \w+) already allocated for this reservation - ([\d.]+ \w+) remain')
MET = re.compile(r'(SortExec|AggregateExec: mode=\w+)[^\n]*?spill_count=(\d+), spilled_bytes=([\d.]+ \w+)')

def sha(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for b in iter(lambda: f.read(1 << 20), b''): h.update(b)
    return h.hexdigest()

def tree(d):
    files = sorted(os.path.join(r, f) for r, _, fs in os.walk(d) for f in fs if f != 'SHA256SUMS')
    lines = [f"{sha(p)}  {p}" for p in files]
    return {'path': d, 'files': len(files), 'sha256_of_file_list': hashlib.sha256('\n'.join(lines).encode()).hexdigest()}, lines

def outcome(err):
    t = open(err, errors='replace').read()
    m = ERR.search(t)
    if m: return 'refused:' + m[2], m
    out = err[:-4] + '.out'
    o = open(out, errors='replace').read() if os.path.exists(out) else ''
    if not t.strip() and 'Plan with Metrics' in o: return 'completed', None
    return 'other', None

def cell(patterns, metric=None):
    files = sorted(f for p in patterns for f in glob.glob(p))
    dist = collections.Counter(); extra = collections.Counter(); shares = collections.Counter()
    for f in files:
        o, m = outcome(f); dist[o] += 1
        if m and o == 'refused:FinalHashAggregateStream': shares[f"asks {m[1]}, holds {m[3]}, share {m[4]}"] += 1
        if metric and o == 'completed':
            for name, c, b in MET.findall(open(f[:-4] + '.out').read()):
                if name == metric: extra[f"{name} spill_count={c} spilled_bytes={b}"] += 1; break
    r = {'runs': len(files), 'outcomes': dict(sorted(dist.items()))}
    if extra: r['metrics_of_completed_runs'] = dict(sorted(extra.items()))
    if shares: r['aggregate_refusals'] = dict(sorted(shares.items()))
    return r

DF56 = {'release': '56.0.0', 'commit': '7e7ae72a820e2bf87da1205b96639fba334ed2f7'}
DF553 = {'release': '55.3.0', 'commit': '7941823cf077678fef337a29f8307e5d721d1fc8'}
DF551 = {'release': '55.1.0', 'commit': '7d3835c71f30cbd3c3ae4041732267f1f453097a'}
def stock(tc): return {'kind': 'stock', 'command': 'cargo build --release -p datafusion-cli', 'profile': 'release profile of the tree (lto, codegen-units = 1, strip)',
                       'rust_toolchain': {'value': tc, 'basis': 'pinned by rust-toolchain.toml of the tree; the compiler was not recorded when the binary was built'},
                       'build_date': {'value': None, 'unavailable': 'not recorded'}}
DATA = {'command': 'sql/make_data.sql, read with -f before every query', 'rows': 2000000, 'target_partitions': 8, 'storage': 'in memory, created anew by each process'}
S4 = ['evidence/56.0.0/section4/', 'evidence/56.0.0/section4-rerun/']
def s4(name): return [d + name + '-*.err' for d in S4]
C56, C553 = 'evidence/56.0.0/common/', 'evidence/55.3.0/common/'
GBO = lambda m: f'sql/gbo-margin-{m}.sql'

experiments = [
 {'id': 'E1-greedy-fair-120m', 'datafusion': DF56, 'build': stock('1.99.1'), 'dataset': DATA, 'sql': 'sql/group-by.sql', 'memory_limit': '120m', 'partitions': 8, 'sort_margin_bytes': 'default (not used by this query)',
  'cells': {'greedy': cell([C56 + 'group-by-greedy-120m-*.err'], 'AggregateExec: mode=FinalPartitioned'), 'fair': cell([C56 + 'group-by-fair-120m-*.err'], 'AggregateExec: mode=FinalPartitioned')}, 'evidence': [C56]},
 {'id': 'E2-sort-40m', 'datafusion': DF56, 'build': stock('1.99.1'), 'dataset': DATA, 'sql': 'sql/order-by.sql', 'memory_limit': '40m', 'partitions': 8, 'sort_margin_bytes': 10485760,
  'cells': {'fair': cell([C56 + 'order-by-fair-40m-*.err']), 'greedy': cell([C56 + 'order-by-greedy-40m-*.err'])}, 'evidence': [C56]},
 {'id': 'E3-pool-tests', 'datafusion': {'release': '56.0.0', 'crate': 'datafusion-execution =56.0.0 from crates.io (see pool-test/Cargo.lock)'},
  'build': {'kind': 'cargo test', 'command': 'cargo test --test fair_pool -- --nocapture --test-threads=1', 'rust_toolchain': {'value': None, 'unavailable': 'not recorded for the saved output; edition 2024 needs 1.85 or later'}},
  'deterministic': True, 'result': re.search(r'test result: .*', open('pool-test/result-56.0.0.txt').read())[0], 'evidence': ['pool-test/tests/fair_pool.rs', 'pool-test/result-56.0.0.txt']},
 {'id': 'E4-numerator-160m', 'datafusion': DF56, 'build': stock('1.99.1'), 'dataset': DATA, 'memory_limit': '160m', 'partitions': 8,
  'cells': {'greedy, margin 10485760': dict(cell(s4('gbo-margin-10485760-greedy-160m'), 'SortExec'), sql=GBO(10485760)),
            'fair, margin 10485760': dict(cell(s4('gbo-margin-10485760-fair-160m'), 'SortExec'), sql=GBO(10485760)),
            'fair, margin 0': dict(cell(s4('gbo-margin-0-fair-160m'), 'SortExec'), sql=GBO(0))}, 'evidence': S4,
  'note': 'section4/ was typed as shell loops; section4-rerun/ was made by the runner now at scripts/run-section4.sh'},
 {'id': 'E5-denominator-4m', 'datafusion': DF56, 'build': stock('1.99.1'), 'dataset': DATA, 'memory_limit': '4m', 'policy': 'fair', 'partitions': 8,
  'cells': {'GROUP BY alone': dict(cell(s4('group-by-fair-4m')), sql='sql/group-by.sql'),
            'with ORDER BY, margin 1048576': dict(cell(s4('gbo-margin-1048576-fair-4m')), sql=GBO(1048576)),
            'with ORDER BY, margin 0': dict(cell(s4('gbo-margin-0-fair-4m')), sql=GBO(0))}, 'evidence': S4},
 {'id': 'E6-common-10-12m', 'policy': 'fair', 'partitions': 8, 'dataset': DATA,
  'by_release': {v['release']: {'datafusion': v, 'build': stock(tc), 'evidence': [d],
                 'cells': {f"{q}, {pool}": cell([d + f'{q}-fair-{pool}-*.err']) for pool in ('10m', '12m') for q in ('group-by', 'gbo-margin-0', 'gbo-margin-262144', 'gbo-margin-1048576')}}
                 for v, tc, d in ((DF56, '1.99.1', C56), (DF553, '1.97.0', C553))},
  'note': 'made by an earlier form of the runner: the SQL was read from outside the output directory; it is in sql/'},
 {'id': 'E7-trace-timed', 'datafusion': DF56, 'build': dict(stock('1.99.1'), wrapper='strace -f -tt -e trace=openat,write'), 'sql': GBO(1048576), 'memory_limit': '4m', 'policy': 'fair', 'runs': 3,
  'observed': open('evidence/56.0.0/trace-timed/summary.txt').read().strip().splitlines(), 'evidence': ['evidence/56.0.0/trace-timed/']},
 {'id': 'E8-replay-diagnostic', 'datafusion': DF56,
  'build': {'kind': 'diagnostic', 'patch': 'diagnostic/instrumentation.patch', 'patch_sha256': sha('diagnostic/instrumentation.patch'), 'original_patch_sha256': sha('diagnostic/instrumentation.original.patch'),
            'command': 'CARGO_PROFILE_RELEASE_STRIP=false CARGO_PROFILE_RELEASE_DEBUG=line-tables-only cargo build --release -p datafusion-cli',
            'rust_toolchain': {'value': '1.99.1', 'basis': 'pinned by rust-toolchain.toml of the tree; the compiler was not recorded when the binary was built'}},
  'memory_limit': '4m', 'policy': 'fair', 'partitions': 8, 'dataset': DATA,
  'cells': ({'margin 1048576': dict(cell(['diagnostic/raw/gbo-margin-1048576-fair-4m-*.err']), sql=GBO(1048576)), 'margin 0': dict(cell(['diagnostic/raw/gbo-margin-0-fair-4m-*.err']), sql=GBO(0))}
            if glob.glob('diagnostic/raw/*.err') else {'unavailable': 'diagnostic/raw/ is shipped in the full release archive, not in Git'}),
  'evidence': ['diagnostic/SPILL-REPLAY-TRACE.md', 'diagnostic/diag-margin-0-run-2-partition-6.txt', 'diagnostic/diag-margin-1048576-run-5-partition-5.txt', 'diagnostic/checksums-public.sha256', 'diagnostic/checksums-original.sha256', 'diagnostic/raw/ (full release archive only)']},
 {'id': 'H1-55.1.0-first-runs', 'datafusion': DF551, 'build': stock('1.97.0'), 'runner': 'historical/run_all.sh', 'evidence': ['evidence/55.1.0/runs-2026-10-31/'], 'date': '2026-10-31'},
 {'id': 'H2-55.1.0-audit-rerun', 'datafusion': DF551, 'build': stock('1.97.0'), 'runner': 'historical/run_all.sh', 'evidence': ['evidence/55.1.0/audit-2026-11-23/'], 'date': '2026-11-23'},
 {'id': 'H3-55.1.0-merge-share', 'datafusion': DF551, 'build': stock('1.97.0'), 'runner': {'value': None, 'unavailable': 'typed as shell loops; commands in evidence/55.1.0/merge-share-2026-12-03/NOTE.md'},
  'cells': {'GROUP BY ORDER BY, margin 1048576, fair, 10 to 24 MB': cell(['evidence/55.1.0/merge-share-2026-12-03/group-by-order-by/nat-*m-*.err']),
            'margin 0, fair, 10 and 12 MB': cell(['evidence/55.1.0/merge-share-2026-12-03/audit-extra/m0-*.err']),
            'GROUP BY alone, fair, 10 and 12 MB': cell(['evidence/55.1.0/merge-share-2026-12-03/audit-extra/gb-*.err'])},
  'evidence': ['evidence/55.1.0/merge-share-2026-12-03/'], 'date': '2026-12-03'},
]

sums = []; dirs = {}
for d in sorted(glob.glob('evidence/*/*/')):
    info, lines = tree(d.rstrip('/')); dirs[d] = info; sums += lines
open('evidence/SHA256SUMS', 'w').write('\n'.join(sums) + '\n')
files = {p: sha(p) for p in sorted(glob.glob('sql/*.sql') + glob.glob('scripts/*') + glob.glob('pool-test/**/*.*', recursive=True) + ['pool-test/Cargo.lock']
         + [f for f in glob.glob('diagnostic/*') if os.path.isfile(f)] + glob.glob('recordings/*') + glob.glob('historical/*.*') + ['LICENSE', 'NOTICE', 'README.md', 'EVIDENCE.md', '.gitignore', 'pool-test/rust-toolchain.toml']) if os.path.isfile(p)}
vdir = 'validation/clean-2026-12-03'
vinfo, vlines = tree(vdir)
def vread(f): return open(os.path.join(vdir, f)).read().strip().splitlines()
validation = {'id': 'V1-clean-environment', 'date': '2026-12-03', 'purpose': 'check of the reproduction instructions from fresh directories; not evidence for the article',
              'report': vdir + '/REPORT.md', 'directory': vinfo,
              'stock_build': {'observed': vread('stock-build.txt')[1:]}, 'diagnostic_build': {'observed': vread('diagnostic-build.txt')[1:]},
              'pool_tests': {'toolchain_observed': vread('pool-test-toolchain.txt')[:2], 'result': re.search(r'test result: [^;]*', open(vdir + '/pool-test.out').read())[0]},
              'note': 'compiler versions observed in this run only; they are not assigned to the saved runs'}
manifest = {'laboratory': 'datafusion-memory-lab', 'article': 'Why queries spill with free memory', 'primary_datafusion': DF56,
            'machine': {'os': 'Linux x86_64', 'hardware_threads': 32, 'note': 'one machine for every saved run'},
            'outcome_reading': 'from the outputs (scripts/tally.py and this script); the CLI exit status is 0 also when a query fails and is not used',
            'experiments': experiments, 'validation': validation, 'evidence_directories': dirs, 'files_sha256': files}
open('manifest.json', 'w').write(json.dumps(manifest, indent=1, ensure_ascii=False) + '\n')
print(f"manifest.json: {len(experiments)} experiments, {len(dirs)} evidence directories ({sum(d['files'] for d in dirs.values())} files), {len(files)} files with checksums")

if '--check' in sys.argv:
    E = {e['id']: e for e in experiments}; bad = []
    def want(label, got, exp):
        if got != exp: bad.append(f"{label}: saved outputs give {got}, the article states {exp}")
    c = E['E1-greedy-fair-120m']['cells']
    want('E1 greedy', c['greedy'].get('metrics_of_completed_runs'), {'AggregateExec: mode=FinalPartitioned spill_count=0 spilled_bytes=0.0 B': 3})
    want('E1 fair', c['fair'].get('metrics_of_completed_runs'), {'AggregateExec: mode=FinalPartitioned spill_count=16 spilled_bytes=30.6 MB': 3})
    c = E['E2-sort-40m']['cells']
    want('E2 fair', c['fair']['outcomes'], {'refused:ExternalSorterMerge': 3}); want('E2 greedy', c['greedy']['outcomes'], {'refused:ExternalSorterMerge': 3})
    want('E3', E['E3-pool-tests']['result'].split(';')[0], 'test result: ok. 5 passed')
    c = E['E4-numerator-160m']['cells']
    want('E4 greedy', c['greedy, margin 10485760'].get('metrics_of_completed_runs'), {'SortExec spill_count=0 spilled_bytes=0.0 B': 6})
    want('E4 fair default', {k.split(' spilled')[0]: v for k, v in c['fair, margin 10485760'].get('metrics_of_completed_runs', {}).items()}, {'SortExec spill_count=16': 16})
    want('E4 fair zero', c['fair, margin 0'].get('metrics_of_completed_runs'), {'SortExec spill_count=0 spilled_bytes=0.0 B': 16})
    c = E['E5-denominator-4m']['cells']
    want('E5 alone', c['GROUP BY alone']['outcomes'], {'completed': 16})
    want('E5 margin 1 MB', c['with ORDER BY, margin 1048576']['outcomes'], {'refused:ExternalSorterMerge': 4, 'refused:FinalHashAggregateStream': 12})
    want('E5 margin 0', c['with ORDER BY, margin 0']['outcomes'], {'refused:ExternalSorterMerge': 2, 'refused:FinalHashAggregateStream': 14})
    sh = collections.Counter()
    for k in ('with ORDER BY, margin 1048576', 'with ORDER BY, margin 0'):
        for s, n in c[k]['aggregate_refusals'].items():
            m = re.match(r'asks ([\d.]+ \w+), holds ([\d.]+ \w+), share ([\d.]+) KB', s); sh[(m[1], m[2])] += n; sh['min'] = min(sh.get('min', 1e9), float(m[3])); sh['max'] = max(sh.get('max', 0), float(m[3]))
    want('E5 all 26 refusals ask 256 KB with 0 B held', sh[('256.0 KB', '0.0 B')], 26); want('E5 share range', (sh['min'], sh['max']), (186.2, 240.9))
    if 'margin 0' in E['E8-replay-diagnostic']['cells']:
        c = E['E8-replay-diagnostic']['cells']
        want('E8 aggregate failures', c['margin 0']['outcomes'].get('refused:FinalHashAggregateStream', 0) + c['margin 1048576']['outcomes'].get('refused:FinalHashAggregateStream', 0), 9)
    c = E['H3-55.1.0-merge-share']['cells']['GROUP BY ORDER BY, margin 1048576, fair, 10 to 24 MB']
    want('H3 55.1.0, 33 runs', c['outcomes'], {'refused:ExternalSorterMerge': 24, 'refused:FinalHashAggregateStream': 9})
    print('check: ' + ('all stated figures agree with the saved outputs' if not bad else 'DIFFERENCES'))
    for b in bad: print('  ' + b)
    sys.exit(1 if bad else 0)
