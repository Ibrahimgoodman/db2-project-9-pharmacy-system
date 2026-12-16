-- Use a dedicated MANAGER_USER session in the same PDB.
set echo off
set verify off
set define on
whenever sqlerror exit failure rollback
BEGIN
  IF USER <> 'MANAGER_USER' THEN RAISE_APPLICATION_ERROR(-20112,'Connect as MANAGER_USER'); END IF;
END;
/
accept owner_pw char prompt 'New USER1 password: ' hide
accept entry_pw char prompt 'New USER2 password: ' hide
accept lab_ts char prompt 'Permanent tablespace printed in 01 (usually USERS): '
CREATE USER user1 IDENTIFIED BY "&owner_pw" DEFAULT TABLESPACE &lab_ts;
undefine owner_pw
CREATE USER user2 IDENTIFIED BY "&entry_pw";
undefine entry_pw
ALTER USER user1 QUOTA UNLIMITED ON &lab_ts;
undefine lab_ts
GRANT CREATE SESSION TO user1 WITH ADMIN OPTION;
GRANT CREATE TABLE, CREATE SEQUENCE, CREATE VIEW, CREATE PROCEDURE, CREATE TRIGGER TO user1;
-- Part c. Both statements must finish before USER2 tries to log in.
ALTER USER user2 ACCOUNT LOCK;
ALTER USER user2 ACCOUNT UNLOCK;
COLUMN username FORMAT A18
SELECT username, sid, serial# FROM v$session
WHERE sid = TO_NUMBER(SYS_CONTEXT('USERENV','SID'));
prompt 02 complete. Connect as USER1 next.
