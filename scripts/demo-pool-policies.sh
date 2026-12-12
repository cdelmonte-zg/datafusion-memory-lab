#!/usr/bin/env bash
# Replays the GROUP BY demo for the asciinema recording. DataFusion 56.0.0. Run from anywhere: CLI=<datafusion-cli> scripts/demo-pool-policies.sh
# Output is trimmed for the terminal: only the spill metrics of the two aggregates from EXPLAIN ANALYZE.
# The counts belong to this machine; the direction (none under greedy, some under fair) is what
# the recording shows.
: "${CLI:?set CLI to the datafusion-cli 56.0.0 binary (see scripts/get-datafusion.sh)}"
cd "$(dirname "$0")/../sql"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
type_cmd() { printf '\033[1;32m$\033[0m '; for ((i=0; i<${#1}; i++)); do printf '%s' "${1:i:1}"; sleep 0.03; done; printf '\n'; }
say() { printf '\n\033[1;36m# %s\033[0m\n' "$1"; sleep 1.5; }
spills() {   # $1 limit, $2 policy, $3 partitions
  sed -E "s/^(SET datafusion.execution.target_partitions = )[0-9]+;/\1$3;/" make_data.sql > "$TMP/make_data.sql"
  "$CLI" -q -m "$1" --mem-pool-type "$2" -f "$TMP/make_data.sql" group-by.sql 2>&1 \
    | grep -E 'AggregateExec: mode=' \
    | sed -E 's/^\| *\| *//; s/^ *//; s/AggregateExec: mode=([A-Za-z]+).*spill_count=([0-9]+), spilled_bytes=([^,]+),.*/\1 aggregate: spill_count=\2, spilled_bytes=\3/'
}
run() {   # $1 limit, $2 policy, $3 partitions
  type_cmd "# $3 partitions (set in make_data.sql); output trimmed to the spill metrics"; sleep 0.4
  type_cmd "datafusion-cli -m $1 --mem-pool-type $2 -f make_data.sql group-by.sql"; sleep 0.4
  spills "$1" "$2" "$3"; sleep 3
}
clear
say "two million rows, one key each, in memory; the same GROUP BY k under a limit of 120 MB"
type_cmd "cat group-by.sql"; sleep 0.3; grep -v '^--' group-by.sql; sleep 2
say "1. greedy pool: every request counts against the whole limit"
run 120m greedy 8
say "2. fair pool, same limit: each spillable reservation is checked against its share"
run 120m fair 8
sleep 2
