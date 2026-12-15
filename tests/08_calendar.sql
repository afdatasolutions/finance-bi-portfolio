-- The calendar has one row per day without gaps, covers every posting, and
-- budget rows always point to the first day of a month.
SELECT 'gap or duplicate in calendar' AS issue, NULL AS value
FROM dim_date
HAVING count(*) <> (max(Date) - min(Date) + 1) OR count(*) <> count(DISTINCT Date)
UNION ALL
SELECT 'budget key is not the first day of a month', MonthKey::VARCHAR
FROM fact_budget
WHERE MonthKey % 100 <> 1
UNION ALL
SELECT 'posting outside the reporting period', DateKey::VARCHAR
FROM fact_gl
WHERE DateKey < (SELECT min(DateKey) FROM dim_date) OR DateKey > (SELECT max(DateKey) FROM dim_date);
