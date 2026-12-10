#!/usr/bin/env bash
# Replays the sort demo for the asciinema recording. DataFusion 56.0.0. Run from anywhere: CLI=<datafusion-cli> scripts/demo-unspillable.sh
# Output is the engine's error as printed, with the list of consumers cut to the first five.
# Which partition is refused, and the bytes that "remain available", change from run to run.
: "${CLI:?set CLI to the datafusion-cli 56.0.0 binary (see scripts/get-datafusion.sh)}"
cd "$(dirname "$0")/../sql"
type_cmd() { printf '\033[1;32m$\033[0m '; for ((i=0; i<${#1}; i++)); do printf '%s' "${1:i:1}"; sleep 0.03; done; printf '\n'; }
say() { printf '\n\033[1;36m# %s\033[0m\n' "$1"; sleep 1.5; }
run() {   # $1 policy
  type_cmd "datafusion-cli -m 40m --mem-pool-type $1 --top-memory-consumers 5 -f make_data.sql order-by.sql"; sleep 0.4
  "$CLI" -q -m 40m --mem-pool-type "$1" --top-memory-consumers 5 -f make_data.sql order-by.sql 2>&1 | fold -s -w 108; sleep 5
}
clear
say "ORDER BY over eight partitions; each sorter reserves 10 MB for its merges, and that reservation cannot spill"
type_cmd "cat order-by.sql"; sleep 0.3; grep -v '^--' order-by.sql; sleep 2
say "1. fair pool, 40 MB: a reservation that cannot spill is checked against the whole pool, not a share"
run fair
say "2. greedy pool, 40 MB: the next 10 MB do not fit in what is left of the pool"
run greedy
sleep 2
