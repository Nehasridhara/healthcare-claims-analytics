\pset pager off

CREATE MATERIALIZED VIEW IF NOT EXISTS core.mv_growth AS
WITH yr AS (
    SELECT npi, data_year, specialty, state, service_payment,
           LAG(service_payment) OVER w AS prev_service_payment,
           LAG(data_year)       OVER w AS prev_year
    FROM core.mv_features
    WINDOW w AS (PARTITION BY npi ORDER BY data_year)
),
flagged AS (
    SELECT *,
           CASE WHEN prev_year = data_year - 1 THEN 'continuing' ELSE 'new_or_returning' END AS status,
           CASE WHEN prev_year = data_year - 1
                 AND prev_service_payment >= 10000
                 AND service_payment > 0
                THEN ln(service_payment / prev_service_payment) END AS growth_ln
    FROM yr
)
SELECT npi, data_year, specialty, state, status, service_payment, prev_service_payment,
       growth_ln,
       count(growth_ln) OVER w2 AS growth_peer_n,
       CASE WHEN growth_ln IS NOT NULL THEN
            percent_rank() OVER (PARTITION BY specialty, data_year, (growth_ln IS NULL)
                                 ORDER BY growth_ln) END AS pctl_growth
FROM flagged
WINDOW w2 AS (PARTITION BY specialty, data_year);

CREATE UNIQUE INDEX IF NOT EXISTS idx_growth_pk ON core.mv_growth (npi, data_year);
ANALYZE core.mv_growth;

-- Check 1: who has growth, by year
SELECT data_year, status, count(*) AS providers,
       count(growth_ln) AS with_growth
FROM core.mv_growth
GROUP BY data_year, status
ORDER BY data_year, status;

-- Check 2: distribution of growth among eligible 2024 providers
SELECT count(*) AS eligible,
       round(percentile_cont(0.50) WITHIN GROUP (ORDER BY growth_ln)::numeric, 3) AS median_ln,
       round(percentile_cont(0.90) WITHIN GROUP (ORDER BY growth_ln)::numeric, 3) AS p90_ln,
       round(percentile_cont(0.99) WITHIN GROUP (ORDER BY growth_ln)::numeric, 3) AS p99_ln,
       count(*) FILTER (WHERE growth_ln > ln(3)) AS more_than_tripled
FROM core.mv_growth
WHERE data_year = 2024 AND growth_ln IS NOT NULL;