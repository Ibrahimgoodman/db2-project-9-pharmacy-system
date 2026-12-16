-- USER2 | Part a. Historical sales. Opening stock already reflects them.
whenever sqlerror exit failure rollback
set linesize 160
set pagesize 100
set serveroutput on
ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY-MM-DD HH24:MI:SS';
DECLARE
  n NUMBER;
BEGIN
  IF USER <> 'USER2' THEN RAISE_APPLICATION_ERROR(-20104,'Connect as USER2'); END IF;
  SELECT COUNT(*) INTO n FROM user1.Sales;
  IF n <> 0 THEN RAISE_APPLICATION_ERROR(-20105,'Seed only an empty Sales table'); END IF;
END;
/
INSERT INTO user1.Sales(MedicineID,CustomerID,SaleDate,Quantity) VALUES (1,1,DATE '2025-03-01',2);
INSERT INTO user1.Sales(MedicineID,CustomerID,SaleDate,Quantity) VALUES (2,2,DATE '2025-03-02',4);
INSERT INTO user1.Sales(MedicineID,CustomerID,SaleDate,Quantity) VALUES (3,3,DATE '2025-03-03',1);
INSERT INTO user1.Sales(MedicineID,CustomerID,SaleDate,Quantity) VALUES (4,4,DATE '2025-03-04',5);
INSERT INTO user1.Sales(MedicineID,CustomerID,SaleDate,Quantity) VALUES (1,5,DATE '2025-03-05',3);
COMMIT;
COLUMN entered_by FORMAT A12
SELECT USER AS entered_by,s.* FROM user1.Sales s ORDER BY SaleID;
COLUMN table_name FORMAT A24
COLUMN privilege FORMAT A18
SELECT table_name,privilege,grantable FROM user_tab_privs_recd
WHERE owner = 'USER1' ORDER BY table_name,privilege;
