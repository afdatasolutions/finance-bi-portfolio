-- Trial balance: for every company and month the ledger nets to zero,
-- and every line is either a debit or a credit, never both or neither.
SELECT 'month does not net to zero' AS issue, c.CompanyCode, d.YearMonth, sum(f.Amount) AS difference
FROM fact_gl f
JOIN dim_company c USING (CompanyKey)
JOIN dim_date d    USING (DateKey)
GROUP BY ALL
HAVING sum(f.Amount) <> 0
UNION ALL
SELECT 'line is both or neither debit and credit', DocumentNo, LineNo::VARCHAR, Debit
FROM fact_gl
WHERE (Debit <> 0 AND Credit <> 0) OR (Debit = 0 AND Credit = 0) OR Debit < 0 OR Credit < 0;
