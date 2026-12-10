#!/usr/bin/env bash
# Experiment E8: the two failing 4 MB configurations with the diagnostic binary, then the
# per-partition summary of every run.
#   CLI=<diagnostic datafusion-cli> OUT=<new directory> diagnostic/run-diagnostic.sh
# REPEAT (default 6) sets the runs per configuration. Which consumer is refused varies from
# run to run; a run that fails on the sort instead of the aggregate is expected now and then.
set -u
: "${CLI:?set CLI to the diagnostic datafusion-cli (see diagnostic/build-diagnostic.sh)}"
: "${OUT:?set OUT to a new output directory}"
[ ! -e "$OUT" ] || { echo "exists: $OUT" >&2; exit 1; }
here=$(cd "$(dirname "$0")" && pwd); SQL=$here/../sql
mkdir -p "$OUT"; "$CLI" --version > "$OUT/version.txt"
for m in 1048576 0; do
  for i in $(seq 1 "${REPEAT:-6}"); do
    "$CLI" -q -m 4m --mem-pool-type fair --top-memory-consumers 60 -f "$SQL/make_data.sql" -f "$SQL/gbo-margin-$m.sql" \
      > "$OUT/gbo-margin-$m-fair-4m-$i.out" 2> "$OUT/gbo-margin-$m-fair-4m-$i.err" || true
  done
done
python3 "$here/summarize.py" "$OUT"/gbo-margin-*-fair-4m-*.err
