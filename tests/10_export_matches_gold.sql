-- The CSV files that Power BI imports must contain exactly the gold tables,
-- and the control totals file must match them.
-- Run from the repository root (paths are relative).
WITH files AS (
    SELECT 'fact_gl' AS table_name, count(*) AS row_count, sum(Debit) AS total_debit, sum(Credit) AS total_credit, sum(Amount) AS total_amount
    FROM read_csv('data/gold/fact_gl.csv', header = true,
                  types = {'Debit': 'DECIMAL(18,2)', 'Credit': 'DECIMAL(18,2)', 'Amount': 'DECIMAL(18,2)'})
    UNION ALL
    SELECT 'fact_budget', count(*), NULL, NULL, sum(Amount)
    FROM read_csv('data/gold/fact_budget.csv', header = true, types = {'Amount': 'DECIMAL(18,2)'})
),
tables AS (
    SELECT 'fact_gl' AS table_name, count(*) AS row_count, sum(Debit) AS total_debit, sum(Credit) AS total_credit, sum(Amount) AS total_amount
    FROM fact_gl
    UNION ALL
    SELECT 'fact_budget', count(*), NULL, NULL, sum(Amount) FROM fact_budget
),
control AS (
    SELECT * FROM read_csv('data/control_totals.csv', header = true,
                           types = {'total_debit': 'DECIMAL(18,2)', 'total_credit': 'DECIMAL(18,2)', 'total_amount': 'DECIMAL(18,2)'})
)
SELECT 'csv file differs from gold table' AS issue, t.table_name
FROM tables t JOIN files f USING (table_name)
WHERE (t.row_count, t.total_debit, t.total_credit, t.total_amount)
      IS DISTINCT FROM (f.row_count, f.total_debit, f.total_credit, f.total_amount)
UNION ALL
SELECT 'control totals differ from gold table', t.table_name
FROM tables t JOIN control c USING (table_name)
WHERE (t.row_count, t.total_debit, t.total_credit, t.total_amount)
      IS DISTINCT FROM (c.row_count, c.total_debit, c.total_credit, c.total_amount)
UNION ALL
SELECT 'dimension file row count differs: ' || name, NULL
FROM (
    SELECT 'dim_date' AS name, (SELECT count(*) FROM dim_date) AS n_table, (SELECT count(*) FROM read_csv('data/gold/dim_date.csv', header = true)) AS n_file
    UNION ALL SELECT 'dim_company', (SELECT count(*) FROM dim_company), (SELECT count(*) FROM read_csv('data/gold/dim_company.csv', header = true))
    UNION ALL SELECT 'dim_account', (SELECT count(*) FROM dim_account), (SELECT count(*) FROM read_csv('data/gold/dim_account.csv', header = true))
    UNION ALL SELECT 'dim_cost_center', (SELECT count(*) FROM dim_cost_center), (SELECT count(*) FROM read_csv('data/gold/dim_cost_center.csv', header = true))
    UNION ALL SELECT 'dim_project', (SELECT count(*) FROM dim_project), (SELECT count(*) FROM read_csv('data/gold/dim_project.csv', header = true))
    UNION ALL SELECT 'dim_user_access', (SELECT count(*) FROM dim_user_access), (SELECT count(*) FROM read_csv('data/gold/dim_user_access.csv', header = true))
)
WHERE n_table <> n_file;
