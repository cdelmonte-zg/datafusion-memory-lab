-- Section 1: who is registered at the pool when a request is refused.
-- Under a limit too small to finish, the error reports up to 100 registered consumers.
-- The list is built after the refusal; concurrent progress can change it before it is printed.
-- It does not measure the maximum simultaneous registrations across the run.
SELECT k, count(*) FROM t GROUP BY k;
