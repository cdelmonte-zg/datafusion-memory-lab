-- Sections 3 and 4: the same GROUP BY under the two pool policies, then with more partitions.
-- EXPLAIN ANALYZE reports spill_count and spilled_bytes on each operator.
EXPLAIN ANALYZE SELECT k, count(*) FROM t GROUP BY k;
