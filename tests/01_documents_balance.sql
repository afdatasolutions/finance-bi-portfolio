-- Every accounting document must balance: total debit = total credit.
-- Checked in silver (after cleaning) and in gold (what Power BI imports).
SELECT 'silver' AS layer, document_no, sum(debit) AS debit, sum(credit) AS credit
FROM silver_gl_line
GROUP BY document_no
HAVING sum(debit) <> sum(credit)
UNION ALL
SELECT 'gold', DocumentNo, sum(Debit), sum(Credit)
FROM fact_gl
GROUP BY DocumentNo
HAVING sum(Debit) <> sum(Credit);
