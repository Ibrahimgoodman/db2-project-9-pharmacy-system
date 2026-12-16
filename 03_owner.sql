-- USER1 | Parts a, b, d, e, h, k
whenever sqlerror exit failure rollback
set define off
set serveroutput on
set linesize 180
set pagesize 100
BEGIN
  IF USER <> 'USER1' THEN RAISE_APPLICATION_ERROR(-20102,'Connect as USER1'); END IF;
END;
/
GRANT CREATE SESSION TO user2;
CREATE SEQUENCE medicine_seq START WITH 1 NOCACHE;
CREATE SEQUENCE customer_seq START WITH 1 NOCACHE;
CREATE SEQUENCE sale_seq START WITH 1 NOCACHE;
CREATE SEQUENCE log_seq START WITH 1 NOCACHE;

CREATE TABLE Medicines (
  MedicineID NUMBER CONSTRAINT medicines_pk PRIMARY KEY,
  Name VARCHAR2(50) NOT NULL,
  Category VARCHAR2(30) NOT NULL,
  Price NUMBER(10,2) NOT NULL CONSTRAINT price_positive CHECK (Price > 0),
  StockQuantity NUMBER NOT NULL CONSTRAINT stock_valid
    CHECK (StockQuantity >= 0 AND StockQuantity = TRUNC(StockQuantity))
);
CREATE TABLE Customers (
  CustomerID NUMBER CONSTRAINT customers_pk PRIMARY KEY,
  Name VARCHAR2(50) NOT NULL,
  Phone VARCHAR2(20) NOT NULL CONSTRAINT phone_unique UNIQUE
);
CREATE TABLE Sales (
  SaleID NUMBER CONSTRAINT sales_pk PRIMARY KEY,
  MedicineID NUMBER NOT NULL CONSTRAINT sale_med_fk REFERENCES Medicines(MedicineID),
  CustomerID NUMBER NOT NULL CONSTRAINT sale_cust_fk REFERENCES Customers(CustomerID),
  SaleDate DATE DEFAULT SYSDATE NOT NULL,
  Quantity NUMBER NOT NULL CONSTRAINT qty_valid CHECK (Quantity > 0 AND Quantity = TRUNC(Quantity)),
  Total NUMBER(10,2) NOT NULL CONSTRAINT total_positive CHECK (Total > 0)
);
CREATE TABLE Sales_LOG (
  LogID NUMBER CONSTRAINT sales_log_pk PRIMARY KEY,
  SaleID NUMBER NOT NULL CONSTRAINT log_sale_fk REFERENCES Sales(SaleID),
  ActionType VARCHAR2(6) NOT NULL CONSTRAINT log_action CHECK (ActionType IN ('INSERT','UPDATE')),
  ActionTime TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
);

INSERT INTO Medicines VALUES (medicine_seq.NEXTVAL,'Paracetamol','Pain relief',4.50,12);
INSERT INTO Medicines VALUES (medicine_seq.NEXTVAL,'Ibuprofen','Pain relief',6,7);
INSERT INTO Medicines VALUES (medicine_seq.NEXTVAL,'Amoxicillin','Antibiotics',12.50,0);
INSERT INTO Medicines VALUES (medicine_seq.NEXTVAL,'Cetirizine','Allergy',3,15);
INSERT INTO Medicines VALUES (medicine_seq.NEXTVAL,'Vitamin C','Supplements',8,25);
INSERT INTO Customers VALUES (customer_seq.NEXTVAL,'Maya Ali','0500000001');
INSERT INTO Customers VALUES (customer_seq.NEXTVAL,'Omar Sami','0500000002');
INSERT INTO Customers VALUES (customer_seq.NEXTVAL,'Lina Noor','0500000003');
INSERT INTO Customers VALUES (customer_seq.NEXTVAL,'Rami Adel','0500000004');
INSERT INTO Customers VALUES (customer_seq.NEXTVAL,'Sara Zaki','0500000005');
COMMIT;

-- A separate BEFORE trigger supplies keys and prices for direct inserts too.
-- A quantity correction uses the original unit price. Keep historical totals
-- unchanged on other edits. Changing the medicine is a new pricing decision.
CREATE OR REPLACE TRIGGER sales_price_biu
BEFORE INSERT OR UPDATE ON Sales FOR EACH ROW
DECLARE
  v_price Medicines.Price%TYPE;
BEGIN
  IF INSERTING THEN
    :NEW.SaleID := sale_seq.NEXTVAL;
  END IF;
  IF INSERTING OR :NEW.MedicineID <> :OLD.MedicineID THEN
    SELECT Price INTO v_price FROM Medicines WHERE MedicineID = :NEW.MedicineID;
    :NEW.Total := :NEW.Quantity * v_price;
  ELSE
    :NEW.Total := :NEW.Quantity * (:OLD.Total / :OLD.Quantity);
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20003,'Unknown medicine');
END;
/
SHOW ERRORS TRIGGER sales_price_biu
CREATE OR REPLACE TRIGGER sales_audit_aiu
AFTER INSERT OR UPDATE ON Sales FOR EACH ROW
DECLARE
  v_action Sales_LOG.ActionType%TYPE;
BEGIN
  IF INSERTING THEN
    v_action := 'INSERT';
  ELSIF UPDATING THEN
    v_action := 'UPDATE';
  END IF;
  INSERT INTO Sales_LOG(LogID,SaleID,ActionType)
  VALUES (log_seq.NEXTVAL,:NEW.SaleID,v_action);
END;
/
SHOW ERRORS TRIGGER sales_audit_aiu

CREATE OR REPLACE FUNCTION avg_sale_total(p_category VARCHAR2) RETURN NUMBER IS
  v_avg NUMBER;
BEGIN
  SELECT NVL(AVG(s.Total),0) INTO v_avg
  FROM Sales s JOIN Medicines m ON m.MedicineID = s.MedicineID
  WHERE m.Category = p_category;
  RETURN v_avg;
END;
/
SHOW ERRORS FUNCTION avg_sale_total
CREATE OR REPLACE FUNCTION customer_spending(p_customer_id NUMBER) RETURN NUMBER IS
  v_sum NUMBER;
BEGIN
  SELECT NVL(SUM(Total),0) INTO v_sum FROM Sales WHERE CustomerID = p_customer_id;
  RETURN v_sum;
END;
/
SHOW ERRORS FUNCTION customer_spending
CREATE OR REPLACE FUNCTION best_selling_medicine RETURN VARCHAR2 IS
  v_name Medicines.Name%TYPE;
BEGIN
  SELECT Name INTO v_name FROM (
    SELECT m.Name FROM Medicines m JOIN Sales s ON m.MedicineID = s.MedicineID
    GROUP BY m.MedicineID,m.Name
    ORDER BY SUM(s.Quantity) DESC,m.MedicineID ASC
  ) WHERE ROWNUM = 1;
  RETURN v_name;
EXCEPTION
  WHEN NO_DATA_FOUND THEN RETURN NULL;
END;
/
SHOW ERRORS FUNCTION best_selling_medicine

CREATE OR REPLACE PROCEDURE register_sale(
  p_medicine_id NUMBER, p_customer_id NUMBER, p_quantity NUMBER
) IS
  v_stock Medicines.StockQuantity%TYPE;
  v_price Medicines.Price%TYPE;
  v_count NUMBER;
BEGIN
  IF p_quantity IS NULL OR p_quantity <= 0 OR p_quantity <> TRUNC(p_quantity) THEN
    RAISE_APPLICATION_ERROR(-20002,'Quantity must be a positive whole number');
  END IF;
  SELECT COUNT(*) INTO v_count FROM Customers WHERE CustomerID = p_customer_id;
  IF v_count = 0 THEN RAISE_APPLICATION_ERROR(-20004,'Unknown customer'); END IF;
  BEGIN
    SELECT StockQuantity,Price INTO v_stock,v_price FROM Medicines
    WHERE MedicineID = p_medicine_id FOR UPDATE;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20003,'Unknown medicine');
  END;
  IF v_stock < p_quantity THEN
    RAISE_APPLICATION_ERROR(-20001,'Insufficient stock. Available units = ' || v_stock);
  END IF;
  IF p_quantity > 99999999.99 / v_price THEN
    RAISE_APPLICATION_ERROR(-20005,'Sale exceeds the monetary column limit');
  END IF;
  -- The BEFORE trigger assigns SaleID and calculates Total using the locked price.
  INSERT INTO Sales(MedicineID,CustomerID,SaleDate,Quantity)
  VALUES (p_medicine_id,p_customer_id,SYSDATE,p_quantity);
  UPDATE Medicines SET StockQuantity = StockQuantity - p_quantity
  WHERE MedicineID = p_medicine_id;
  -- The caller owns the transaction.
END;
/
SHOW ERRORS PROCEDURE register_sale

CREATE OR REPLACE VIEW V_Sales_DETAILS AS
SELECT s.SaleID,s.MedicineID,s.CustomerID,c.Name AS CustomerName,
       m.Name AS MedicineName,m.Category,s.SaleDate,s.Quantity,s.Total
FROM Sales s JOIN Customers c ON c.CustomerID = s.CustomerID
JOIN Medicines m ON m.MedicineID = s.MedicineID;
CREATE OR REPLACE VIEW V_Sales_SUMMARY AS
SELECT m.Category,COUNT(*) AS SaleCount,SUM(s.Quantity) AS TotalQuantity,
       SUM(s.Total) AS TotalRevenue
FROM Medicines m JOIN Sales s ON s.MedicineID = m.MedicineID
GROUP BY m.Category;

DECLARE
  n NUMBER;
BEGIN
  SELECT COUNT(*) INTO n FROM user_objects WHERE status = 'INVALID';
  IF n > 0 THEN RAISE_APPLICATION_ERROR(-20103,'Invalid objects. Inspect USER_ERRORS.'); END IF;
END;
/
GRANT SELECT ON Medicines TO user2 WITH GRANT OPTION;
GRANT UPDATE ON Medicines TO user2;
GRANT SELECT ON Customers TO user2;
GRANT SELECT, INSERT, UPDATE ON Sales TO user2;
GRANT SELECT ON Sales_LOG TO user2;
GRANT EXECUTE ON register_sale TO user2;

COLUMN name FORMAT A20
COLUMN category FORMAT A15
COLUMN grantee FORMAT A14
COLUMN table_name FORMAT A22
COLUMN privilege FORMAT A16
SELECT * FROM Medicines ORDER BY MedicineID;
SELECT * FROM Customers ORDER BY CustomerID;
SELECT grantee,table_name,privilege,grantable FROM user_tab_privs_made
WHERE grantee='USER2' ORDER BY table_name,privilege;
prompt 03 complete. Connect as USER2.
