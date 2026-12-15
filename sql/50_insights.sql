-- =============================================================================
-- 50_insights.sql  -  Automated month-end commentary (rules and thresholds, no AI)
-- =============================================================================
-- Turns the gold layer into a short list of findings for management: what
-- happened, how material it is and a suggested next step. Every number uses
-- the same definitions as data/expected_kpis.csv (Amount = Debit - Credit;
-- revenue and EBITDA shown with management sign). Thresholds are explicit in
-- insight_settings, so the commentary is reproducible and reviewable.
--
-- Output:
--   insights                       one row per finding  -> data/insights.csv
--   insights_report                the same findings as Markdown
--                                                       -> reports/monthly-insights.md
-- tests/11_insights.sql reconciles the figures used here with the warehouse.
-- =============================================================================

CREATE OR REPLACE MACRO pln(x) AS format('{:,.0f}', round(x, 0)) || ' PLN';
CREATE OR REPLACE MACRO signed_pln(x) AS (CASE WHEN x >= 0 THEN '+' ELSE '-' END) || format('{:,.0f}', abs(round(x, 0))) || ' PLN';
CREATE OR REPLACE MACRO pct(x) AS format('{:.1f}', round(x * 100, 1)) || '%';
CREATE OR REPLACE MACRO signed_pct(x) AS (CASE WHEN x >= 0 THEN '+' ELSE '-' END) || format('{:.1f}', abs(round(x * 100, 1))) || '%';

-- Thresholds and the reporting month (latest month with ledger postings).
CREATE OR REPLACE TABLE insight_settings AS
SELECT
    (SELECT max(d.YearMonthNumber) FROM fact_gl f JOIN dim_date d USING (DateKey)) AS report_month,
    0.05      AS materiality_pct,   -- a budget variance matters from 5% of budget ...
    100000.0  AS materiality_abs,   -- ... and 100,000 PLN
    2.5       AS anomaly_z,         -- unusual month: outside mean +/- 2.5 standard deviations of the previous 12 months
    50000.0   AS anomaly_abs,       -- ... and at least 50,000 PLN away from that mean
    5.0       AS dso_days_change;   -- DSO movement worth a comment (days)

-- Monthly actuals and budget per company and account (management sign: income positive, cost positive).
CREATE OR REPLACE TABLE insight_monthly AS
SELECT c.CompanyCode, c.CompanyName, d.Year, d.YearMonthNumber AS ym, a.AccountCode, a.AccountName, a.PLLine, a.Statement,
       sum(f.Amount) AS amount
FROM fact_gl f
JOIN dim_company c USING (CompanyKey)
JOIN dim_account a USING (AccountKey)
JOIN dim_date d    USING (DateKey)
GROUP BY ALL;

CREATE OR REPLACE TABLE insight_budget_monthly AS
SELECT c.CompanyCode, d.Year, d.YearMonthNumber AS ym, a.AccountCode, a.AccountName, a.PLLine, sum(f.Amount) AS amount
FROM fact_budget f
JOIN dim_company c USING (CompanyKey)
JOIN dim_account a USING (AccountKey)
JOIN dim_date d    ON d.DateKey = f.MonthKey
GROUP BY ALL;

-- Year-to-date P&L summary (actual vs budget), per company and for the group.
CREATE OR REPLACE TABLE insight_ytd AS
WITH s AS (SELECT report_month, report_month // 100 AS report_year FROM insight_settings),
act AS (
    SELECT coalesce(CompanyCode, 'ALL') AS CompanyCode,
           -sum(CASE WHEN PLLine = 'Revenue' THEN amount ELSE 0 END)                                          AS revenue,
           -sum(CASE WHEN PLLine IN ('Revenue', 'Cost of sales', 'Operating expenses') THEN amount ELSE 0 END) AS ebitda,
           -sum(CASE WHEN Statement = 'P&L' THEN amount ELSE 0 END)                                           AS net_profit,
           -sum(CASE WHEN PLLine = 'Revenue' AND ym = s.report_month THEN amount ELSE 0 END)                   AS revenue_month,
           -sum(CASE WHEN PLLine IN ('Revenue', 'Cost of sales', 'Operating expenses') AND ym = s.report_month
                     THEN amount ELSE 0 END)                                                                  AS ebitda_month
    FROM insight_monthly, s
    WHERE Year = s.report_year AND ym <= s.report_month
    GROUP BY GROUPING SETS ((CompanyCode), ())
),
bud AS (
    SELECT coalesce(CompanyCode, 'ALL') AS CompanyCode,
           -sum(CASE WHEN PLLine = 'Revenue' THEN amount ELSE 0 END)                                          AS revenue_budget,
           -sum(CASE WHEN PLLine IN ('Revenue', 'Cost of sales', 'Operating expenses') THEN amount ELSE 0 END) AS ebitda_budget
    FROM insight_budget_monthly, s
    WHERE Year = s.report_year AND ym <= s.report_month
    GROUP BY GROUPING SETS ((CompanyCode), ())
),
py AS (
    SELECT coalesce(CompanyCode, 'ALL') AS CompanyCode,
           -sum(CASE WHEN PLLine = 'Revenue' THEN amount ELSE 0 END)                                          AS revenue_py,
           -sum(CASE WHEN PLLine IN ('Revenue', 'Cost of sales', 'Operating expenses') THEN amount ELSE 0 END) AS ebitda_py
    FROM insight_monthly, s
    WHERE Year = s.report_year - 1 AND ym <= s.report_month - 100
    GROUP BY GROUPING SETS ((CompanyCode), ())
)
SELECT a.*, b.revenue_budget, b.ebitda_budget, p.revenue_py, p.ebitda_py,
       coalesce((SELECT max(CompanyName) FROM insight_monthly m WHERE m.CompanyCode = a.CompanyCode), 'Contoso group') AS CompanyName
FROM act a
LEFT JOIN bud b USING (CompanyCode)
LEFT JOIN py p  USING (CompanyCode);

-- Findings. priority: 1 = needs a decision, 2 = worth a look, 3 = for information.
CREATE OR REPLACE TABLE insights AS
WITH s AS (SELECT * FROM insight_settings),
g AS (SELECT * FROM insight_ytd WHERE CompanyCode = 'ALL'),

-- 1. Group headline: revenue and EBITDA year to date against budget and prior year.
headline AS (
    SELECT 3 AS priority, 'Performance' AS area, 'Group' AS scope,
           'Group EBITDA year to date: ' || pln(ebitda) || ' (' || signed_pln(ebitda - ebitda_budget) || ' vs budget, '
               || signed_pct((ebitda - ebitda_budget) / ebitda_budget) || ')' AS headline,
           'Revenue ' || pln(revenue) || ' (' || signed_pct((revenue - revenue_budget) / revenue_budget) || ' vs budget, '
               || signed_pct((revenue - revenue_py) / revenue_py) || ' vs prior year); EBITDA margin '
               || pct(ebitda / revenue) || ' against ' || pct(ebitda_budget / revenue_budget) || ' in the budget.' AS detail,
           CASE WHEN ebitda < ebitda_budget
                THEN 'Use the company and cost lines below to explain the gap before the board meeting.'
                ELSE 'No action on the headline; review the company-level items below.' END AS action,
           ebitda AS value,
           'fact_gl, P&L lines Revenue + Cost of sales + Operating expenses, all companies, year to date' AS source
    FROM g
),

-- 2. Companies whose EBITDA year to date misses or beats the budget by a material amount.
companies AS (
    SELECT CASE WHEN ebitda < ebitda_budget THEN 1 ELSE 3 END,
           'Performance', CompanyCode,
           CompanyName || ': EBITDA ' || signed_pln(ebitda - ebitda_budget) || ' against budget year to date ('
               || signed_pct((ebitda - ebitda_budget) / ebitda_budget) || ')',
           'EBITDA ' || pln(ebitda) || ' vs budget ' || pln(ebitda_budget) || '; revenue '
               || signed_pct((revenue - revenue_budget) / revenue_budget) || ' vs budget; EBITDA margin '
               || pct(ebitda / revenue) || ' (budget ' || pct(ebitda_budget / revenue_budget) || ').',
           CASE WHEN ebitda < ebitda_budget AND (revenue - revenue_budget) / revenue_budget <= -s.materiality_pct
                THEN 'Revenue is behind plan: review pipeline and pricing with the sales lead.'
                WHEN ebitda < ebitda_budget
                THEN 'Revenue is close to plan, so the gap comes from margin or costs: compare gross margin and cost lines with the budget.'
                ELSE 'Ahead of plan: check whether the result is repeatable before raising the forecast.' END,
           ebitda,
           'fact_gl vs fact_budget, company ' || CompanyCode || ', year to date'
    FROM insight_ytd, s
    WHERE CompanyCode <> 'ALL'
      AND abs(ebitda - ebitda_budget) >= s.materiality_abs
      AND abs(ebitda - ebitda_budget) >= s.materiality_pct * abs(ebitda_budget)
),

-- 3. Cost accounts over budget year to date (largest three that are material).
cost_lines AS (
    SELECT a.CompanyCode, a.AccountCode, a.AccountName, a.actual, b.budget, a.actual - b.budget AS over
    FROM (SELECT CompanyCode, AccountCode, AccountName, sum(amount) AS actual
          FROM insight_monthly, s
          WHERE Year = s.report_month // 100 AND ym <= s.report_month AND PLLine IN ('Cost of sales', 'Operating expenses')
          GROUP BY ALL) a
    JOIN (SELECT CompanyCode, AccountCode, sum(amount) AS budget
          FROM insight_budget_monthly, s
          WHERE Year = s.report_month // 100 AND ym <= s.report_month
          GROUP BY ALL) b USING (CompanyCode, AccountCode)
),
costs AS (
    SELECT 2, 'Costs', CompanyCode,
           AccountCode || ' ' || AccountName || ' (' || CompanyCode || '): ' || signed_pln(over) || ' over budget year to date',
           'Actual ' || pln(actual) || ' vs budget ' || pln(budget) || ' (' || signed_pct(over / budget) || ').',
           'Ask the budget owner whether this is timing, price or volume, and update the forecast if it will continue.',
           over,
           'fact_gl vs fact_budget, account ' || AccountCode || ', company ' || CompanyCode || ', year to date'
    FROM (SELECT *, row_number() OVER (ORDER BY over DESC, CompanyCode, AccountCode) AS rn
          FROM cost_lines, s
          WHERE over >= s.materiality_abs AND over >= s.materiality_pct * budget)
    WHERE rn <= 3
),

-- 4. Unusual month: an account far from its own last 12 months (the kind of item a reviewer should open first).
hist AS (
    SELECT m.*,
           avg(amount)         OVER w AS mean_12m,
           stddev_samp(amount) OVER w AS sd_12m,
           count(*)            OVER w AS n_12m
    FROM insight_monthly m
    WHERE Statement = 'P&L'
    WINDOW w AS (PARTITION BY CompanyCode, AccountCode ORDER BY ym ROWS BETWEEN 12 PRECEDING AND 1 PRECEDING)
),
unusual AS (
    SELECT h.*, (h.amount - h.mean_12m) / h.sd_12m AS z
    FROM hist h, s
    WHERE h.ym = s.report_month AND h.n_12m = 12 AND h.sd_12m > 0
      AND abs(h.amount - h.mean_12m) >= s.anomaly_abs
      AND abs((h.amount - h.mean_12m) / h.sd_12m) >= s.anomaly_z
),
anomalies AS (
    SELECT 2, 'Unusual month', u.CompanyCode,
           u.AccountCode || ' ' || u.AccountName || ' (' || u.CompanyCode || '): '
               || CASE WHEN u.PLLine = 'Revenue' THEN pln(-u.amount) ELSE pln(u.amount) END
               || ' this month, ' || signed_pln(CASE WHEN u.PLLine = 'Revenue' THEN -(u.amount - u.mean_12m) ELSE u.amount - u.mean_12m END)
               || ' against the 12-month average',
           'Average of the previous 12 months: ' || CASE WHEN u.PLLine = 'Revenue' THEN pln(-u.mean_12m) ELSE pln(u.mean_12m) END
               || '; ' || format('{:.1f}', abs(round(u.z, 1))) || ' standard deviations away.'
               || CASE WHEN EXISTS (SELECT 1 FROM unusual r WHERE r.CompanyCode = u.CompanyCode AND r.PLLine = 'Revenue'
                                    AND r.AccountCode <> u.AccountCode AND sign(r.amount - r.mean_12m) = sign(u.amount - u.mean_12m) * -1
                                    AND u.PLLine = 'Cost of sales')
                       THEN ' Revenue of the same company is also unusually high, so this looks volume-driven.' ELSE '' END,
           CASE WHEN u.PLLine = 'Revenue' THEN 'Confirm the revenue is complete and correctly dated (cut-off) before reporting it.'
                WHEN u.PLLine = 'Cost of sales' THEN 'Check that gross margin held; open the largest documents of the month.'
                ELSE 'Open the largest documents of the month and confirm the period and cost centre.' END,
           u.amount - u.mean_12m,
           'fact_gl, account ' || u.AccountCode || ', company ' || u.CompanyCode || ', month ' || u.ym || ' vs previous 12 months'
    FROM unusual u
),

-- 5. Cash and collection: closing cash and days sales outstanding (12 months) vs a year earlier.
balances AS (
    SELECT coalesce(CompanyCode, 'ALL') AS CompanyCode,
           sum(CASE WHEN AccountCode = '130' AND ym <= s.report_month THEN amount ELSE 0 END)         AS cash,
           sum(CASE WHEN AccountCode = '130' AND ym <= s.report_month - 100 THEN amount ELSE 0 END)   AS cash_py,
           sum(CASE WHEN AccountCode = '201' AND ym <= s.report_month THEN amount ELSE 0 END)         AS receivables,
           sum(CASE WHEN AccountCode = '201' AND ym <= s.report_month - 100 THEN amount ELSE 0 END)   AS receivables_py,
           -sum(CASE WHEN PLLine = 'Revenue' AND ym > s.report_month - 100 AND ym <= s.report_month THEN amount ELSE 0 END)
                                                                                                       AS revenue_12m,
           -sum(CASE WHEN PLLine = 'Revenue' AND ym > s.report_month - 200 AND ym <= s.report_month - 100 THEN amount ELSE 0 END)
                                                                                                       AS revenue_12m_py
    FROM insight_monthly, s
    GROUP BY GROUPING SETS ((CompanyCode), ())
),
dso AS (
    SELECT *, receivables * 365 / nullif(revenue_12m, 0) AS dso, receivables_py * 365 / nullif(revenue_12m_py, 0) AS dso_py
    FROM balances
),
cash AS (
    SELECT 3, 'Cash', 'Group',
           'Group cash at month end: ' || pln(cash) || ' (' || signed_pln(cash - cash_py) || ' vs a year earlier)',
           'Trade receivables ' || pln(receivables) || '; days sales outstanding ' || format('{:.0f}', round(dso, 0))
               || ' days (a year earlier ' || format('{:.0f}', round(dso_py, 0)) || ').',
           CASE WHEN dso - dso_py >= (SELECT dso_days_change FROM insight_settings)
                THEN 'Cash is fine, but customers pay slower than a year ago: see the collection items.'
                ELSE 'No action needed on cash.' END,
           cash,
           'fact_gl, account 130 (cash) and 201 (receivables), balances at month end'
    FROM dso WHERE CompanyCode = 'ALL'
),
collection AS (
    SELECT CASE WHEN dso - dso_py >= 2 * s.dso_days_change THEN 1 ELSE 2 END, 'Cash', d.CompanyCode,
           (SELECT max(CompanyName) FROM insight_monthly m WHERE m.CompanyCode = d.CompanyCode)
               || ': customers pay ' || format('{:.0f}', round(dso - dso_py, 0)) || ' days slower than a year ago',
           'Days sales outstanding ' || format('{:.0f}', round(dso, 0)) || ' vs ' || format('{:.0f}', round(dso_py, 0))
               || ' a year earlier; receivables ' || pln(receivables) || ' (' || signed_pln(receivables - receivables_py) || ').',
           'Review the overdue list with the sales team and agree who calls the largest customers this week.',
           dso - dso_py,
           'fact_gl, account 201 at month end x 365 / revenue of the last 12 months, company ' || d.CompanyCode
    FROM dso d, s
    WHERE d.CompanyCode <> 'ALL' AND dso - dso_py >= s.dso_days_change
),
all_rows AS (
    SELECT * FROM headline
    UNION ALL SELECT * FROM companies
    UNION ALL SELECT * FROM costs
    UNION ALL SELECT * FROM anomalies
    UNION ALL SELECT * FROM cash
    UNION ALL SELECT * FROM collection
)
SELECT row_number() OVER (ORDER BY priority, area, scope, headline)::INTEGER AS insight_id,
       (SELECT report_month FROM insight_settings) AS report_month,
       priority, area, scope, headline, detail, action, round(value, 2)::DECIMAL(18, 2) AS value, source
FROM all_rows;

-- The same findings as a short Markdown report (one row per line).
CREATE OR REPLACE TABLE insights_report AS
WITH s AS (SELECT *, strftime(make_date(report_month // 100, report_month % 100, 1), '%B %Y') AS month_name FROM insight_settings),
lines AS (
    SELECT 1 AS section, 0 AS n, '# Monthly insights: Contoso group, ' || month_name AS line FROM s
    UNION ALL SELECT 1, 1, '' FROM s
    UNION ALL SELECT 1, 2, '_Generated automatically by `sql/50_insights.sql` from the tested warehouse on every build. '
        || 'Synthetic data. Rules: a budget variance is reported from ' || pct(materiality_pct) || ' and '
        || pln(materiality_abs) || '; an unusual month is ' || format('{:.1f}', anomaly_z)
        || ' standard deviations and ' || pln(anomaly_abs) || ' away from its last 12 months._' FROM s
    UNION ALL SELECT 1, 3, '' FROM s
    UNION ALL SELECT 2, 0, '## In one sentence'
    UNION ALL SELECT 2, 1, ''
    UNION ALL SELECT 2, 2, headline || '. ' || detail FROM insights WHERE area = 'Performance' AND scope = 'Group'
    UNION ALL SELECT 2, 3, ''
    UNION ALL SELECT 3, 0, '## Needs attention'
    UNION ALL SELECT 3, 1, ''
    UNION ALL SELECT 3, 1 + row_number() OVER (ORDER BY priority, insight_id),
        row_number() OVER (ORDER BY priority, insight_id) || '. **' || headline || '** '
        || CASE priority WHEN 1 THEN '(decision)' ELSE '(review)' END || '  ' || chr(10)
        || '   ' || detail || '  ' || chr(10) || '   *Next step:* ' || action
    FROM insights WHERE priority <= 2
    UNION ALL SELECT 3, 1000, ''
    UNION ALL SELECT 4, 0, '## For information'
    UNION ALL SELECT 4, 1, ''
    UNION ALL SELECT 4, 1 + row_number() OVER (ORDER BY insight_id), '- ' || headline || '. ' || detail
    FROM insights WHERE priority = 3 AND NOT (area = 'Performance' AND scope = 'Group')
    UNION ALL SELECT 4, 1000, ''
    UNION ALL SELECT 5, 0, '## Where each number comes from'
    UNION ALL SELECT 5, 1, ''
    UNION ALL SELECT 5, 1 + insight_id, '- #' || insight_id || ' ' || headline || ': ' || source FROM insights
)
SELECT row_number() OVER (ORDER BY section, n)::INTEGER AS line_no, line FROM lines;

-- Export: data/insights.csv for tools and tests, the Markdown report for people.
COPY (SELECT * FROM insights ORDER BY insight_id) TO 'data/insights.csv' (HEADER, DELIMITER ',');
COPY (SELECT line FROM insights_report ORDER BY line_no)
    TO 'reports/monthly-insights.md' (FORMAT csv, HEADER false, QUOTE '', ESCAPE '', DELIMITER '\t');
