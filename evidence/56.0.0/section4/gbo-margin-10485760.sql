SET datafusion.execution.sort_spill_reservation_bytes = 10485760;
EXPLAIN ANALYZE SELECT k, count(*) AS n FROM t GROUP BY k ORDER BY k;
