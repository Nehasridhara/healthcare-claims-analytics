\pset pager off

-- Step 1: split each provider-year's payment into skin-substitute and everything else.
CREATE MATERIALIZED VIEW IF NOT EXISTS core.mv_provider_split AS
SELECT f.npi, f.data_year,
       sum(f.total_mdcr_pymt)                                                   AS total_payment,
       sum(f.total_mdcr_pymt) FILTER (WHERE p.product_category = 'skin_substitute') AS skin_payment,
       sum(f.total_mdcr_pymt) FILTER (WHERE p.product_category = 'other')       AS other_payment,
       max(f.tot_srvcs / NULLIF(f.tot_benes, 0))
           FILTER (WHERE p.product_category = 'skin_substitute')                AS skin_units_per_bene,
       max(f.tot_srvcs / NULLIF(f.tot_benes, 0))
           FILTER (WHERE p.product_category = 'other' AND p.drug_ind = 'N')     AS max_srvcs_per_bene_nondrug
FROM core.fact_billing f
JOIN core.dim_procedure p USING (hcpcs_cd)
GROUP BY f.npi, f.data_year;

CREATE UNIQUE INDEX IF NOT EXISTS idx_split_pk ON core.mv_provider_split (npi, data_year);

-- Step 2: scores. Non-skin payment vs specialty peers; skin billers vs other skin billers.
CREATE MATERIALIZED VIEW IF NOT EXISTS core.mv_peer_scores_v2 AS
WITH base AS (
    SELECT s.npi, s.data_year, p.specialty, p.state, s.total_payment,
           coalesce(s.skin_payment, 0)                         AS skin_payment,
           CASE WHEN s.other_payment > 0 THEN s.other_payment END AS other_pay,
           s.skin_units_per_bene, s.max_srvcs_per_bene_nondrug
    FROM core.mv_provider_split s
    JOIN core.dim_provider p USING (npi)
    WHERE p.entity_type = 'I' AND p.specialty IS NOT NULL AND s.total_payment > 0
)
SELECT npi, data_year, specialty, state, total_payment, skin_payment,
       other_pay                                    AS other_payment,
       skin_payment / total_payment                 AS skin_share,
       count(other_pay) OVER w                      AS peer_n,
       (ln(other_pay) - avg(ln(other_pay)) OVER w)
           / NULLIF(stddev_samp(ln(other_pay)) OVER w, 0)   AS z_ln_other_payment,
       CASE WHEN other_pay IS NOT NULL THEN
            percent_rank() OVER (PARTITION BY specialty, data_year, (other_pay IS NULL)
                                 ORDER BY other_pay) END    AS pctl_other_payment,
       CASE WHEN max_srvcs_per_bene_nondrug IS NOT NULL THEN
            percent_rank() OVER (PARTITION BY specialty, data_year,
                                 (max_srvcs_per_bene_nondrug IS NULL)
                                 ORDER BY max_srvcs_per_bene_nondrug) END AS pctl_srvcs_per_bene,
       CASE WHEN skin_payment > 0 THEN
            percent_rank() OVER (PARTITION BY data_year, (skin_payment <= 0)
                                 ORDER BY skin_payment) END  AS pctl_skin_payment,
       CASE WHEN skin_units_per_bene IS NOT NULL THEN
            percent_rank() OVER (PARTITION BY data_year, (skin_units_per_bene IS NULL)
                                 ORDER BY skin_units_per_bene) END AS pctl_skin_units_per_bene
FROM base
WINDOW w AS (PARTITION BY specialty, data_year);

CREATE UNIQUE INDEX IF NOT EXISTS idx_peer_v2_pk ON core.mv_peer_scores_v2 (npi, data_year);
ANALYZE core.mv_provider_split;
ANALYZE core.mv_peer_scores_v2;

-- Check 1: coverage and how many providers bill skin substitutes
SELECT count(*) AS scored,
       count(*) FILTER (WHERE skin_payment > 0) AS skin_billers,
       count(*) FILTER (WHERE other_payment IS NULL) AS no_other_payment
FROM core.mv_peer_scores_v2;

-- Check 2: ten highest scores now, with their skin share
SELECT npi, specialty, state, round(other_payment) AS other_payment,
       round(skin_share::numeric, 2) AS skin_share, peer_n,
       round(z_ln_other_payment::numeric, 2) AS z
FROM core.mv_peer_scores_v2
WHERE peer_n >= 30 AND z_ln_other_payment IS NOT NULL
ORDER BY z_ln_other_payment DESC
LIMIT 10;