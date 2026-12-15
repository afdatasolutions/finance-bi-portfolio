-- Primary keys and business codes must be unique, otherwise relationships in
-- the Power BI model become many-to-many and totals are double counted.
SELECT 'dim_date.DateKey' AS key_name, DateKey::VARCHAR AS key_value, count(*) AS n FROM dim_date GROUP BY ALL HAVING count(*) > 1
UNION ALL SELECT 'dim_company.CompanyKey', CompanyKey::VARCHAR, count(*) FROM dim_company GROUP BY ALL HAVING count(*) > 1
UNION ALL SELECT 'dim_company.CompanyCode', CompanyCode, count(*) FROM dim_company GROUP BY ALL HAVING count(*) > 1
UNION ALL SELECT 'dim_account.AccountKey', AccountKey::VARCHAR, count(*) FROM dim_account GROUP BY ALL HAVING count(*) > 1
UNION ALL SELECT 'dim_account.AccountCode', AccountCode, count(*) FROM dim_account GROUP BY ALL HAVING count(*) > 1
UNION ALL SELECT 'dim_cost_center.CostCenterKey', CostCenterKey::VARCHAR, count(*) FROM dim_cost_center GROUP BY ALL HAVING count(*) > 1
UNION ALL SELECT 'dim_cost_center.CostCenterCode', CostCenterCode, count(*) FROM dim_cost_center GROUP BY ALL HAVING count(*) > 1
UNION ALL SELECT 'dim_project.ProjectKey', ProjectKey::VARCHAR, count(*) FROM dim_project GROUP BY ALL HAVING count(*) > 1
UNION ALL SELECT 'dim_project.ProjectCode', ProjectCode, count(*) FROM dim_project GROUP BY ALL HAVING count(*) > 1
UNION ALL SELECT 'fact_gl.DocumentNo+LineNo', DocumentNo || '#' || LineNo, count(*) FROM fact_gl GROUP BY ALL HAVING count(*) > 1
UNION ALL SELECT 'fact_budget grain', MonthKey || '/' || CompanyKey || '/' || AccountKey || '/' || CostCenterKey, count(*)
          FROM fact_budget GROUP BY ALL HAVING count(*) > 1;
