SET datafusion.execution.sort_spill_reservation_bytes = 1048576;
EXPLAIN ANALYZE SELECT max(r) FROM (SELECT row_number() OVER (ORDER BY c, k) AS r FROM t);
