-- USER1 | Read-only. Repeat after both locking demonstrations.
whenever sqlerror exit failure rollback
set linesize 180
set pagesize 100
set serveroutput on size unlimited
ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY-MM-DD HH24:MI:SS';
COLUMN best_seller FORMAT A20
COLUMN CustomerName FORMAT A16
COLUMN MedicineName FORMAT A18
COLUMN Category FORMAT A16
COLUMN Name FORMAT A18
COLUMN object_name FORMAT A28
prompt Part d -- expect 13.875, 18, Paracetamol, 0 and 0
SELECT avg_sale_total('Pain relief') AS mean_sale FROM dual;
SELECT customer_spending(1) AS customer_1 FROM dual;
SELECT best_selling_medicine() AS best_seller FROM dual;
SELECT avg_sale_total('Supplements') AS no_sales FROM dual;
SELECT customer_spending(999) AS missing_customer FROM dual;

prompt Part f -- status reflects stock now, even for earlier sales
DECLARE
  v_status VARCHAR2(12);
BEGIN
  DBMS_OUTPUT.PUT_LINE('Customer | Medicine | Category | Sale date | Units | Total | Stock');
  FOR r IN (
    SELECT c.Name AS customer_name,m.Name AS medicine_name,m.Category,
           s.SaleDate,s.Quantity,s.Total,m.StockQuantity
    FROM Sales s JOIN Customers c ON c.CustomerID=s.CustomerID
    JOIN Medicines m ON m.MedicineID=s.MedicineID
    ORDER BY s.SaleID
  ) LOOP
    IF r.StockQuantity=0 THEN
      v_status := 'OUT OF STOCK';
    ELSIF r.StockQuantity<10 THEN
      v_status := 'LOW STOCK';
    ELSE
      v_status := 'IN STOCK';
    END IF;
    DBMS_OUTPUT.PUT_LINE(r.customer_name||' | '||r.medicine_name||' | '||
      r.Category||' | '||TO_CHAR(r.SaleDate,'YYYY-MM-DD HH24:MI:SS')||' | '||
      r.Quantity||' | '||TO_CHAR(r.Total,'FM99999990.00')||' | '||v_status);
  END LOOP;
END;
/
prompt Part g -- include medicines with no sales
SELECT m.MedicineID,m.Name,NVL(SUM(s.Quantity),0) AS UnitsSold,
       NVL(SUM(s.Total),0) AS Revenue
FROM Medicines m LEFT JOIN Sales s ON s.MedicineID=m.MedicineID
GROUP BY m.MedicineID,m.Name ORDER BY m.MedicineID;
prompt Part h -- two views
SELECT * FROM V_Sales_DETAILS ORDER BY SaleID;
SELECT * FROM V_Sales_SUMMARY ORDER BY Category;
SELECT object_name,object_type,status FROM user_objects
WHERE object_type IN ('FUNCTION','PROCEDURE','VIEW','TRIGGER') ORDER BY object_type,object_name;
DECLARE
  n NUMBER;
  PROCEDURE check_value(label_text VARCHAR2,actual NUMBER,expected NUMBER) IS
  BEGIN
    IF actual IS NULL OR actual<>expected THEN
      RAISE_APPLICATION_ERROR(-20110,label_text||' expected '||expected||', got '||NVL(TO_CHAR(actual),'NULL'));
    END IF;
  END;
BEGIN
  check_value('Average',avg_sale_total('Pain relief'),13.875);
  check_value('Spending',customer_spending(1),18);
  check_value('No sales',avg_sale_total('Supplements'),0);
  check_value('Missing customer',customer_spending(999),0);
  IF NVL(best_selling_medicine(),'none')<>'Paracetamol' THEN
    RAISE_APPLICATION_ERROR(-20111,'Best seller mismatch');
  END IF;
  SELECT COUNT(*) INTO n FROM V_Sales_DETAILS;
  check_value('Sales',n,6);
  SELECT COUNT(*) INTO n FROM V_Sales_SUMMARY WHERE
    (Category='Pain relief' AND SaleCount=4 AND TotalQuantity=11 AND TotalRevenue=55.50)
    OR (Category='Antibiotics' AND SaleCount=1 AND TotalQuantity=1 AND TotalRevenue=12.50)
    OR (Category='Allergy' AND SaleCount=1 AND TotalQuantity=5 AND TotalRevenue=15);
  check_value('Category totals',n,3);
  SELECT COUNT(*) INTO n FROM Medicines WHERE
    (MedicineID=1 AND StockQuantity=10) OR (MedicineID=2 AND StockQuantity=7)
    OR (MedicineID=3 AND StockQuantity=0) OR (MedicineID=4 AND StockQuantity=15)
    OR (MedicineID=5 AND StockQuantity=25);
  check_value('Stock',n,5);
  SELECT COUNT(*) INTO n FROM Sales_LOG;
  check_value('Log rows',n,7);
  SELECT COUNT(*) INTO n FROM user_objects WHERE status='INVALID';
  check_value('Invalid objects',n,0);
  DBMS_OUTPUT.PUT_LINE('PASS 6 sales, 17 units, 83.00 revenue, 7 log rows. All objects valid.');
END;
/
