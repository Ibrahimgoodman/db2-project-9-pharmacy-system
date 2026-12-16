-- USER1 holds the Sales row.
whenever sqlerror continue none
set autocommit off
UPDATE Sales SET SaleDate=SaleDate+1/1440 WHERE SaleID=2;
