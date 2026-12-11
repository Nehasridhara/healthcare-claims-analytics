\pset pager off

-- Assign tiers from the verified code meanings.
UPDATE core.dim_exclusion
SET exclusion_tier = CASE
        WHEN excl_type IN ('1128a1', '1128a3', '1128b1', '1128b7') THEN 'fraud_or_program_crime'
        WHEN excl_type IN ('1128a4', '1128b3')                     THEN 'controlled_substance'
        WHEN excl_type = '1128a2'                                  THEN 'patient_abuse'
        WHEN excl_type = '1128b4'                                  THEN 'license_action'
        ELSE 'other'
    END;

SELECT exclusion_tier, count(*) AS rows
FROM core.dim_exclusion GROUP BY exclusion_tier ORDER BY rows DESC;

-- Validation: do later-excluded providers already rank high on 2024 signals?
WITH ex AS (
    SELECT DISTINCT ON (npi) npi, exclusion_tier, excl_date
    FROM core.dim_exclusion
    ORDER BY npi, excl_date
),
joined AS (
    SELECT e.exclusion_tier AS grp, f.*
    FROM core.mv_features f
    JOIN ex e USING (npi)
    WHERE f.data_year = 2024 AND f.peer_n >= 30
      AND e.excl_date >= DATE '2025-01-01'
    UNION ALL
    SELECT 'ALL_PROVIDERS', f.*
    FROM core.mv_features f
    WHERE f.data_year = 2024 AND f.peer_n >= 30
)
SELECT grp,
       count(*) AS n,
       round(100 * avg((pctl_service_payment >= 0.9)::int), 1) AS pct_top10_payment,
       round(100 * avg((pctl_srvcs_per_bene  >= 0.9)::int), 1) AS pct_top10_units,
       round(100 * avg((pctl_top_line_share  >= 0.9)::int), 1) AS pct_top10_concentration,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY pctl_service_payment)::numeric, 2) AS median_pctl_payment
FROM joined
GROUP BY grp
ORDER BY (grp = 'ALL_PROVIDERS'), n DESC;