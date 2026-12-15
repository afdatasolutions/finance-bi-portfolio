-- =============================================================================
-- 10_bronze.sql  -  Bronze layer: raw source extracts (synthetic data)
-- =============================================================================
-- Simulates what a controlling team typically receives every month:
--   * extracts from the ERP system (companies, chart of accounts, cost centres,
--     projects, general ledger lines),
--   * Excel files maintained by controlling (P&L mapping, budget).
--
-- Everything is generated here from a few planning assumptions for a fictional
-- group of three companies ("Contoso"). No real company data is used.
--
-- A few typical data quality issues are included on purpose, so that the
-- silver layer has real cleaning work to do:
--   * amounts exported as text with a decimal comma ("1234,56"),
--   * dates exported as text in DD.MM.YYYY format,
--   * cost centre codes with inconsistent casing and stray spaces,
--   * some GL lines duplicated by a repeated extract,
--   * the budget in a wide layout (one column per month, positive numbers).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Simulation settings (prefix gen_). These drive the data generator only.
-- -----------------------------------------------------------------------------

CREATE OR REPLACE TABLE gen_company AS
SELECT * FROM (VALUES
    (1, 'C01', 'Contoso Manufacturing Sp. z o.o.', 'Manufacturing', 1800000, 14, 0.06, 45, 30, 4000000, 1200000, 60000, 9000),
    (2, 'C02', 'Contoso Services Sp. z o.o.',      'Services',       950000, 10, 0.12, 30, 21,  400000,  500000,  8000, 1500),
    (3, 'C03', 'Contoso Distribution Sp. z o.o.',  'Distribution',  1250000, 18, 0.04, 60, 45,  900000, 1000000, 15000, 6000)
) t(company_no, company_code, company_name, segment, base_revenue, invoices_per_month,
    annual_growth, customer_terms_days, supplier_terms_days, opening_fixed_assets,
    opening_cash, monthly_depreciation, monthly_interest);

CREATE OR REPLACE TABLE gen_month AS
SELECT
    m::DATE                          AS month_start,
    last_day(m::DATE)                AS month_end,
    year(m)                          AS yr,
    month(m)                         AS mo,
    (year(m) - 2024) * 12 + month(m) AS month_index          -- 1 .. 24
FROM range(TIMESTAMP '2024-01-01', TIMESTAMP '2026-01-01', INTERVAL 1 MONTH) t(m);

CREATE OR REPLACE TABLE gen_seasonality AS
SELECT segment, unnest(range(1, 13)) AS mo, unnest(factors) AS factor
FROM (VALUES
    ('Manufacturing', [0.92, 0.95, 1.03, 1.04, 1.06, 1.05, 1.00, 0.88, 1.04, 1.07, 1.03, 0.93]),
    ('Services',      [0.95, 1.00, 1.04, 1.03, 1.05, 1.02, 0.86, 0.82, 1.04, 1.08, 1.07, 1.04]),
    ('Distribution',  [0.85, 0.88, 0.95, 0.98, 1.00, 0.97, 0.94, 0.95, 1.00, 1.06, 1.15, 1.27])
) t(segment, factors);

-- Which revenue account an invoice goes to (share ranges of a random draw).
CREATE OR REPLACE TABLE gen_revenue_mix AS
SELECT * FROM (VALUES
    ('C01', '700', 0.00, 0.85),
    ('C01', '702', 0.85, 1.00),
    ('C02', '701', 0.00, 1.00),
    ('C03', '702', 0.00, 1.00)
) t(company_code, account_code, share_from, share_to);

-- Cost of sales as a share of revenue. AP = purchase invoice, PAYROLL = wages.
CREATE OR REPLACE TABLE gen_cost_of_sales AS
SELECT * FROM (VALUES
    ('C01', '500', 0.42, 'AP'),
    ('C01', '501', 0.16, 'PAYROLL'),
    ('C01', '502', 0.05, 'AP'),
    ('C02', '501', 0.38, 'PAYROLL'),
    ('C02', '502', 0.22, 'AP'),
    ('C03', '503', 0.71, 'AP')
) t(company_code, account_code, ratio_of_revenue, settled_via);

CREATE OR REPLACE TABLE gen_cost_center AS
SELECT * FROM (VALUES
    (1, 'ADM', 'Administration'),
    (2, 'SAL', 'Sales'),
    (3, 'OPS', 'Operations'),
    (4, 'IT',  'IT'),
    (5, 'FIN', 'Finance')
) t(cost_center_no, cost_center_code, cost_center_name);

-- Monthly operating costs before inflation and noise.
CREATE OR REPLACE TABLE gen_operating_cost AS
SELECT * FROM (VALUES
    ('C01', '520', 'ADM', 85000, 'PAYROLL', 0.02),
    ('C01', '520', 'SAL', 60000, 'PAYROLL', 0.03),
    ('C01', '520', 'FIN', 45000, 'PAYROLL', 0.02),
    ('C01', '521', 'ADM', 38000, 'AP',      0.05),
    ('C01', '522', 'IT',  22000, 'AP',      0.15),
    ('C01', '523', 'SAL',  9000, 'AP',      0.40),
    ('C01', '524', 'SAL', 15000, 'AP',      0.45),
    ('C01', '525', 'FIN', 12000, 'AP',      0.35),
    ('C02', '520', 'ADM', 55000, 'PAYROLL', 0.02),
    ('C02', '520', 'SAL', 40000, 'PAYROLL', 0.03),
    ('C02', '520', 'FIN', 30000, 'PAYROLL', 0.02),
    ('C02', '521', 'ADM', 24000, 'AP',      0.05),
    ('C02', '522', 'IT',  18000, 'AP',      0.15),
    ('C02', '523', 'SAL', 12000, 'AP',      0.40),
    ('C02', '524', 'SAL',  8000, 'AP',      0.45),
    ('C02', '525', 'FIN',  9000, 'AP',      0.35),
    ('C03', '520', 'ADM', 60000, 'PAYROLL', 0.02),
    ('C03', '520', 'SAL', 70000, 'PAYROLL', 0.03),
    ('C03', '520', 'FIN', 35000, 'PAYROLL', 0.02),
    ('C03', '521', 'ADM', 52000, 'AP',      0.05),
    ('C03', '522', 'IT',  20000, 'AP',      0.15),
    ('C03', '523', 'SAL', 14000, 'AP',      0.40),
    ('C03', '524', 'SAL', 25000, 'AP',      0.45),
    ('C03', '525', 'FIN', 10000, 'AP',      0.35)
) t(company_code, account_code, cost_center_code, monthly_amount, settled_via, volatility);

-- Customer projects of the services company. Customer names are Microsoft's
-- fictitious sample companies.
CREATE OR REPLACE TABLE gen_project AS
SELECT * FROM (VALUES
    ('P-2401', 'Warehouse automation',       'Fabrikam',             DATE '2024-01-01', DATE '2024-09-30'),
    ('P-2402', 'Reporting platform',         'Northwind Traders',    DATE '2024-02-01', DATE '2024-12-31'),
    ('P-2403', 'Maintenance 2024',           'Tailspin Toys',        DATE '2024-01-01', DATE '2024-12-31'),
    ('P-2404', 'Data migration',             'Woodgrove Bank',       DATE '2024-04-01', DATE '2025-03-31'),
    ('P-2405', 'Production line install',    'Adventure Works',      DATE '2024-06-01', DATE '2024-11-30'),
    ('P-2406', 'Support contract',           'Litware',              DATE '2024-09-01', DATE '2025-08-31'),
    ('P-2501', 'Store rollout',              'Wide World Importers', DATE '2025-01-01', DATE '2025-10-31'),
    ('P-2502', 'Process review',             'Coho Winery',          DATE '2025-02-01', DATE '2025-06-30'),
    ('P-2503', 'Lift installation',          'Alpine Ski House',     DATE '2025-03-01', DATE '2025-12-31'),
    ('P-2504', 'Maintenance 2025',           'Lucerne Publishing',   DATE '2025-01-01', DATE '2025-12-31'),
    ('P-2505', 'Systems integration',        'Proseware',            DATE '2025-06-01', DATE '2026-03-31'),
    ('P-2506', 'Office modernisation',       'Wingtip Toys',         DATE '2025-09-01', DATE '2026-06-30')
) t(project_code, project_name, customer, start_date, end_date);

-- Budget is set once a year and is not perfect: factor vs. the trend actually achieved.
CREATE OR REPLACE TABLE gen_budget_bias AS
SELECT * FROM (VALUES
    ('C01', 2024, 1.02), ('C01', 2025, 1.06),
    ('C02', 2024, 0.97), ('C02', 2025, 0.95),
    ('C03', 2024, 1.00), ('C03', 2025, 1.04)
) t(company_code, yr, revenue_factor);

-- -----------------------------------------------------------------------------
-- 2. Business events
-- -----------------------------------------------------------------------------

-- Sales invoices: monthly revenue (seasonality, growth, noise) split into invoices.
CREATE OR REPLACE TABLE gen_sales_invoice AS
WITH month_target AS (
    SELECT
        c.company_no, c.company_code, c.customer_terms_days,
        m.month_start, m.month_end, m.month_index,
        c.base_revenue * s.factor
            * (1 + c.annual_growth * (m.month_index - 1) / 12.0)
            * noise(c.company_no, m.month_index, 0, 1, 0.06)                       AS revenue,
        c.invoices_per_month + floor(rnd(c.company_no, m.month_index, 0, 2) * 5)::INT - 2 AS invoice_count
    FROM gen_company c
    CROSS JOIN gen_month m
    JOIN gen_seasonality s ON s.segment = c.segment AND s.mo = m.mo
),
invoice AS (
    SELECT t.*, unnest(range(1, t.invoice_count + 1)) AS seq
    FROM month_target t
),
drawn AS (
    SELECT
        i.*,
        0.3 + rnd(i.company_no, i.month_index, i.seq, 3)  AS weight,
        rnd(i.company_no, i.month_index, i.seq, 4)        AS r_account,
        rnd(i.company_no, i.month_index, i.seq, 5)        AS r_day,
        rnd(i.company_no, i.month_index, i.seq, 6)        AS r_project,
        noise(i.company_no, i.month_index, i.seq, 7, 0.6) AS payment_delay_factor
    FROM invoice i
),
active_project AS (
    SELECT
        m.month_start,
        p.project_code,
        row_number() OVER (PARTITION BY m.month_start ORDER BY p.project_code) AS idx,
        count(*)     OVER (PARTITION BY m.month_start)                         AS n_active
    FROM gen_month m
    JOIN gen_project p ON p.start_date <= m.month_end AND p.end_date >= m.month_start
)
SELECT
    d.company_no,
    d.company_code,
    d.month_start,
    d.month_index,
    d.seq,
    (d.month_start + floor(d.r_day * day(d.month_end))::INT)::DATE                       AS invoice_date,
    round(d.revenue * d.weight / sum(d.weight) OVER (PARTITION BY d.company_code, d.month_start), 2) AS amount,
    mix.account_code                                                                     AS revenue_account,
    ap.project_code,
    (d.month_start + floor(d.r_day * day(d.month_end))::INT
        + round(d.customer_terms_days * d.payment_delay_factor)::INT)::DATE              AS payment_date
FROM drawn d
JOIN gen_revenue_mix mix
  ON mix.company_code = d.company_code
 AND d.r_account >= mix.share_from AND d.r_account < mix.share_to
LEFT JOIN active_project ap
  ON d.company_code = 'C02'
 AND ap.month_start = d.month_start
 AND ap.idx = floor(d.r_project * ap.n_active)::INT + 1;

-- Purchase invoices linked to sales (materials, subcontractors, goods for resale).
CREATE OR REPLACE TABLE gen_purchase_invoice AS
SELECT
    si.company_code,
    si.month_start,
    cs.account_code,
    si.project_code,
    greatest(si.month_start, si.invoice_date - floor(rnd(si.company_no, si.month_index, si.seq, cs.account_code::INT) * 6)::INT)::DATE AS invoice_date,
    round(si.amount * cs.ratio_of_revenue * noise(si.company_no, si.month_index, si.seq, cs.account_code::INT + 10, 0.08), 2) AS amount,
    c.supplier_terms_days,
    noise(si.company_no, si.month_index, si.seq, cs.account_code::INT + 20, 0.5) AS payment_delay_factor,
    si.seq
FROM gen_sales_invoice si
JOIN gen_cost_of_sales cs ON cs.company_code = si.company_code AND cs.settled_via = 'AP'
JOIN gen_company c        ON c.company_code  = si.company_code;

-- Direct labour, booked monthly per company (and per project for services).
CREATE OR REPLACE TABLE gen_direct_labour AS
SELECT
    r.company_code,
    r.month_start,
    r.month_end,
    cs.account_code,
    r.project_code,
    round(r.revenue * cs.ratio_of_revenue
          * noise(r.company_no, r.month_index, coalesce(replace(r.project_code, 'P-', '')::INT, 0), 501, 0.06), 2) AS amount
FROM (
    SELECT si.company_no, si.company_code, si.month_start, m.month_end, si.month_index, si.project_code,
           sum(si.amount) AS revenue
    FROM gen_sales_invoice si
    JOIN gen_month m ON m.month_start = si.month_start
    GROUP BY ALL
) r
JOIN gen_cost_of_sales cs ON cs.company_code = r.company_code AND cs.settled_via = 'PAYROLL';

-- Operating costs per company, month, account and cost centre.
CREATE OR REPLACE TABLE gen_operating_cost_month AS
SELECT
    o.company_code,
    m.month_start,
    m.month_end,
    m.month_index,
    o.account_code,
    o.cost_center_code,
    o.settled_via,
    round(o.monthly_amount
          * (1 + 0.04 * (m.month_index - 1) / 12.0)
          * noise(c.company_no, m.month_index, o.account_code::INT, cc.cost_center_no, o.volatility), 2) AS amount,
    CASE WHEN o.settled_via = 'PAYROLL' THEN m.month_end
         ELSE (m.month_start + floor(rnd(c.company_no, m.month_index, o.account_code::INT, cc.cost_center_no + 50) * 25)::INT)::DATE
    END AS invoice_date,
    c.supplier_terms_days,
    noise(c.company_no, m.month_index, o.account_code::INT, cc.cost_center_no + 60, 0.5) AS payment_delay_factor
FROM gen_operating_cost o
JOIN gen_company c      ON c.company_code = o.company_code
JOIN gen_cost_center cc ON cc.cost_center_code = o.cost_center_code
CROSS JOIN gen_month m;

-- -----------------------------------------------------------------------------
-- 3. Double-entry postings: every document has one debit and one credit line.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TABLE gen_posting (
    company_code     VARCHAR,
    doc_type         VARCHAR,   -- OB opening, SI sales, PI purchase, PR payroll, GJ general journal, BK bank
    doc_date         DATE,
    sort_key         VARCHAR,
    description      VARCHAR,
    debit_account    VARCHAR,
    debit_cc         VARCHAR,
    debit_project    VARCHAR,
    credit_account   VARCHAR,
    credit_cc        VARCHAR,
    credit_project   VARCHAR,
    amount           DECIMAL(18, 2)
);

-- Opening balance on 1 January 2024.
INSERT INTO gen_posting
SELECT company_code, 'OB', DATE '2024-01-01', '1', 'Opening balance - fixed assets',
       '010', NULL, NULL, '801', NULL, NULL, opening_fixed_assets
FROM gen_company
UNION ALL
SELECT company_code, 'OB', DATE '2024-01-01', '2', 'Opening balance - cash',
       '130', NULL, NULL, '801', NULL, NULL, opening_cash
FROM gen_company;

-- Sales invoices: Dr receivables / Cr revenue.
INSERT INTO gen_posting
SELECT company_code, 'SI', invoice_date, lpad(seq::VARCHAR, 3, '0'), 'Sales invoice',
       '201', NULL, NULL, revenue_account, 'SAL', project_code, amount
FROM gen_sales_invoice;

-- Customer payments (only those received by the end of 2025): Dr bank / Cr receivables.
INSERT INTO gen_posting
SELECT company_code, 'BK', payment_date, 'A' || lpad(seq::VARCHAR, 3, '0'), 'Customer payment',
       '130', NULL, NULL, '201', NULL, NULL, amount
FROM gen_sales_invoice
WHERE payment_date <= DATE '2025-12-31';

-- Purchase invoices for cost of sales: Dr cost / Cr payables.
INSERT INTO gen_posting
SELECT company_code, 'PI', invoice_date, account_code || lpad(seq::VARCHAR, 3, '0'), 'Purchase invoice',
       account_code, 'OPS', project_code, '202', NULL, NULL, amount
FROM gen_purchase_invoice;

-- Purchase invoices for operating costs: Dr cost / Cr payables.
INSERT INTO gen_posting
SELECT company_code, 'PI', invoice_date, account_code || cost_center_code, 'Purchase invoice',
       account_code, cost_center_code, NULL, '202', NULL, NULL, amount
FROM gen_operating_cost_month
WHERE settled_via = 'AP';

-- Supplier payments: Dr payables / Cr bank.
INSERT INTO gen_posting
SELECT company_code, 'BK', pay_date, 'B' || sort_key, 'Supplier payment',
       '202', NULL, NULL, '130', NULL, NULL, amount
FROM (
    SELECT company_code,
           (invoice_date + round(supplier_terms_days * payment_delay_factor)::INT)::DATE AS pay_date,
           account_code || lpad(seq::VARCHAR, 3, '0') AS sort_key,
           amount
    FROM gen_purchase_invoice
    UNION ALL
    SELECT company_code,
           (invoice_date + round(supplier_terms_days * payment_delay_factor)::INT)::DATE,
           account_code || cost_center_code,
           amount
    FROM gen_operating_cost_month
    WHERE settled_via = 'AP'
) p
WHERE pay_date <= DATE '2025-12-31';

-- Payroll (direct labour and overhead salaries): Dr cost / Cr payroll liabilities.
INSERT INTO gen_posting
SELECT company_code, 'PR', month_end, account_code || coalesce(project_code, ''), 'Payroll - direct labour',
       account_code, 'OPS', project_code, '230', NULL, NULL, amount
FROM gen_direct_labour
UNION ALL
SELECT company_code, 'PR', month_end, account_code || cost_center_code, 'Payroll - salaries',
       account_code, cost_center_code, NULL, '230', NULL, NULL, amount
FROM gen_operating_cost_month
WHERE settled_via = 'PAYROLL';

-- Payroll paid on the 10th of the following month: Dr payroll liabilities / Cr bank.
INSERT INTO gen_posting
SELECT company_code, 'BK', (month_end + 10)::DATE, 'C', 'Payroll payment',
       '230', NULL, NULL, '130', NULL, NULL, sum(amount)
FROM (
    SELECT company_code, month_end, amount FROM gen_direct_labour
    UNION ALL
    SELECT company_code, month_end, amount FROM gen_operating_cost_month WHERE settled_via = 'PAYROLL'
) p
WHERE month_end + 10 <= DATE '2025-12-31'
GROUP BY company_code, month_end;

-- Depreciation and interest at month end.
INSERT INTO gen_posting
SELECT c.company_code, 'GJ', m.month_end, 'D', 'Depreciation',
       '400', 'ADM', NULL, '070', NULL, NULL, c.monthly_depreciation
FROM gen_company c CROSS JOIN gen_month m
UNION ALL
SELECT c.company_code, 'BK', m.month_end, 'D', 'Loan interest',
       '751', 'FIN', NULL, '130', NULL, NULL, c.monthly_interest
FROM gen_company c CROSS JOIN gen_month m;

-- Corporate income tax advance: 19% of the month's profit before tax, if positive.
INSERT INTO gen_posting
SELECT company_code, 'BK', last_day(doc_date), 'T', 'Corporate income tax advance',
       '870', 'FIN', NULL, '130', NULL, NULL, round(0.19 * profit_before_tax, 2)
FROM (
    SELECT company_code,
           date_trunc('month', doc_date)::DATE AS doc_date,
           sum(CASE WHEN credit_account LIKE '7%' THEN amount ELSE 0 END)
         - sum(CASE WHEN debit_account  IN ('400', '500', '501', '502', '503', '520', '521',
                                            '522', '523', '524', '525', '751') THEN amount ELSE 0 END) AS profit_before_tax
    FROM gen_posting
    GROUP BY ALL
) p
WHERE profit_before_tax > 0;

-- Number documents per company, type and year in date order.
CREATE OR REPLACE TABLE gen_document AS
SELECT
    company_code || '/' || doc_type || '/' || year(doc_date) || '/'
        || lpad(row_number() OVER (PARTITION BY company_code, doc_type, year(doc_date)
                                   ORDER BY doc_date, sort_key, description, amount,
                                            debit_account, credit_account, debit_cc)::VARCHAR, 5, '0') AS document_no,
    *
FROM gen_posting;

-- -----------------------------------------------------------------------------
-- 4. Bronze tables: the extracts exactly as the source systems deliver them.
-- -----------------------------------------------------------------------------

CREATE OR REPLACE TABLE bronze_erp_company AS
SELECT company_code, company_name, segment FROM gen_company;

CREATE OR REPLACE TABLE bronze_erp_account AS
SELECT * FROM (VALUES
    ('010', 'Fixed assets - gross',        'B'),
    ('070', 'Accumulated depreciation',    'B'),
    ('130', 'Bank account',                'B'),
    ('201', 'Trade receivables',           'B'),
    ('202', 'Trade payables',              'B'),
    ('230', 'Payroll liabilities',         'B'),
    ('801', 'Equity',                      'B'),
    ('400', 'Depreciation',                'P'),
    ('500', 'Materials used',              'P'),
    ('501', 'Direct labour',               'P'),
    ('502', 'Subcontractors',              'P'),
    ('503', 'Cost of goods sold',          'P'),
    ('520', 'Salaries - overhead',         'P'),
    ('521', 'Rent and utilities',          'P'),
    ('522', 'IT and software',             'P'),
    ('523', 'Travel',                      'P'),
    ('524', 'Marketing',                   'P'),
    ('525', 'Professional services',       'P'),
    ('700', 'Revenue - products',          'P'),
    ('701', 'Revenue - services',          'P'),
    ('702', 'Revenue - goods for resale',  'P'),
    ('751', 'Interest expense',            'P'),
    ('870', 'Corporate income tax',        'P')
) t(account_code, account_name, account_type);

-- Controlling's own P&L mapping, kept in Excel (note the stray spaces).
CREATE OR REPLACE TABLE bronze_excel_pl_mapping AS
SELECT * FROM (VALUES
    ('700',  'Revenue',            1),
    ('701 ', 'Revenue',            1),
    ('702',  'Revenue',            1),
    ('500',  'Cost of sales',      2),
    ('501',  'Cost of sales',      2),
    ('502',  'Cost of sales',      2),
    ('503 ', 'Cost of sales',      2),
    ('520',  'Operating expenses', 3),
    ('521',  'Operating expenses', 3),
    ('522',  'Operating expenses', 3),
    ('523',  'Operating expenses', 3),
    ('524',  'Operating expenses', 3),
    ('525',  'Operating expenses', 3),
    ('400',  'Depreciation',       4),
    ('751',  'Financial result',   5),
    ('870',  'Income tax',         6)
) t(account_code, pl_line, pl_line_order);

CREATE OR REPLACE TABLE bronze_erp_cost_center AS
SELECT cost_center_code, cost_center_name FROM gen_cost_center;

-- Project master with the contract value. Completed projects were invoiced
-- (almost) in full, open ones only in proportion to the time elapsed.
CREATE OR REPLACE TABLE bronze_erp_project AS
WITH invoiced AS (
    SELECT project_code, sum(amount) AS invoiced
    FROM gen_sales_invoice
    WHERE project_code IS NOT NULL
    GROUP BY project_code
)
SELECT
    p.project_code,
    p.project_name,
    p.customer,
    strftime(p.start_date, '%d.%m.%Y') AS start_date,
    strftime(p.end_date,   '%d.%m.%Y') AS end_date,
    replace(round(
        i.invoiced
        / least(1.0, (date_diff('month', p.start_date, DATE '2025-12-31') + 1)
                     / (date_diff('month', p.start_date, p.end_date) + 1))
        * (1.0 + 0.04 * rnd(replace(p.project_code, 'P-', '')::INT, 1, 1, 1)),
        2)::VARCHAR, '.', ',') AS contract_value
FROM gen_project p
JOIN invoiced i USING (project_code);

-- General ledger extract: text columns, Polish number and date formats,
-- some messy cost centre codes and a few duplicated rows.
CREATE OR REPLACE TABLE bronze_erp_gl_line AS
WITH lines AS (
    SELECT document_no, 1 AS line_no, company_code, doc_date, description,
           debit_account AS account_code, debit_cc AS cost_center_code, debit_project AS project_code,
           amount AS debit, 0::DECIMAL(18, 2) AS credit
    FROM gen_document
    UNION ALL
    SELECT document_no, 2, company_code, doc_date, description,
           credit_account, credit_cc, credit_project,
           0::DECIMAL(18, 2), amount
    FROM gen_document
),
formatted AS (
    SELECT
        document_no,
        line_no::VARCHAR                             AS line_no,
        company_code,
        strftime(doc_date, '%d.%m.%Y')               AS posting_date,
        account_code,
        CASE
            WHEN cost_center_code IS NULL THEN NULL
            WHEN rnd(hash_no, line_no, 1, 900) < 0.04 THEN lower(cost_center_code)
            WHEN rnd(hash_no, line_no, 1, 901) < 0.03 THEN ' ' || cost_center_code || ' '
            ELSE cost_center_code
        END                                          AS cost_center_code,
        project_code,
        replace(debit::VARCHAR,  '.', ',')           AS debit,
        replace(credit::VARCHAR, '.', ',')           AS credit,
        description,
        hash_no
    FROM (
        SELECT l.*, row_number() OVER (ORDER BY document_no, line_no) AS hash_no
        FROM lines l
    )
)
SELECT * EXCLUDE (hash_no) FROM formatted
UNION ALL
-- A repeated extract duplicated some rows.
SELECT * EXCLUDE (hash_no)
FROM formatted
WHERE rnd(hash_no, 2, 2, 902) < 0.004;

-- Budget from Excel: one row per company/year/account/cost centre, one column
-- per month, all values entered as positive numbers rounded to whole PLN.
CREATE OR REPLACE TABLE gen_budget_line AS
WITH revenue AS (
    SELECT
        c.company_code, m.yr, m.mo, mix.account_code, 'SAL' AS cost_center_code,
        c.base_revenue * s.factor
            * (1 + c.annual_growth * (m.month_index - 1) / 12.0)
            * b.revenue_factor
            * (mix.share_to - mix.share_from) AS amount
    FROM gen_company c
    CROSS JOIN gen_month m
    JOIN gen_seasonality s ON s.segment = c.segment AND s.mo = m.mo
    JOIN gen_budget_bias b ON b.company_code = c.company_code AND b.yr = m.yr
    JOIN gen_revenue_mix mix ON mix.company_code = c.company_code
),
revenue_total AS (
    SELECT company_code, yr, mo, sum(amount) AS revenue FROM revenue GROUP BY ALL
),
cost_of_sales AS (
    SELECT r.company_code, r.yr, r.mo, cs.account_code, 'OPS' AS cost_center_code,
           r.revenue * cs.ratio_of_revenue * 0.99 AS amount
    FROM revenue_total r
    JOIN gen_cost_of_sales cs ON cs.company_code = r.company_code
),
operating AS (
    SELECT o.company_code, m.yr, m.mo, o.account_code, o.cost_center_code,
           o.monthly_amount * (1 + 0.035 * (m.month_index - 1) / 12.0) AS amount
    FROM gen_operating_cost o CROSS JOIN gen_month m
),
fixed AS (
    SELECT c.company_code, m.yr, m.mo, '400' AS account_code, 'ADM' AS cost_center_code, c.monthly_depreciation AS amount
    FROM gen_company c CROSS JOIN gen_month m
    UNION ALL
    SELECT c.company_code, m.yr, m.mo, '751', 'FIN', c.monthly_interest
    FROM gen_company c CROSS JOIN gen_month m
),
costs AS (
    SELECT * FROM cost_of_sales UNION ALL SELECT * FROM operating UNION ALL SELECT * FROM fixed
),
tax AS (
    SELECT r.company_code, r.yr, r.mo, '870' AS account_code, 'FIN' AS cost_center_code,
           greatest(0, 0.19 * (r.revenue - c.costs)) AS amount
    FROM revenue_total r
    JOIN (SELECT company_code, yr, mo, sum(amount) AS costs FROM costs GROUP BY ALL) c
      USING (company_code, yr, mo)
),
all_lines AS (
    SELECT * FROM revenue UNION ALL SELECT * FROM costs UNION ALL SELECT * FROM tax
)
SELECT company_code, yr AS year, account_code, cost_center_code,
       'm' || lpad(mo::VARCHAR, 2, '0') AS month_col,
       round(amount, 0) AS amount
FROM all_lines;

CREATE OR REPLACE TABLE bronze_excel_budget AS
PIVOT gen_budget_line
ON month_col IN ('m01', 'm02', 'm03', 'm04', 'm05', 'm06', 'm07', 'm08', 'm09', 'm10', 'm11', 'm12')
USING sum(amount)
GROUP BY company_code, year, account_code, cost_center_code
ORDER BY company_code, year, account_code, cost_center_code;
