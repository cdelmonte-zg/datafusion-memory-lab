-- The partition count is set BEFORE the table is created: a table created with CREATE TABLE AS
-- keeps the partitions of the plan that built it, and a later SET does not change them.
-- The script rewrites this line for the series 2, 4, 8, 16.
SET datafusion.execution.target_partitions = 16;
-- Two million rows, one distinct key per row, a second column with a thousand values.
-- The table lives in memory; each run creates it anew, so the files are self-contained.
CREATE TABLE t AS
SELECT value AS k, value % 1000 AS c
FROM generate_series(1, 2000000);
