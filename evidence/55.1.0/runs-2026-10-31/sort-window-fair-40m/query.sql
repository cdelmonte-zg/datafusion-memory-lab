-- Sections 5 and 6: a sort that the planner cannot remove (the window function forces it).
-- Each partition of the sort reserves sort_spill_reservation_bytes (10 MB) that cannot spill.
SELECT max(r) FROM (SELECT row_number() OVER (ORDER BY c, k) AS r FROM t);
