-- =============================================================================
-- 40_export.sql  -  Export the gold layer to CSV for the Power BI model
-- =============================================================================
-- The Power BI semantic model imports these files. They are committed to the
-- repository; CI rebuilds them from scratch and fails if anything differs,
-- so the files can never drift away from the SQL that produces them.
-- Run from the repository root.
-- =============================================================================

COPY (SELECT * FROM dim_date        ORDER BY DateKey)       TO 'data/gold/dim_date.csv'        (HEADER, DELIMITER ',');
COPY (SELECT * FROM dim_company     ORDER BY CompanyKey)    TO 'data/gold/dim_company.csv'     (HEADER, DELIMITER ',');
COPY (SELECT * FROM dim_account     ORDER BY AccountKey)    TO 'data/gold/dim_account.csv'     (HEADER, DELIMITER ',');
COPY (SELECT * FROM dim_cost_center ORDER BY CostCenterKey) TO 'data/gold/dim_cost_center.csv' (HEADER, DELIMITER ',');
COPY (SELECT * FROM dim_project     ORDER BY ProjectKey)    TO 'data/gold/dim_project.csv'     (HEADER, DELIMITER ',');
COPY (SELECT * FROM dim_user_access ORDER BY UserEmail, CompanyKey)
                                                            TO 'data/gold/dim_user_access.csv' (HEADER, DELIMITER ',');
COPY (SELECT * EXCLUDE (LineNo) FROM fact_gl ORDER BY DocumentNo, LineNo)
                                                            TO 'data/gold/fact_gl.csv'         (HEADER, DELIMITER ',');
COPY (SELECT * FROM fact_budget ORDER BY MonthKey, CompanyKey, AccountKey, CostCenterKey)
                                                            TO 'data/gold/fact_budget.csv'     (HEADER, DELIMITER ',');

-- Control totals: what the Power BI model must show after a refresh.
COPY (
    SELECT 'fact_gl' AS table_name, count(*) AS row_count,
           sum(Debit) AS total_debit, sum(Credit) AS total_credit, sum(Amount) AS total_amount
    FROM fact_gl
    UNION ALL
    SELECT 'fact_budget', count(*), NULL, NULL, sum(Amount)
    FROM fact_budget
) TO 'data/control_totals.csv' (HEADER, DELIMITER ',');

-- Expected KPI values per company and year (plus group totals). After a refresh,
-- powerbi/.../DAXQueries/Control checks.dax must return the same numbers.
COPY (
    WITH gl AS (
        SELECT c.CompanyCode, d.Year, a.AccountCode, a.Statement, a.PLLine, f.Amount
        FROM fact_gl f
        JOIN dim_company c USING (CompanyKey)
        JOIN dim_date d    USING (DateKey)
        JOIN dim_account a USING (AccountKey)
    ),
    bud AS (
        SELECT c.CompanyCode, d.Year, a.PLLine, f.Amount
        FROM fact_budget f
        JOIN dim_company c USING (CompanyKey)
        JOIN dim_date d    ON d.DateKey = f.MonthKey
        JOIN dim_account a USING (AccountKey)
    ),
    pl AS (
        SELECT coalesce(CompanyCode, 'ALL') AS company_code, Year AS year,
               -sum(CASE WHEN PLLine = 'Revenue' THEN Amount ELSE 0 END)                                          AS revenue,
               -sum(CASE WHEN PLLine IN ('Revenue', 'Cost of sales', 'Operating expenses') THEN Amount ELSE 0 END) AS ebitda,
               -sum(CASE WHEN Statement = 'P&L' THEN Amount ELSE 0 END)                                           AS net_profit
        FROM gl
        GROUP BY GROUPING SETS ((CompanyCode, Year), (Year))
    ),
    budget AS (
        SELECT coalesce(CompanyCode, 'ALL') AS company_code, Year AS year,
               -sum(CASE WHEN PLLine = 'Revenue' THEN Amount ELSE 0 END)                                          AS revenue_budget,
               -sum(CASE WHEN PLLine IN ('Revenue', 'Cost of sales', 'Operating expenses') THEN Amount ELSE 0 END) AS ebitda_budget
        FROM bud
        GROUP BY GROUPING SETS ((CompanyCode, Year), (Year))
    ),
    closing AS (
        SELECT coalesce(g.CompanyCode, 'ALL') AS company_code, y.year,
               sum(CASE WHEN g.AccountCode = '130' THEN g.Amount ELSE 0 END) AS cash_balance,
               sum(CASE WHEN g.AccountCode = '201' THEN g.Amount ELSE 0 END) AS trade_receivables
        FROM (SELECT DISTINCT Year AS year FROM dim_date) y
        JOIN gl g ON g.Year <= y.year
        GROUP BY GROUPING SETS ((g.CompanyCode, y.year), (y.year))
    )
    SELECT p.company_code, p.year, p.revenue, p.ebitda, p.net_profit,
           b.revenue_budget, b.ebitda_budget, c.cash_balance, c.trade_receivables
    FROM pl p
    JOIN budget b  USING (company_code, year)
    JOIN closing c USING (company_code, year)
    ORDER BY p.company_code, p.year
) TO 'data/expected_kpis.csv' (HEADER, DELIMITER ',');

-- Row-level security check: what each fictitious user must see after a refresh
-- (Power BI Desktop: Modeling > View as > Other user + role "Company Manager").
COPY (
    WITH revenue AS (
        SELECT f.CompanyKey, d.Year,
               -sum(CASE WHEN a.PLLine = 'Revenue' THEN f.Amount ELSE 0 END) AS revenue
        FROM fact_gl f
        JOIN dim_date d    USING (DateKey)
        JOIN dim_account a USING (AccountKey)
        GROUP BY ALL
    )
    SELECT u.UserEmail AS user_email, u.UserRole AS user_role, r.Year AS year,
           string_agg(DISTINCT c.CompanyCode, ' ' ORDER BY c.CompanyCode) AS companies_visible,
           sum(r.revenue) AS revenue_visible
    FROM dim_user_access u
    JOIN dim_company c USING (CompanyKey)
    JOIN revenue r     USING (CompanyKey)
    GROUP BY ALL
    ORDER BY user_email, year
) TO 'data/expected_rls.csv' (HEADER, DELIMITER ',');
