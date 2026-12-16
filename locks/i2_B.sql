-- New USER2 session. This waits until i4.
whenever sqlerror continue none
set autocommit off
UPDATE user1.Sales SET SaleDate=SaleDate+2/1440 WHERE SaleID=1;
