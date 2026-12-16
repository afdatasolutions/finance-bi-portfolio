-- =============================================================================
-- 35_security.sql  -  Row-level security: who may see which company
-- =============================================================================
-- A common request: one report for many companies (a group of companies, or an
-- accounting office with many clients) where each manager sees only their own
-- company and the group controller sees all of them.
--
-- The Power BI role "Company Manager" filters the Company table with
-- USERPRINCIPALNAME() against this table, and the filter flows to the General
-- Ledger and the Budget through the existing relationships. Giving a person
-- access is one more row here: no change to the report or the DAX.
--
-- All users are fictitious. contoso.com is Microsoft's fictitious company domain.
-- =============================================================================

CREATE OR REPLACE TABLE dim_user_access AS
WITH users(UserEmail, UserRole, CompanyCode) AS (
    VALUES
        ('group.controller@contoso.com',      'Group controller', NULL),   -- NULL = every company
        ('manufacturing.manager@contoso.com', 'Company manager',  'C01'),
        ('services.manager@contoso.com',      'Company manager',  'C02'),
        ('distribution.manager@contoso.com',  'Company manager',  'C03')
)
SELECT u.UserEmail, u.UserRole, c.CompanyKey
FROM users u
JOIN dim_company c ON u.CompanyCode IS NULL OR c.CompanyCode = u.CompanyCode
ORDER BY u.UserEmail, c.CompanyKey;
