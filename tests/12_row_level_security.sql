-- Row-level security table (dim_user_access) must be safe to publish:
-- every row points to an existing company, every company has exactly one
-- manager, a manager never sees another company, the group controller sees all
-- companies, no duplicate rows, only fictitious addresses, and the expected
-- RLS results (data/expected_rls.csv) add up to the group totals.
SELECT 'orphan company key' AS rule, a.UserEmail AS detail
FROM dim_user_access a ANTI JOIN dim_company c ON c.CompanyKey = a.CompanyKey
UNION ALL
SELECT 'company without exactly one manager', c.CompanyCode
FROM dim_company c
WHERE (SELECT count(*) FROM dim_user_access a
       WHERE a.CompanyKey = c.CompanyKey AND a.UserRole = 'Company manager') <> 1
UNION ALL
SELECT 'company manager sees more than one company', UserEmail
FROM dim_user_access WHERE UserRole = 'Company manager'
GROUP BY UserEmail HAVING count(*) > 1
UNION ALL
SELECT 'group controller does not see every company', UserEmail
FROM dim_user_access WHERE UserRole = 'Group controller'
GROUP BY UserEmail HAVING count(DISTINCT CompanyKey) <> (SELECT count(*) FROM dim_company)
UNION ALL
SELECT 'duplicate access row', UserEmail || ' / ' || CompanyKey
FROM dim_user_access GROUP BY UserEmail, CompanyKey HAVING count(*) > 1
UNION ALL
SELECT 'address outside the fictitious contoso.com domain', UserEmail
FROM dim_user_access WHERE UserEmail NOT LIKE '%@contoso.com' OR UserEmail <> lower(UserEmail)
UNION ALL
-- Sum of what the company managers see = what the group controller sees, per year.
SELECT 'managers do not add up to the group in ' || m.year, NULL
FROM (SELECT year, sum(revenue_visible) AS v FROM read_csv('data/expected_rls.csv', header = true,
          types = {'revenue_visible': 'DECIMAL(18,2)'}) WHERE user_role = 'Company manager' GROUP BY year) m
JOIN (SELECT year, sum(revenue_visible) AS v FROM read_csv('data/expected_rls.csv', header = true,
          types = {'revenue_visible': 'DECIMAL(18,2)'}) WHERE user_role = 'Group controller' GROUP BY year) g
  USING (year)
WHERE m.v <> g.v
UNION ALL
-- The group controller sees the same revenue as the group total in expected_kpis.csv.
SELECT 'group controller revenue differs from expected_kpis in ' || k.year, NULL
FROM read_csv('data/expected_kpis.csv', header = true, types = {'revenue': 'DECIMAL(18,2)'}) k
JOIN read_csv('data/expected_rls.csv', header = true, types = {'revenue_visible': 'DECIMAL(18,2)'}) r
  ON r.year = k.year AND r.user_role = 'Group controller'
WHERE k.company_code = 'ALL' AND k.revenue <> r.revenue_visible;
