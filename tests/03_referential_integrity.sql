-- Every fact row must find its dimension members (no orphan keys).
SELECT 'fact_gl.DateKey' AS foreign_key, f.DateKey AS key_value FROM fact_gl f ANTI JOIN dim_date d ON d.DateKey = f.DateKey
UNION ALL SELECT 'fact_gl.CompanyKey', f.CompanyKey FROM fact_gl f ANTI JOIN dim_company d ON d.CompanyKey = f.CompanyKey
UNION ALL SELECT 'fact_gl.AccountKey', f.AccountKey FROM fact_gl f ANTI JOIN dim_account d ON d.AccountKey = f.AccountKey
UNION ALL SELECT 'fact_gl.CostCenterKey', f.CostCenterKey FROM fact_gl f ANTI JOIN dim_cost_center d ON d.CostCenterKey = f.CostCenterKey
UNION ALL SELECT 'fact_gl.ProjectKey', f.ProjectKey FROM fact_gl f ANTI JOIN dim_project d ON d.ProjectKey = f.ProjectKey
UNION ALL SELECT 'fact_budget.MonthKey', f.MonthKey FROM fact_budget f ANTI JOIN dim_date d ON d.DateKey = f.MonthKey
UNION ALL SELECT 'fact_budget.CompanyKey', f.CompanyKey FROM fact_budget f ANTI JOIN dim_company d ON d.CompanyKey = f.CompanyKey
UNION ALL SELECT 'fact_budget.AccountKey', f.AccountKey FROM fact_budget f ANTI JOIN dim_account d ON d.AccountKey = f.AccountKey
UNION ALL SELECT 'fact_budget.CostCenterKey', f.CostCenterKey FROM fact_budget f ANTI JOIN dim_cost_center d ON d.CostCenterKey = f.CostCenterKey
-- Codes in the cleaned ledger that are missing from master data would silently
-- fall into "Unassigned"; catch them before that happens.
UNION ALL SELECT 'unknown cost centre code: ' || g.cost_center_code, NULL
FROM silver_gl_line g
WHERE g.cost_center_code IS NOT NULL
  AND g.cost_center_code NOT IN (SELECT cost_center_code FROM silver_cost_center)
UNION ALL SELECT 'unknown project code: ' || g.project_code, NULL
FROM silver_gl_line g
WHERE g.project_code IS NOT NULL
  AND g.project_code NOT IN (SELECT project_code FROM silver_project);
