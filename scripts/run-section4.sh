#!/usr/bin/env bash
# Experiments E4 and E5, DataFusion 56.0.0:
# the sort's spill metrics at 160 MB with the default merge reservation and with none, and
# at 4 MB the GROUP BY alone and with ORDER BY. Also the neighbouring cells that were run.
#   CLI=<datafusion-cli> OUT=<new directory> scripts/run-section4.sh
# REPEAT_SMALL (default 3) and REPEAT_LARGE (default 8) set the runs per cell.
set -u
. "$(dirname "$0")/common.sh"
a=${REPEAT_SMALL:-3}; b=${REPEAT_LARGE:-8}
# E5, the denominator: 4 MB (and 5 MB), fair
run group-by "$SQL/group-by.sql" 4m fair 1 "$b"
run gbo-margin-1048576 "$SQL/gbo-margin-1048576.sql" 4m fair 1 "$b"
run gbo-margin-0 "$SQL/gbo-margin-0.sql" 4m fair 1 "$b"
run gbo-margin-1048576 "$SQL/gbo-margin-1048576.sql" 5m fair 1 "$b"
run gbo-margin-262144 "$SQL/gbo-margin-262144.sql" 5m fair 1 "$b"
run group-by "$SQL/group-by.sql" 5m fair 1 "$a"
# E4, the numerator: spill metrics with the default merge reservation and with none
for m in 0 10485760; do run order-by-margin-$m "$SQL/order-by-margin-$m.sql" 120m fair 1 "$b"; done
run order-by-margin-1048576 "$SQL/order-by-margin-1048576.sql" 120m fair 1 "$a"
run order-by-margin-10485760 "$SQL/order-by-margin-10485760.sql" 120m greedy 1 "$a"
for m in 0 10485760; do
  run gbo-margin-$m "$SQL/gbo-margin-$m.sql" 120m fair 1 "$a"
  run gbo-margin-$m "$SQL/gbo-margin-$m.sql" 160m fair 1 "$b"
  run gbo-margin-$m "$SQL/gbo-margin-$m.sql" 160m greedy 1 "$a"
done
echo "done: $OUT"
