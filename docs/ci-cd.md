# CI/CD

## Workflow

```mermaid
flowchart LR
    A["Branch"] --> B["Pull request"] --> C["CI: SQL tests, BPA, secret scan"]
    C -->|all green| D["Merge to main"]
    C -->|any check red| A
```

1. Work happens on a branch (Power BI Desktop saves the project as text files).
2. A pull request to `main` triggers [the CI workflow](../.github/workflows/ci.yml).
3. `main` is protected: no direct pushes, merge only with green checks.

## The checks

| Job | Runner | What fails the build |
|---|---|---|
| SQL build and reconciliation tests | ubuntu-latest | Any SQL error, any test returning rows, or committed `data/` and `reports/` files that differ from a fresh build. The monthly insights are published on the run page |
| Power BI model best practices | windows-latest | Tabular Editor 2 BPA rule violations with severity 3 (e.g. measure without format string, column references not fully qualified, visible numeric columns summarised by default) |
| Secret scan | ubuntu-latest | gitleaks finds a password, key or token anywhere in the history |

Tool versions are pinned in the workflow (`env:` block) so results are repeatable.

Besides pull requests, the workflow runs **monthly on a schedule** (2nd of the month, 06:00 UTC) and can be
started by hand. In a real deployment this is the month-end refresh: new extracts land in bronze, the tests decide
whether the numbers can be used, and the commentary in `reports/monthly-insights.md` is regenerated from them.

## Mapping to other tools

The same quality gate can be built in other CI systems:

* **Azure DevOps Pipelines**: Microsoft documents this pattern (Tabular Editor BPA on PBIP
  files as a build validation policy on `main`):
  [PBIP and Azure DevOps build pipelines](https://learn.microsoft.com/power-bi/developer/projects/projects-build-pipelines).
* **Microsoft Fabric**: PBIP/TMDL/PBIR is the format used by
  [Fabric Git integration](https://learn.microsoft.com/fabric/cicd/git-integration/intro-to-git-integration),
  so a workspace can be connected to this repository and promoted with
  [deployment pipelines](https://learn.microsoft.com/fabric/cicd/deployment-pipelines/intro-to-deployment-pipelines)
  (dev / test / prod). That deployment step is on the roadmap; this repository currently covers the
  continuous integration part.

## Keeping the public repository safe

* `.gitignore` is an allowlist: only known file types in known folders can be committed,
  so Excel files, exports or PDFs cannot be added by accident.
* No credentials are needed: the model reads public CSV files, CI uses no secrets.
* gitleaks runs on every pull request.
