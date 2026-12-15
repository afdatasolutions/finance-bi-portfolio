-- Reconciliation across layers: nothing may be lost or added between the raw
-- extract (after removing duplicated rows), silver and gold.
-- Compared per company: number of lines, total debit, total credit.
WITH bronze AS (
    SELECT upper(trim(company_code)) AS company_code,
           count(*) AS line_count,
           sum(replace(debit,  ',', '.')::DECIMAL(18, 2)) AS debit,
           sum(replace(credit, ',', '.')::DECIMAL(18, 2)) AS credit
    FROM (SELECT DISTINCT * FROM bronze_erp_gl_line)
    GROUP BY 1
),
silver AS (
    SELECT company_code, count(*) AS line_count, sum(debit) AS debit, sum(credit) AS credit
    FROM silver_gl_line
    GROUP BY 1
),
gold AS (
    SELECT c.CompanyCode AS company_code, count(*) AS line_count, sum(f.Debit) AS debit, sum(f.Credit) AS credit
    FROM fact_gl f
    JOIN dim_company c USING (CompanyKey)
    GROUP BY 1
)
SELECT 'bronze vs silver' AS check_name, b.company_code,
       b.line_count, s.line_count AS line_count_next, b.debit, s.debit AS debit_next, b.credit, s.credit AS credit_next
FROM bronze b FULL JOIN silver s USING (company_code)
WHERE b.line_count IS DISTINCT FROM s.line_count OR b.debit IS DISTINCT FROM s.debit OR b.credit IS DISTINCT FROM s.credit
UNION ALL
SELECT 'silver vs gold', s.company_code,
       s.line_count, g.line_count, s.debit, g.debit, s.credit, g.credit
FROM silver s FULL JOIN gold g USING (company_code)
WHERE s.line_count IS DISTINCT FROM g.line_count OR s.debit IS DISTINCT FROM g.debit OR s.credit IS DISTINCT FROM g.credit
UNION ALL
-- Budget: the unpivoted silver/gold budget must equal the Excel totals (sign aside).
SELECT 'budget excel vs gold', e.company_code, NULL, NULL, e.total, g.total, NULL, NULL
FROM (SELECT company_code,
             sum(coalesce(m01,0) + coalesce(m02,0) + coalesce(m03,0) + coalesce(m04,0) + coalesce(m05,0) + coalesce(m06,0)
               + coalesce(m07,0) + coalesce(m08,0) + coalesce(m09,0) + coalesce(m10,0) + coalesce(m11,0) + coalesce(m12,0))::DECIMAL(18, 2) AS total
      FROM bronze_excel_budget GROUP BY 1) e
FULL JOIN (SELECT c.CompanyCode AS company_code, sum(abs(f.Amount)) AS total
           FROM fact_budget f JOIN dim_company c USING (CompanyKey) GROUP BY 1) g
  USING (company_code)
WHERE e.total IS DISTINCT FROM g.total;
