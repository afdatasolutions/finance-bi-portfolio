-- Automated commentary (sql/50_insights.sql) must be complete and must agree with the warehouse:
--   * every finding has a headline, detail, next step and source, and a priority 1-3,
--   * exactly one group headline, and its EBITDA equals EBITDA recomputed from fact_gl,
--   * every company performance finding carries that company's EBITDA recomputed from fact_gl,
--   * every finding appears in reports/monthly-insights.md, and the report month is the latest posted month.
WITH s AS (SELECT report_month FROM insight_settings),
ebitda AS (
    SELECT coalesce(c.CompanyCode, 'Group') AS scope,
           -sum(f.Amount) AS ebitda
    FROM fact_gl f
    JOIN dim_company c USING (CompanyKey)
    JOIN dim_account a USING (AccountKey)
    JOIN dim_date d    USING (DateKey), s
    WHERE a.PLLine IN ('Revenue', 'Cost of sales', 'Operating expenses')
      AND d.Year = s.report_month // 100 AND d.YearMonthNumber <= s.report_month
    GROUP BY GROUPING SETS ((c.CompanyCode), ())
),
report AS (SELECT content FROM read_text('reports/monthly-insights.md'))
SELECT 'finding without text or with a wrong priority' AS issue, insight_id::VARCHAR AS item
FROM insights
WHERE coalesce(headline, '') = '' OR coalesce(detail, '') = '' OR coalesce(action, '') = '' OR coalesce(source, '') = ''
   OR priority NOT IN (1, 2, 3)
UNION ALL
SELECT 'not exactly one group headline', count(*)::VARCHAR
FROM insights WHERE area = 'Performance' AND scope = 'Group'
HAVING count(*) <> 1
UNION ALL
SELECT 'EBITDA in a finding differs from fact_gl', i.scope
FROM insights i JOIN ebitda e USING (scope)
WHERE i.area = 'Performance' AND abs(i.value - round(e.ebitda, 2)) > 0.01
UNION ALL
SELECT 'finding missing from the Markdown report', insight_id::VARCHAR
FROM insights, report
WHERE position(headline IN report.content) = 0
UNION ALL
SELECT 'report month is not the latest month with postings', s.report_month::VARCHAR
FROM s
WHERE s.report_month <> (SELECT max(d.YearMonthNumber) FROM fact_gl f JOIN dim_date d USING (DateKey));
