-- Controlling sanity checks on month-end balances, per company:
--   * the bank balance is never negative (the companies have no overdraft),
--   * trade receivables have a debit balance, trade payables a credit balance,
--   * gross margin is between 0% and 60% every month.
WITH monthly AS (
    SELECT c.CompanyCode, d.YearMonthNumber,
           sum(CASE WHEN a.AccountCode = '130' THEN f.Amount ELSE 0 END) AS bank,
           sum(CASE WHEN a.AccountCode = '201' THEN f.Amount ELSE 0 END) AS receivables,
           sum(CASE WHEN a.AccountCode = '202' THEN f.Amount ELSE 0 END) AS payables,
           -sum(CASE WHEN a.PLLine = 'Revenue' THEN f.Amount ELSE 0 END) AS revenue,
           -sum(CASE WHEN a.PLLine IN ('Revenue', 'Cost of sales') THEN f.Amount ELSE 0 END) AS gross_margin
    FROM fact_gl f
    JOIN dim_company c USING (CompanyKey)
    JOIN dim_account a USING (AccountKey)
    JOIN dim_date d    USING (DateKey)
    GROUP BY ALL
),
balances AS (
    SELECT *,
           sum(bank)        OVER w AS bank_balance,
           sum(receivables) OVER w AS receivables_balance,
           sum(payables)    OVER w AS payables_balance
    FROM monthly
    WINDOW w AS (PARTITION BY CompanyCode ORDER BY YearMonthNumber)
)
SELECT 'negative bank balance' AS issue, CompanyCode, YearMonthNumber, bank_balance AS value
FROM balances WHERE bank_balance < 0
UNION ALL
SELECT 'receivables with credit balance', CompanyCode, YearMonthNumber, receivables_balance
FROM balances WHERE receivables_balance < 0
UNION ALL
SELECT 'payables with debit balance', CompanyCode, YearMonthNumber, payables_balance
FROM balances WHERE payables_balance > 0
UNION ALL
SELECT 'gross margin outside 0-60%', CompanyCode, YearMonthNumber, round(gross_margin / revenue, 4)
FROM balances WHERE revenue <= 0 OR gross_margin / revenue NOT BETWEEN 0 AND 0.60;
