-- USER1 | Run once after 04. Auto-commit must be OFF.
whenever sqlerror exit failure rollback
set serveroutput on size unlimited
set linesize 180
set pagesize 100
ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY-MM-DD HH24:MI:SS';
COLUMN tie_winner FORMAT A20
prompt Before registration. Two medicines tie at 5 units. ID 1 wins.
SELECT best_selling_medicine() AS tie_winner FROM dual;
DECLARE
  n NUMBER;
  v_stock NUMBER;
  v_sale NUMBER;
  v_log NUMBER;
  v_time DATE;
  PROCEDURE expect_failure(m NUMBER,c NUMBER,q NUMBER,expected NUMBER) IS
  BEGIN
    SAVEPOINT before_attempt;
    BEGIN
      register_sale(m,c,q);
      RAISE_APPLICATION_ERROR(-20106,'Expected rejection was missing');
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE <> expected THEN RAISE; END IF;
        DBMS_OUTPUT.PUT_LINE('PASS expected ' || SQLERRM);
    END;
    ROLLBACK TO before_attempt;
  END;
BEGIN
  SELECT COUNT(*) INTO n FROM Sales;
  SELECT StockQuantity INTO v_stock FROM Medicines WHERE MedicineID=1;
  IF n <> 5 OR v_stock <> 12 OR NVL(best_selling_medicine(),'none') <> 'Paracetamol' THEN
    RAISE_APPLICATION_ERROR(-20107,'Expected the initial five sales and stock 12');
  END IF;
  expect_failure(1,1,13,-20001);
  expect_failure(1,1,0,-20002);
  expect_failure(1,1,NULL,-20002);
  expect_failure(1,1,1.5,-20002);
  expect_failure(999,1,1,-20003);
  expect_failure(1,999,1,-20004);
  SAVEPOINT before_price_test;
  UPDATE Medicines SET Price=60000000 WHERE MedicineID=1;
  expect_failure(1,1,2,-20005);
  ROLLBACK TO before_price_test;
  v_time := SYSDATE;
  register_sale(1,1,2);
  SELECT sale_seq.CURRVAL INTO v_sale FROM dual;
  SELECT COUNT(*) INTO n FROM Sales WHERE SaleID=v_sale AND CustomerID=1
    AND MedicineID=1 AND Quantity=2 AND Total=9 AND SaleDate BETWEEN v_time AND SYSDATE;
  SELECT StockQuantity INTO v_stock FROM Medicines WHERE MedicineID=1;
  IF n<>1 OR v_stock<>10 THEN RAISE_APPLICATION_ERROR(-20108,'Registration mismatch'); END IF;
  DBMS_OUTPUT.PUT_LINE('PASS sale '||v_sale||', total 9.00, stock 12 -> 10');
  -- Part k. Correct the recorded time on the first historical sale by one minute.
  UPDATE Sales SET SaleDate=SaleDate+1/1440 WHERE SaleID=1;
  SELECT COUNT(*) INTO v_log FROM Sales_LOG
  WHERE (SaleID=v_sale AND ActionType='INSERT') OR (SaleID=1 AND ActionType='UPDATE');
  IF v_log<>2 THEN RAISE_APPLICATION_ERROR(-20109,'Audit events missing'); END IF;
  DBMS_OUTPUT.PUT_LINE('PASS trigger recorded INSERT and UPDATE');
  COMMIT;
END;
/
SELECT * FROM Sales ORDER BY SaleID;
SELECT * FROM Sales_LOG ORDER BY LogID;
SELECT MedicineID,StockQuantity FROM Medicines ORDER BY MedicineID;
