-- Optional USER2 check after 07. Uses the EXECUTE grant and rolls back.
whenever sqlerror exit failure rollback
set serveroutput on
set autocommit off
DECLARE
  v_stock NUMBER;
  v_sales NUMBER;
  v_logs NUMBER;
  PROCEDURE verify_state(q NUMBER,s NUMBER,l NUMBER) IS
  BEGIN
    SELECT StockQuantity INTO v_stock FROM user1.Medicines WHERE MedicineID=2;
    SELECT COUNT(*) INTO v_sales FROM user1.Sales;
    SELECT COUNT(*) INTO v_logs FROM user1.Sales_LOG;
    IF v_stock<>q OR v_sales<>s OR v_logs<>l THEN
      RAISE_APPLICATION_ERROR(-20113,'Unexpected stock, sale or log count');
    END IF;
  END;
BEGIN
  IF USER <> 'USER2' THEN RAISE_APPLICATION_ERROR(-20114,'Connect as USER2'); END IF;
  verify_state(7,6,7);
  SAVEPOINT test_start;
  user1.register_sale(2,1,7);
  verify_state(0,7,8);
  DBMS_OUTPUT.PUT_LINE('PASS USER2 registered the last 7 units of Ibuprofen');
  UPDATE user1.Medicines SET Price=8 WHERE MedicineID=2;
  UPDATE user1.Sales SET SaleDate=SaleDate+1/1440 WHERE SaleID=2;
  SELECT COUNT(*) INTO v_sales FROM user1.Sales WHERE SaleID=2 AND Total=24;
  IF v_sales<>1 THEN RAISE_APPLICATION_ERROR(-20115,'Historical sale repriced'); END IF;
  DBMS_OUTPUT.PUT_LINE('PASS original total stayed 24.00 after price change');
  ROLLBACK TO test_start;
  verify_state(7,6,7);
  DBMS_OUTPUT.PUT_LINE('PASS rollback restored stock, sales and audit rows');
END;
/
ROLLBACK;
