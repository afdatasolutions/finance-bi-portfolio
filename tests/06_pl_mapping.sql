-- Every account used in the ledger or budget is in the chart of accounts, and
-- every P&L account is mapped to a P&L line. An unmapped account would make
-- the P&L lines stop adding up to net profit.
SELECT 'P&L account without P&L line' AS issue, AccountCode, AccountName
FROM dim_account
WHERE Statement = 'P&L' AND (PLLine IS NULL OR PLLine = 'Balance sheet')
UNION ALL
SELECT 'balance sheet account mapped to a P&L line', AccountCode, AccountName
FROM dim_account
WHERE Statement = 'Balance sheet' AND PLLine <> 'Balance sheet'
UNION ALL
SELECT 'ledger account missing from chart of accounts', account_code, NULL
FROM (SELECT DISTINCT account_code FROM silver_gl_line)
WHERE account_code NOT IN (SELECT AccountCode FROM dim_account)
UNION ALL
SELECT 'mapping row for unknown account', trim(account_code), pl_line
FROM bronze_excel_pl_mapping
WHERE upper(trim(account_code)) NOT IN (SELECT AccountCode FROM dim_account);
