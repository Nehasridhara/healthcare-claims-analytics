\pset pager off

CREATE OR REPLACE VIEW core.v_dash_specialty_year AS
WITH agg AS (
    SELECT specialty, data_year,
           count(*)             AS providers,
           sum(total_payment)   AS total_payment,
           sum(service_payment) AS service_payment,
           sum(drug_payment)    AS drug_payment,
           sum(skin_payment)    AS skin_payment
    FROM core.mv_features
    GROUP BY specialty, data_year
)
SELECT *,
       LAG(total_payment) OVER (PARTITION BY specialty ORDER BY data_year) AS prev_total_payment,
       round(100 * (total_payment
             / NULLIF(LAG(total_payment) OVER (PARTITION BY specialty ORDER BY data_year), 0) - 1)::numeric, 1)
           AS yoy_pct
FROM agg;

-- Check 1: national totals per year (individuals only): 2023 $73.4B / 2024 $77.1B
SELECT data_year, sum(providers) AS providers, round(sum(total_payment)) AS total_payment
FROM core.v_dash_specialty_year GROUP BY data_year ORDER BY data_year;

-- Check 2: skin-substitute payment and billers by year
SELECT data_year,
       round(sum(skin_payment)) AS skin_payment,
       (SELECT count(*) FROM core.mv_features f
        WHERE f.data_year = y.data_year AND f.skin_payment > 0) AS skin_billers
FROM core.v_dash_specialty_year y
GROUP BY data_year ORDER BY data_year;

-- Check 3: five specialties with the largest year-over-year change in dollars
SELECT specialty, round(prev_total_payment) AS payment_2023,
       round(total_payment) AS payment_2024, yoy_pct
FROM core.v_dash_specialty_year
WHERE data_year = 2024 AND prev_total_payment > 1e8
ORDER BY total_payment - prev_total_payment DESC
LIMIT 5;