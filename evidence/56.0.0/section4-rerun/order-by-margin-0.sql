SET datafusion.execution.sort_spill_reservation_bytes = 0;
EXPLAIN ANALYZE SELECT k, c FROM t ORDER BY c, k;
