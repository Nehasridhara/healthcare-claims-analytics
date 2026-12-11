\pset pager off

-- Part A: codes whose description says "square centimeter", split by the drug flag.
SELECT drug_ind, count(*) AS codes
FROM core.dim_procedure
WHERE hcpcs_desc ILIKE '%square centimeter%'
GROUP BY drug_ind;

-- Part B: which code ranges are they in? (sanity check that this finds the right family)
SELECT left(hcpcs_cd, 2) AS prefix, count(*) AS codes,
       min(hcpcs_cd) AS first_code, max(hcpcs_cd) AS last_code
FROM core.dim_procedure
WHERE hcpcs_desc ILIKE '%square centimeter%'
GROUP BY 1
ORDER BY 1;

-- Part C: how much payment, and how many providers?
WITH skin AS (
    SELECT hcpcs_cd FROM core.dim_procedure
    WHERE hcpcs_desc ILIKE '%square centimeter%'
)
SELECT count(DISTINCT f.npi)                    AS providers,
       round(sum(f.total_mdcr_pymt))            AS skin_payment,
       round(100 * sum(f.total_mdcr_pymt)
             / (SELECT sum(total_mdcr_pymt) FROM core.fact_billing), 1) AS pct_of_all_payment
FROM core.fact_billing f
JOIN skin USING (hcpcs_cd);

-- Part D: how concentrated is it? Share of skin-substitute payment going to the top 1% of billers.
WITH skin AS (
    SELECT hcpcs_cd FROM core.dim_procedure
    WHERE hcpcs_desc ILIKE '%square centimeter%'
),
per_provider AS (
    SELECT f.npi, sum(f.total_mdcr_pymt) AS pay
    FROM core.fact_billing f
    JOIN skin USING (hcpcs_cd)
    GROUP BY f.npi
),
bucketed AS (
    SELECT pay, ntile(100) OVER (ORDER BY pay DESC) AS bucket
    FROM per_provider
)
SELECT count(*)                                              AS providers_billing_skin,
       round(100 * sum(pay) FILTER (WHERE bucket = 1) / sum(pay), 1) AS top1pct_share
FROM bucketed;

-- Part E: among the 1,000 highest overall z-scores, how many are majority skin-substitute?
WITH skin AS (
    SELECT hcpcs_cd FROM core.dim_procedure
    WHERE hcpcs_desc ILIKE '%square centimeter%'
),
share AS (
    SELECT f.npi,
           sum(f.total_mdcr_pymt) FILTER (WHERE f.hcpcs_cd IN (SELECT hcpcs_cd FROM skin))
               / sum(f.total_mdcr_pymt) AS skin_share
    FROM core.fact_billing f
    GROUP BY f.npi
),
top AS (
    SELECT npi FROM core.mv_peer_scores
    WHERE peer_n >= 30
    ORDER BY z_ln_payment DESC
    LIMIT 1000
)
SELECT count(*)                                       AS top_1000,
       count(*) FILTER (WHERE s.skin_share > 0.5)     AS majority_skin_substitute
FROM top t
JOIN share s USING (npi);