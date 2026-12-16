-- Start as SYS AS SYSDBA in a fresh lab PDB. Do not use a production database.
set echo off
set verify off
set define on
set serveroutput on
whenever sqlerror exit failure rollback
COLUMN connected_as FORMAT A18
COLUMN container_name FORMAT A25
COLUMN default_tablespace FORMAT A25
SELECT USER AS connected_as, SYS_CONTEXT('USERENV','CON_NAME') AS container_name FROM dual;
SELECT property_value AS default_tablespace FROM database_properties
WHERE property_name = 'DEFAULT_PERMANENT_TABLESPACE';
DECLARE
  n NUMBER;
BEGIN
  IF SYS_CONTEXT('USERENV','CON_NAME') IN ('CDB$ROOT','PDB$SEED') THEN
    RAISE_APPLICATION_ERROR(-20100,'Connect to the writable lab PDB first.');
  END IF;
  SELECT COUNT(*) INTO n FROM
   (SELECT username principal FROM dba_users UNION ALL SELECT role FROM dba_roles)
  WHERE principal IN ('MANAGER_USER','MANAGER_ROLE','USER1','USER2');
  IF n > 0 THEN
    RAISE_APPLICATION_ERROR(-20101,'Name already in use. Use a fresh lab PDB.');
  END IF;
END;
/
accept mgr_pw char prompt 'New MANAGER_USER password: ' hide
CREATE USER manager_user IDENTIFIED BY "&mgr_pw";
undefine mgr_pw
CREATE ROLE manager_role;
GRANT CREATE SESSION, CREATE USER, ALTER USER, GRANT ANY PRIVILEGE TO manager_role;
GRANT SELECT ON sys.v_$session TO manager_role;
GRANT manager_role TO manager_user;
prompt 01 complete. Note the default permanent tablespace for script 02.
