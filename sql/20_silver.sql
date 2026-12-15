-- =============================================================================
-- 20_silver.sql  -  Silver layer: cleaned, typed and conformed data
-- =============================================================================
-- Rules applied here:
--   * codes trimmed and upper-cased,
--   * text amounts with a decimal comma converted to DECIMAL(18,2),
--   * DD.MM.YYYY text dates converted to DATE,
--   * duplicated GL lines from repeated extracts removed (one row per document/line),
--   * the wide Excel budget unpivoted to one row per month and converted to the
--     accounting sign used in the ledger (debit positive, credit negative).
-- =============================================================================

CREATE OR REPLACE TABLE silver_company AS
SELECT
    upper(trim(company_code)) AS company_code,
    trim(company_name)        AS company_name,
    trim(segment)             AS segment
FROM bronze_erp_company;

CREATE OR REPLACE TABLE silver_account AS
SELECT
    upper(trim(a.account_code))                                     AS account_code,
    trim(a.account_name)                                            AS account_name,
    CASE a.account_type WHEN 'P' THEN 'P&L' ELSE 'Balance sheet' END AS statement,
    coalesce(m.pl_line, 'Balance sheet')                            AS pl_line,
    coalesce(m.pl_line_order, 99)                                   AS pl_line_order
FROM bronze_erp_account a
LEFT JOIN bronze_excel_pl_mapping m
       ON upper(trim(m.account_code)) = upper(trim(a.account_code));

CREATE OR REPLACE TABLE silver_cost_center AS
SELECT
    upper(trim(cost_center_code)) AS cost_center_code,
    trim(cost_center_name)        AS cost_center_name
FROM bronze_erp_cost_center;

CREATE OR REPLACE TABLE silver_project AS
SELECT
    upper(trim(project_code))                               AS project_code,
    trim(project_name)                                      AS project_name,
    trim(customer)                                          AS customer,
    strptime(start_date, '%d.%m.%Y')::DATE                  AS start_date,
    strptime(end_date,   '%d.%m.%Y')::DATE                  AS end_date,
    replace(contract_value, ',', '.')::DECIMAL(18, 2)       AS contract_value
FROM bronze_erp_project;

CREATE OR REPLACE TABLE silver_gl_line AS
SELECT
    trim(document_no)                                       AS document_no,
    line_no::INTEGER                                        AS line_no,
    upper(trim(company_code))                               AS company_code,
    strptime(posting_date, '%d.%m.%Y')::DATE                AS posting_date,
    upper(trim(account_code))                               AS account_code,
    nullif(upper(trim(cost_center_code)), '')               AS cost_center_code,
    nullif(upper(trim(project_code)), '')                   AS project_code,
    replace(debit,  ',', '.')::DECIMAL(18, 2)               AS debit,
    replace(credit, ',', '.')::DECIMAL(18, 2)               AS credit,
    trim(description)                                       AS description
FROM bronze_erp_gl_line
-- Remove duplicates created by repeated extracts: keep one row per document line.
QUALIFY row_number() OVER (PARTITION BY trim(document_no), line_no::INTEGER ORDER BY posting_date) = 1;

CREATE OR REPLACE TABLE silver_budget AS
WITH long AS (
    UNPIVOT bronze_excel_budget
    ON m01, m02, m03, m04, m05, m06, m07, m08, m09, m10, m11, m12
    INTO NAME month_col VALUE amount
)
SELECT
    upper(trim(l.company_code))                                       AS company_code,
    make_date(l.year::INTEGER, replace(l.month_col, 'm', '')::INTEGER, 1) AS month_start,
    upper(trim(l.account_code))                                       AS account_code,
    upper(trim(l.cost_center_code))                                   AS cost_center_code,
    -- Excel holds positive numbers; the ledger uses debit - credit, so revenue is negative.
    (CASE WHEN a.pl_line = 'Revenue' THEN -1 ELSE 1 END * l.amount)::DECIMAL(18, 2) AS amount
FROM long l
JOIN silver_account a ON a.account_code = upper(trim(l.account_code))
WHERE l.amount IS NOT NULL;
