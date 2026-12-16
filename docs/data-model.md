# Data model

The Power BI semantic model (`powerbi/FinanceControlling.SemanticModel`) is a star
schema with two fact tables that share the same dimensions.

## Tables

| Table | Grain | Key | Notes |
|---|---|---|---|
| Date | day, 2024-01-01 to 2025-12-31 | Date Key (yyyymmdd) | Marked as the date table. Hierarchy Year > Quarter > Month > Date. |
| Company | company | Company Key | 3 fictional companies: Manufacturing, Services, Distribution. |
| Account | account | Account Key | Chart of accounts with the controlling P&L mapping (P&L Line, sorted in P&L order). |
| Cost Center | cost centre | Cost Center Key | Includes `-1 Unassigned` for balance sheet lines. |
| Project | customer project | Project Key | Includes `-1 No project`. Contract value per project. |
| General Ledger | ledger line | Document No + line | Actuals. Amount = Debit - Credit. |
| Budget | company x month x account x cost centre | - | Stored on the first day of the month (Month Key). |
| User Access | user x company | - | Hidden, no relationships. Read only by the row-level security role Company Manager. See [row-level-security.md](row-level-security.md). |

All fact columns are hidden; reports use measures only (`discourageImplicitMeasures` is on).

## Sign convention

The ledger stores Amount = Debit - Credit, so revenue is negative and costs are positive.
P&L measures flip the sign ("management sign"): revenue is positive, costs are negative.
This has two useful properties:

* P&L lines simply add up: Revenue + Cost of Sales + Operating Expenses = EBITDA.
* Variance = Actual - Budget is positive when the result is better than plan,
  for revenue lines and cost lines alike.

## Measures

| Folder | Measure | Definition |
|---|---|---|
| Actuals | Actual | P&L actual in management sign |
| Actuals | Revenue, Cost of Sales, Operating Expenses | Actual filtered to one P&L line |
| Actuals | Gross Margin, Gross Margin % | Revenue + Cost of Sales; share of revenue |
| Actuals | EBITDA, EBITDA % | Gross Margin + Operating Expenses; share of revenue |
| Actuals | Net Profit | All P&L lines, ignoring any filter on the account |
| Time intelligence | Actual YTD, Actual PY, Actual YoY % | DATESYTD / SAMEPERIODLASTYEAR on the marked date table |
| Time intelligence | Revenue YTD, Revenue PY, Revenue YoY % | Same for revenue |
| Cash and working capital | Cash Balance, Trade Receivables, Trade Payables | Closing balance at the last date of the period (all postings up to that date) |
| Cash and working capital | Net Cash Flow | Change of the bank balance in the period |
| Cash and working capital | DSO Days | Closing receivables / revenue of the period x days in the period |
| Projects | Contract Value | Contract value of projects with postings in the current context (CROSSFILTER both ways inside the measure only) |
| Projects | Contract Invoiced % | Lifetime revenue / contract value |
| Budget | Budget, Revenue Budget, EBITDA Budget, Budget YTD | Budget in management sign; blank when a project is filtered (the budget has no project grain) |
| Variance | Variance, Variance %, Variance YTD | Actual - Budget, relative to the absolute budget |
| Variance | Revenue Variance, Revenue Variance %, EBITDA Variance | Same for revenue and EBITDA |
| Controls | Total Debit, Total Credit | Must be equal |
| Controls | Ledger Difference | Debit - Credit over all accounts; must be 0 |
| Controls | Unbalanced Documents | Number of documents whose lines do not balance; must be 0 |
| Controls | GL Lines | Row count; compare with `data/control_totals.csv` |

## Power Query

Each table is loaded from one CSV file with three steps only: read the file,
promote headers, set data types (with the `en-US` culture, so decimal points are
read correctly on a computer with Polish regional settings). All business logic
lives upstream in SQL, where it is tested.

## Synthetic data

`sql/10_bronze.sql` generates the data from a few planning assumptions per
company (revenue level, seasonality, growth, cost ratios, payment terms) with a
deterministic pseudo-random function, so every build produces identical files.
Documents follow double-entry bookkeeping (sales and purchase invoices, payroll,
payments, depreciation, interest, income tax advances), which is why the
reconciliation tests are meaningful.

Typical source problems are added on purpose and fixed in the silver layer:
amounts and dates as Polish-format text, inconsistent cost centre codes,
duplicated extract rows and a wide budget layout with positive numbers.
