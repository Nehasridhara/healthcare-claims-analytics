\pset pager off

-- Part A: for the ten highest z-scores, how much of the payment is for drugs?
WITH top AS (
    SELECT npi, specialty, z_ln_payment
    FROM core.mv_peer_scores
    WHERE peer_n >= 30
    ORDER BY z_ln_payment DESC
    LIMIT 10
)
SELECT t.npi, t.specialty,
       round(sum(f.total_mdcr_pymt))                              AS total_payment,
       round(coalesce(sum(f.total_mdcr_pymt) FILTER (WHERE p.drug_ind = 'Y'), 0)) AS drug_payment,
       round(100 * coalesce(sum(f.total_mdcr_pymt) FILTER (WHERE p.drug_ind = 'Y'), 0)
                 / sum(f.total_mdcr_pymt), 1)                     AS drug_pct
FROM top t
JOIN core.fact_billing f USING (npi)
JOIN core.dim_procedure p USING (hcpcs_cd)
GROUP BY t.npi, t.specialty, t.z_ln_payment
ORDER BY t.z_ln_payment DESC;

-- Part B: the single largest payment line for each of those ten providers.
WITH top AS (
    SELECT npi, z_ln_payment
    FROM core.mv_peer_scores
    WHERE peer_n >= 30
    ORDER BY z_ln_payment DESC
    LIMIT 10
)
SELECT DISTINCT ON (f.npi)
       f.npi, f.hcpcs_cd, p.drug_ind, left(p.hcpcs_desc, 55) AS description,
       round(f.total_mdcr_pymt) AS line_payment
FROM top t
JOIN core.fact_billing f USING (npi)
JOIN core.dim_procedure p USING (hcpcs_cd)
ORDER BY f.npi, f.total_mdcr_pymt DESC;

-- Part C: how big is the drug share across the whole file?
SELECT p.drug_ind,
       count(*)                                  AS rows,
       round(sum(f.total_mdcr_pymt))             AS total_payment,
       round(100 * sum(f.total_mdcr_pymt)
                 / sum(sum(f.total_mdcr_pymt)) OVER (), 1) AS pct_of_payment
FROM core.fact_billing f
JOIN core.dim_procedure p USING (hcpcs_cd)
GROUP BY p.drug_ind;