-- Sections 5 and 6: a sort that the planner cannot remove (the window function forces it).
-- Each active sort partition requests sort_spill_reservation_bytes (10 MB) for its merge.
-- That reservation cannot spill; its growth is checked against the global capacity under both policies.
SELECT max(r) FROM (SELECT row_number() OVER (ORDER BY c, k) AS r FROM t);
