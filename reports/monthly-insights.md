# Monthly insights: Contoso group, December 2025

_Generated automatically by `sql/50_insights.sql` from the tested warehouse on every build. Synthetic data. Rules: a budget variance is reported from 5.0% and 100,000 PLN; an unusual month is 2.5 standard deviations and 50,000 PLN away from its last 12 months._

## In one sentence

Group EBITDA year to date: 9,040,622 PLN (-722,107 PLN vs budget, -7.4%). Revenue 52,973,541 PLN (-2.2% vs budget, +6.7% vs prior year); EBITDA margin 17.1% against 18.0% in the budget.

## Needs attention

1. **Contoso Manufacturing Sp. z o.o.: customers pay 18 days slower than a year ago** (decision)  
   Days sales outstanding 50 vs 32 a year earlier; receivables 3,223,664 PLN (+1,287,986 PLN).  
   *Next step:* Review the overdue list with the sales team and agree who calls the largest customers this week.
2. **Contoso Manufacturing Sp. z o.o.: EBITDA -633,969 PLN against budget year to date (-11.0%)** (decision)  
   EBITDA 5,129,426 PLN vs budget 5,763,395 PLN; revenue -5.3% vs budget; EBITDA margin 21.8% (budget 23.1%).  
   *Next step:* Revenue is behind plan: review pipeline and pricing with the sales lead.
3. **Contoso Distribution Sp. z o.o.: EBITDA -301,702 PLN against budget year to date (-23.2%)** (decision)  
   EBITDA 1,001,222 PLN vs budget 1,302,924 PLN; revenue -3.6% vs budget; EBITDA margin 6.3% (budget 7.9%).  
   *Next step:* Revenue is close to plan, so the gap comes from margin or costs: compare gross margin and cost lines with the budget.
4. **501 Direct labour (C02): +315,893 PLN over budget year to date** (review)  
   Actual 5,105,000 PLN vs budget 4,789,107 PLN (+6.6%).  
   *Next step:* Ask the budget owner whether this is timing, price or volume, and update the forecast if it will continue.
5. **502 Subcontractors (C02): +190,792 PLN over budget year to date** (review)  
   Actual 2,963,433 PLN vs budget 2,772,641 PLN (+6.9%).  
   *Next step:* Ask the budget owner whether this is timing, price or volume, and update the forecast if it will continue.
6. **503 Cost of goods sold (C03): 1,219,840 PLN this month, +285,113 PLN against the 12-month average** (review)  
   Average of the previous 12 months: 934,727 PLN; 2.8 standard deviations away. Revenue of the same company is also unusually high, so this looks volume-driven.  
   *Next step:* Check that gross margin held; open the largest documents of the month.
7. **702 Revenue - goods for resale (C03): 1,710,222 PLN this month, +393,973 PLN against the 12-month average** (review)  
   Average of the previous 12 months: 1,316,249 PLN; 2.8 standard deviations away.  
   *Next step:* Confirm the revenue is complete and correctly dated (cut-off) before reporting it.

## For information

- Group cash at month end: 13,131,124 PLN (+5,847,751 PLN vs a year earlier). Trade receivables 7,507,640 PLN; days sales outstanding 52 days (a year earlier 44).
- Contoso Services Sp. z o.o.: EBITDA +213,564 PLN against budget year to date (+7.9%). EBITDA 2,909,974 PLN vs budget 2,696,410 PLN; revenue +5.8% vs budget; EBITDA margin 21.6% (budget 21.2%).

## Where each number comes from

- #1 Contoso Manufacturing Sp. z o.o.: customers pay 18 days slower than a year ago: fact_gl, account 201 at month end x 365 / revenue of the last 12 months, company C01
- #2 Contoso Manufacturing Sp. z o.o.: EBITDA -633,969 PLN against budget year to date (-11.0%): fact_gl vs fact_budget, company C01, year to date
- #3 Contoso Distribution Sp. z o.o.: EBITDA -301,702 PLN against budget year to date (-23.2%): fact_gl vs fact_budget, company C03, year to date
- #4 501 Direct labour (C02): +315,893 PLN over budget year to date: fact_gl vs fact_budget, account 501, company C02, year to date
- #5 502 Subcontractors (C02): +190,792 PLN over budget year to date: fact_gl vs fact_budget, account 502, company C02, year to date
- #6 503 Cost of goods sold (C03): 1,219,840 PLN this month, +285,113 PLN against the 12-month average: fact_gl, account 503, company C03, month 202512 vs previous 12 months
- #7 702 Revenue - goods for resale (C03): 1,710,222 PLN this month, +393,973 PLN against the 12-month average: fact_gl, account 702, company C03, month 202512 vs previous 12 months
- #8 Group cash at month end: 13,131,124 PLN (+5,847,751 PLN vs a year earlier): fact_gl, account 130 (cash) and 201 (receivables), balances at month end
- #9 Contoso Services Sp. z o.o.: EBITDA +213,564 PLN against budget year to date (+7.9%): fact_gl vs fact_budget, company C02, year to date
- #10 Group EBITDA year to date: 9,040,622 PLN (-722,107 PLN vs budget, -7.4%): fact_gl, P&L lines Revenue + Cost of sales + Operating expenses, all companies, year to date
