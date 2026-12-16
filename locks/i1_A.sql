-- New USER1 session. Keep it open.
whenever sqlerror continue none
set autocommit off
UPDATE Sales SET SaleDate=SaleDate+1/1440 WHERE SaleID=1;
