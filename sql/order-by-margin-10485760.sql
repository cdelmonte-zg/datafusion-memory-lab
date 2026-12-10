SET datafusion.execution.sort_spill_reservation_bytes = 10485760;
EXPLAIN ANALYZE SELECT k, c FROM t ORDER BY c, k;
