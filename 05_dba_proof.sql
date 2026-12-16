-- SYS AS SYSDBA in the same PDB | run after USER1 has granted privileges
set linesize 180
set pagesize 100
COLUMN grantee FORMAT A16
COLUMN username FORMAT A16
COLUMN granted_role FORMAT A18
COLUMN privilege FORMAT A24
COLUMN owner FORMAT A12
COLUMN table_name FORMAT A22
COLUMN tablespace_name FORMAT A22
SELECT grantee,granted_role,admin_option FROM dba_role_privs WHERE grantee='MANAGER_USER';
SELECT grantee,privilege,admin_option FROM dba_sys_privs
WHERE grantee IN ('MANAGER_ROLE','USER1','USER2') ORDER BY grantee,privilege;
SELECT grantee,owner,table_name,privilege,grantable FROM dba_tab_privs
WHERE (grantee='MANAGER_ROLE' AND table_name='V_$SESSION')
   OR (grantee='USER2' AND owner='USER1') ORDER BY grantee,table_name,privilege;
SELECT username,tablespace_name,max_bytes FROM dba_ts_quotas WHERE username='USER1';
SELECT username,account_status FROM dba_users WHERE username='USER2';
