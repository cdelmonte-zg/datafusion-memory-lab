#!/usr/bin/env bash
# Runner of evidence/55.1.0/runs-2026-10-31/ and evidence/55.1.0/audit-2026-11-23/ (DataFusion 55.1.0).
#   CLI=<datafusion-cli 55.1.0> OUT=<new directory> historical/run_all.sh
# REPEAT (default 3) sets the runs per configuration. Writes <OUT>/<configuration>/run<n>.{out,err,status}
# with the SQL executed beside them, and <OUT>/summary.tsv. SUMMARY_ONLY=1 rebuilds the summary.
# run<n>.status is the CLI's exit status, 0 also when the query fails.
set -u -o pipefail
HERE=$(cd "$(dirname "$0")" && pwd); SQL=$HERE/../sql
REPEAT=${REPEAT:-3}
OUT=${OUT:-runs}
[[ "$REPEAT" =~ ^[1-9][0-9]*$ ]] || { echo 'REPEAT must be a positive integer' >&2; exit 1; }
if [ -z "${SUMMARY_ONLY:-}" ]; then
  : "${CLI:?set CLI to datafusion-cli 55.1.0}"
  [ -x "$CLI" ] || command -v "$CLI" >/dev/null 2>&1 || { echo "Cannot execute CLI: $CLI" >&2; exit 1; }
  [ ! -e "$OUT" ] || { echo "Output path already exists: $OUT; choose a new OUT" >&2; exit 1; }
  mkdir -p "$OUT" || exit 1
  "$CLI" --version > "$OUT/version.txt" || exit 1
else
  [ -d "$OUT" ] || { echo "No recorded runs at $OUT" >&2; exit 1; }
fi

# name | pool | policy | top consumers | sql file | partitions (rewrites the SET line)
CONFIGS='
group-by-greedy-120m     120m greedy 3   group-by.sql    8
group-by-fair-120m       120m fair   3   group-by.sql    8
group-by-fair-80m-p2     80m  fair   3   group-by.sql    2
group-by-fair-80m-p4     80m  fair   3   group-by.sql    4
group-by-fair-80m-p8     80m  fair   3   group-by.sql    8
group-by-fair-80m-p16    80m  fair   3   group-by.sql    16
sort-window-fair-40m     40m  fair   5   sort-window.sql 8
sort-window-greedy-40m   40m  greedy 5   sort-window.sql 8
consumers-fair-2m        2m   fair   100 consumers.sql   8
'
run_one() {
  local name=$1 pool=$2 policy=$3 top=$4 sql=$5 parts=$6 n=$7
  local dir="$OUT/$name"; mkdir -p "$dir"
  sed -E "s/^(SET datafusion.execution.target_partitions = )[0-9]+;/\1$parts;/" "$SQL/make_data.sql" > "$dir/make_data.sql"
  if [ -f "$HERE/$sql" ]; then sql="$HERE/$sql"; else sql="$SQL/$sql"; fi
  cp "$sql" "$dir/query.sql"
  "$CLI" -q -m "$pool" --mem-pool-type "$policy" --top-memory-consumers "$top" \
         -f "$dir/make_data.sql" "$dir/query.sql" > "$dir/run$n.out" 2> "$dir/run$n.err"
  local status=$?
  printf '%s\n' "$status" > "$dir/run$n.status"
  echo "$name $pool $policy p=$parts run $n: exit $status"
}
summary() {
  local name=$1 n=$2 dir="$OUT/$1" both
  [ -f "$dir/run$n.out" ] && [ -f "$dir/run$n.err" ] || {
    echo "Missing output for $name run $n" >&2; return 1;
  }
  both=$(cat "$dir/run$n.out" "$dir/run$n.err")
  # final aggregate: spill_count and spilled_bytes; partial aggregate: spill_count
  local final partial failing policy avail registered
  final=$(grep -E 'AggregateExec: mode=FinalPartitioned' <<< "$both" | grep -oE 'spill_count=[0-9]+, spilled_bytes=[^,]+' | head -1)
  partial=$(grep -E 'AggregateExec: mode=Partial' <<< "$both" | grep -oE 'spill_count=[0-9]+' | head -1)
  failing=$(grep -oE 'Failed to allocate additional [^ ]+ [^ ]+ for [A-Za-z-]+(\[[0-9]+\])?' <<< "$both" | head -1 | sed -E 's/.*for //')
  avail=$(grep -oE '[0-9.]+ [KMG]?B remain available for the total memory pool' <<< "$both" | head -1 | sed -E 's/ remain.*//')
  policy=$(grep -oE '(greedy|fair)\([^)]*\)' <<< "$both" | head -1)
  registered=$(grep -E '^  [A-Za-z-]+(\[[0-9]+\])?#[0-9]+\(can spill' <<< "$both" | sed -E 's/^  ([A-Za-z-]+).*/\1/' | sort | uniq -c | awk '{printf "%s %s; ", $2, $1}')
  if [[ "$name" == group-by-* && -z "$final" ]] || \
     [[ "$name" == sort-window-* && "$failing" != ExternalSorterMerge\[* ]] || \
     [[ "$name" == consumers-* && -z "$failing" ]]; then
    echo "Expected metric or memory error missing for $name run $n" >&2; return 1
  fi
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$name" "$n" "${final:--}" "${partial:+partial $partial}" "${failing:--}" "${avail:--}" "${policy:--}" "${registered:-0}"
}
printf 'configuration\trun\tfinal aggregate\tpartial aggregate\tconsumer refused\tremain available\tpool at failure\tconsumers listed\n' > "$OUT/summary.tsv"
summary_failed=0
while read -r name pool policy top sql parts; do
  [ -z "$name" ] && continue
  for n in $(seq 1 "$REPEAT"); do
    [ -z "${SUMMARY_ONLY:-}" ] && run_one "$name" "$pool" "$policy" "$top" "$sql" "$parts" "$n"
    summary "$name" "$n" >> "$OUT/summary.tsv" || summary_failed=1
  done
done <<< "$CONFIGS"
echo
if command -v column >/dev/null 2>&1; then
  column -t -s $'\t' "$OUT/summary.tsv"
else
  cat "$OUT/summary.tsv"
fi
exit "$summary_failed"
