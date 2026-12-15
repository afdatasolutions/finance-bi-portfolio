-- Budget completeness: every company has revenue, cost of sales and operating
-- expense budget for every month, and budget is only set on P&L accounts.
WITH expected AS (
    SELECT c.CompanyKey, c.CompanyCode, m.MonthKey, l.PLLine
    FROM dim_company c
    CROSS JOIN (SELECT DISTINCT (Year * 10000 + MonthNumber * 100 + 1) AS MonthKey FROM dim_date) m
    CROSS JOIN (VALUES ('Revenue'), ('Cost of sales'), ('Operating expenses')) l(PLLine)
),
actual AS (
    SELECT DISTINCT f.CompanyKey, f.MonthKey, a.PLLine
    FROM fact_budget f
    JOIN dim_account a USING (AccountKey)
)
SELECT 'missing budget' AS issue, e.CompanyCode, e.MonthKey, e.PLLine
FROM expected e
ANTI JOIN actual a ON a.CompanyKey = e.CompanyKey AND a.MonthKey = e.MonthKey AND a.PLLine = e.PLLine
UNION ALL
SELECT 'budget on balance sheet account', NULL, f.MonthKey, a.AccountCode
FROM fact_budget f
JOIN dim_account a USING (AccountKey)
WHERE a.Statement <> 'P&L';
