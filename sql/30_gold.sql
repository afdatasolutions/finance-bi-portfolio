-- =============================================================================
-- 30_gold.sql  -  Gold layer: star schema for reporting
-- =============================================================================
-- Dimensions get integer surrogate keys. Ledger lines without a cost centre or
-- project (for example balance sheet lines) point to an explicit "unassigned"
-- member with key -1, so every fact row joins to every dimension.
--
-- Facts:
--   fact_gl      one row per general ledger line (actuals), grain = document line
--   fact_budget  one row per company / month / account / cost centre (budget)
-- Amounts follow the ledger convention: Amount = Debit - Credit.
-- =============================================================================

CREATE OR REPLACE TABLE dim_date AS
SELECT
    (year(d) * 10000 + month(d) * 100 + day(d))::INTEGER  AS DateKey,
    d::DATE                                               AS Date,
    year(d)::INTEGER                                      AS Year,
    'Q' || quarter(d)                                     AS Quarter,
    year(d) || ' Q' || quarter(d)                         AS YearQuarter,
    month(d)::INTEGER                                     AS MonthNumber,
    strftime(d, '%b')                                     AS MonthName,
    strftime(d, '%Y-%m')                                  AS YearMonth,
    (year(d) * 100 + month(d))::INTEGER                   AS YearMonthNumber
FROM range(TIMESTAMP '2024-01-01', TIMESTAMP '2026-01-01', INTERVAL 1 DAY) t(d);

CREATE OR REPLACE TABLE dim_company AS
SELECT
    row_number() OVER (ORDER BY company_code)::INTEGER AS CompanyKey,
    company_code                                       AS CompanyCode,
    company_name                                       AS CompanyName,
    segment                                            AS Segment
FROM silver_company;

CREATE OR REPLACE TABLE dim_account AS
SELECT
    row_number() OVER (ORDER BY account_code)::INTEGER AS AccountKey,
    account_code                                       AS AccountCode,
    account_name                                       AS AccountName,
    account_code || ' ' || account_name                AS Account,
    statement                                          AS Statement,
    pl_line                                            AS PLLine,
    pl_line_order::INTEGER                             AS PLLineOrder
FROM silver_account;

CREATE OR REPLACE TABLE dim_cost_center AS
SELECT -1 AS CostCenterKey, 'N/A' AS CostCenterCode, 'Unassigned' AS CostCenterName
UNION ALL
SELECT
    row_number() OVER (ORDER BY cost_center_code)::INTEGER,
    cost_center_code,
    cost_center_name
FROM silver_cost_center;

CREATE OR REPLACE TABLE dim_project AS
SELECT -1 AS ProjectKey, 'N/A' AS ProjectCode, 'No project' AS ProjectName, 'N/A' AS Customer,
       NULL::DATE AS StartDate, NULL::DATE AS EndDate, 'N/A' AS Status, NULL::DECIMAL(18, 2) AS ContractValue
UNION ALL
SELECT
    row_number() OVER (ORDER BY project_code)::INTEGER,
    project_code,
    project_name,
    customer,
    start_date,
    end_date,
    CASE WHEN end_date <= DATE '2025-12-31' THEN 'Completed' ELSE 'In progress' END,
    contract_value
FROM silver_project;

CREATE OR REPLACE TABLE fact_gl AS
SELECT
    g.document_no                                                         AS DocumentNo,
    g.line_no                                                             AS LineNo,
    (year(g.posting_date) * 10000 + month(g.posting_date) * 100 + day(g.posting_date))::INTEGER AS DateKey,
    c.CompanyKey,
    a.AccountKey,
    coalesce(cc.CostCenterKey, -1)                                        AS CostCenterKey,
    coalesce(p.ProjectKey, -1)                                            AS ProjectKey,
    g.debit                                                               AS Debit,
    g.credit                                                              AS Credit,
    g.debit - g.credit                                                    AS Amount
FROM silver_gl_line g
JOIN dim_company c          ON c.CompanyCode = g.company_code
JOIN dim_account a          ON a.AccountCode = g.account_code
LEFT JOIN dim_cost_center cc ON cc.CostCenterCode = g.cost_center_code
LEFT JOIN dim_project p      ON p.ProjectCode = g.project_code;

CREATE OR REPLACE TABLE fact_budget AS
SELECT
    (year(b.month_start) * 10000 + month(b.month_start) * 100 + 1)::INTEGER AS MonthKey,
    c.CompanyKey,
    a.AccountKey,
    coalesce(cc.CostCenterKey, -1)                                          AS CostCenterKey,
    b.amount                                                                AS Amount
FROM silver_budget b
JOIN dim_company c          ON c.CompanyCode = b.company_code
JOIN dim_account a          ON a.AccountCode = b.account_code
LEFT JOIN dim_cost_center cc ON cc.CostCenterCode = b.cost_center_code;
