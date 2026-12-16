-- MANAGER_USER in the same PDB and instance. Run while B is waiting.
set linesize 170
set pagesize 100
COLUMN actor FORMAT A10
COLUMN username FORMAT A14
COLUMN event FORMAT A42
SELECT CASE WHEN s.sid=w.blocking_session THEN 'BLOCKER' ELSE 'WAITER' END AS actor,
       s.username,s.sid,s.serial#,s.event,s.blocking_session
FROM v$session w JOIN v$session s ON s.sid IN (w.sid,w.blocking_session)
WHERE w.username='USER2' AND w.blocking_session IS NOT NULL
  AND w.event='enq: TX - row lock contention'
ORDER BY actor;
