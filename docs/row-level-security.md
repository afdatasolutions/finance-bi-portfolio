# Row-level security: each manager sees only their company

A frequent requirement: one Power BI report for many companies (a group of
companies, or an accounting office reporting for many clients), where each
manager sees only their own company and the group controller sees everything.
Building one report per company does not scale; this model uses one report,
one semantic model and **dynamic row-level security (RLS)**.

## How it works

```mermaid
flowchart LR
    UPN["Signed-in user<br/>USERPRINCIPALNAME()"] --> UA["User Access<br/>(hidden table)"]
    UA -- "allowed Company Keys" --> C["Company"]
    C --> GL["General Ledger"]
    C --> B["Budget"]
```

* `sql/35_security.sql` builds the access table `dim_user_access`: one row per
  user and company. A `NULL` company in the source list means "every company"
  (group controller). The table is exported to `data/gold/dim_user_access.csv`.
* The semantic model imports it as the hidden table **User Access**, with no
  relationship to the rest of the model.
* The role **Company Manager** (`powerbi/.../definition/roles/Company Manager.tmdl`)
  filters the Company table:

  ```dax
  'Company'[Company Key]
      IN CALCULATETABLE (
          VALUES ( 'User Access'[Company Key] ),
          'User Access'[User Email] = USERPRINCIPALNAME ()
      )
  ```

  The existing one-to-many relationships carry that filter to the General
  Ledger and the Budget, so every measure (P&L, budget variance, cash, DSO)
  respects it without any change to the DAX.
* A second filter on User Access lets each user see only their own access rows.

**Why no relationship and no bidirectional filter:** a relationship from
User Access to Company would need cross-filtering in both directions, which is
slower and easy to get wrong. Reading the access table inside the role filter
keeps every relationship single-direction.

**Giving a person access** is one more row in the access list. No change to the
report, the measures or the role. In production the list usually comes from
an HR or user-administration source, or an Entra ID group per company.

## Fictitious users

| User (contoso.com is Microsoft's fictitious domain) | Role | Companies |
|---|---|---|
| group.controller@contoso.com | Group controller | C01, C02, C03 |
| manufacturing.manager@contoso.com | Company manager | C01 |
| services.manager@contoso.com | Company manager | C02 |
| distribution.manager@contoso.com | Company manager | C03 |

## Tested in two places

1. **SQL test** `tests/12_row_level_security.sql` (runs in CI on every pull request):
   every access row points to an existing company, every company has exactly one
   manager, a manager never sees a second company, the group controller sees all
   companies, only fictitious addresses are used, and what the managers see adds
   up to what the group controller sees, which equals the group revenue in
   `data/expected_kpis.csv`.
2. **Expected results** in `data/expected_rls.csv`: the companies and the revenue
   each user must see per year. To check the model, open the project in Power BI
   Desktop, refresh, then **Modeling > View as > Other user** (for example
   `services.manager@contoso.com`) together with the role **Company Manager**,
   and compare the Revenue card with the file.

The Best Practice Analyzer in CI also checks the role filter (fully qualified
column references, no many-to-many relationships on secured tables). Two rules
are deliberately waived with an annotation in the model: the access table has no
relationships (by design, see above), and the role has no members in Git
(members are assigned in the Power BI service, never committed).
