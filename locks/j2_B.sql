-- USER2 holds the Medicines row.
whenever sqlerror continue none
set autocommit off
UPDATE user1.Medicines SET StockQuantity=StockQuantity+1 WHERE MedicineID=2;
