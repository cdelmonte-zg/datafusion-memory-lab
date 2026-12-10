#!/usr/bin/env bash
# The common set (experiments E1, E2, E6): GROUP BY at 120 MB under both policies, ORDER BY
# at 40 MB under both, and at 10 and 12 MB under fair the GROUP BY alone and with ORDER BY at
# merge reservations of 0, 256 KB and 1 MB.
#   CLI=<datafusion-cli> OUT=<new directory> scripts/run-common.sh
# REPEAT_SMALL (default 3) and REPEAT_LARGE (default 8) set the runs per cell.
set -u
. "$(dirname "$0")/common.sh"
a=${REPEAT_SMALL:-3}; b=${REPEAT_LARGE:-8}
"$CLI" -q -m 4g --mem-pool-type greedy -f "$OUT/make_data.sql" -f "$SQL/plans.sql" > "$OUT/plans.out" 2> "$OUT/plans.err"
run group-by "$SQL/group-by.sql" 120m greedy 1 "$a"
run group-by "$SQL/group-by.sql" 120m fair 1 "$a"
run order-by "$SQL/order-by.sql" 40m fair 1 "$a"
run order-by "$SQL/order-by.sql" 40m greedy 1 "$a"
for pool in 10m 12m; do
  run group-by "$SQL/group-by.sql" $pool fair 1 "$b"
  for m in 0 262144 1048576; do run gbo-margin-$m "$SQL/gbo-margin-$m.sql" $pool fair 1 "$b"; done
done
echo "done: $OUT"
