-- Section 1: who is registered at the pool when a request is refused.
-- Under a limit too small to finish, the error lists every consumer registered at that
-- moment (the script asks for up to 100). It is a snapshot, not the set over the whole run.
SELECT k, count(*) FROM t GROUP BY k;
