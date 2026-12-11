\pset pager off

-- Part A: drug share of total payment for the v2 top 10.
WITH top AS (
    SELECT npi, specialty, z_ln_other_payment
    FROM core.mv_peer_scores_v2
    WHERE peer_n >= 30 AND z_ln_other_payment IS NOT NULL
    ORDER BY z_ln_other_payment DESC
    LIMIT 10
)
SELECT t.npi, t.specialty,
       round(sum(f.total_mdcr_pymt)) AS total_payment,
       round(100 * coalesce(sum(f.total_mdcr_pymt) FILTER (WHERE p.drug_ind = 'Y'), 0)
                 / sum(f.total_mdcr_pymt), 1) AS drug_pct
FROM top t
JOIN core.fact_billing f USING (npi)
JOIN core.dim_procedure p USING (hcpcs_cd)
GROUP BY t.npi, t.specialty, t.z_ln_other_payment
ORDER BY t.z_ln_other_payment DESC;

-- Part B: the largest payment line for each of those ten.
WITH top AS (
    SELECT npi
    FROM core.mv_peer_scores_v2
    WHERE peer_n >= 30 AND z_ln_other_payment IS NOT NULL
    ORDER BY z_ln_other_payment DESC
    LIMIT 10
)
SELECT DISTINCT ON (f.npi)
       f.npi, f.hcpcs_cd, p.drug_ind, left(p.hcpcs_desc, 55) AS description,
       round(f.total_mdcr_pymt) AS line_payment
FROM top t
JOIN core.fact_billing f USING (npi)
JOIN core.dim_procedure p USING (hcpcs_cd)
ORDER BY f.npi, f.total_mdcr_pymt DESC;

-- Part C: how many of the v1 top 1,000 are still in the v2 top 1,000?
WITH v1 AS (
    SELECT npi FROM core.mv_peer_scores
    WHERE peer_n >= 30
    ORDER BY z_ln_payment DESC LIMIT 1000
),
v2 AS (
    SELECT npi FROM core.mv_peer_scores_v2
    WHERE peer_n >= 30 AND z_ln_other_payment IS NOT NULL
    ORDER BY z_ln_other_payment DESC LIMIT 1000
)
SELECT count(*) AS in_both FROM v1 JOIN v2 USING (npi);