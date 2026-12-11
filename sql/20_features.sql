\pset pager off

CREATE MATERIALIZED VIEW IF NOT EXISTS core.mv_features AS
WITH agg AS (
    SELECT f.npi, f.data_year,
           sum(f.total_mdcr_pymt) AS total_payment,
           sum(f.total_mdcr_pymt) FILTER (WHERE p.product_category = 'skin_substitute') AS skin_payment,
           sum(f.total_mdcr_pymt) FILTER (WHERE p.product_category = 'other' AND p.drug_ind = 'Y') AS drug_payment,
           sum(f.total_mdcr_pymt) FILTER (WHERE p.product_category = 'other' AND p.drug_ind = 'N') AS service_payment,
           count(DISTINCT f.hcpcs_cd) FILTER (WHERE p.product_category = 'other' AND p.drug_ind = 'N') AS n_service_codes,
           max(f.tot_srvcs / NULLIF(f.tot_benes, 0))
               FILTER (WHERE p.product_category = 'other' AND p.drug_ind = 'N') AS max_srvcs_per_bene,
           max(f.total_mdcr_pymt)
               FILTER (WHERE p.product_category = 'other' AND p.drug_ind = 'N') AS top_service_line_payment,
           max(f.tot_srvcs / NULLIF(f.tot_benes, 0))
               FILTER (WHERE p.product_category = 'skin_substitute') AS skin_units_per_bene
    FROM core.fact_billing f
    JOIN core.dim_procedure p USING (hcpcs_cd)
    GROUP BY f.npi, f.data_year
),
base AS (
    SELECT a.*, d.specialty, d.state,
           CASE WHEN a.service_payment > 0 THEN a.service_payment END AS svc_pay,
           a.top_service_line_payment / NULLIF(a.service_payment, 0)  AS top_share
    FROM agg a
    JOIN core.dim_provider d USING (npi)
    WHERE d.entity_type = 'I' AND d.specialty IS NOT NULL AND a.total_payment > 0
)
SELECT npi, data_year, specialty, state, total_payment,
       coalesce(skin_payment, 0)    AS skin_payment,
       coalesce(drug_payment, 0)    AS drug_payment,
       coalesce(service_payment, 0) AS service_payment,
       coalesce(skin_payment, 0) / total_payment AS skin_share,
       coalesce(drug_payment, 0) / total_payment AS drug_share,
       n_service_codes, max_srvcs_per_bene, top_share AS top_service_line_share,
       skin_units_per_bene,
       count(svc_pay) OVER w AS peer_n,
       (ln(svc_pay) - avg(ln(svc_pay)) OVER w)
           / NULLIF(stddev_samp(ln(svc_pay)) OVER w, 0) AS z_ln_service_payment,
       CASE WHEN svc_pay IS NOT NULL THEN
            percent_rank() OVER (PARTITION BY specialty, data_year, (svc_pay IS NULL)
                                 ORDER BY svc_pay) END AS pctl_service_payment,
       CASE WHEN max_srvcs_per_bene IS NOT NULL THEN
            percent_rank() OVER (PARTITION BY specialty, data_year, (max_srvcs_per_bene IS NULL)
                                 ORDER BY max_srvcs_per_bene) END AS pctl_srvcs_per_bene,
       CASE WHEN top_share IS NOT NULL THEN
            percent_rank() OVER (PARTITION BY specialty, data_year, (top_share IS NULL)
                                 ORDER BY top_share) END AS pctl_top_line_share,
       CASE WHEN skin_units_per_bene IS NOT NULL THEN
            percent_rank() OVER (PARTITION BY data_year, (skin_units_per_bene IS NULL)
                                 ORDER BY skin_units_per_bene) END AS pctl_skin_units_per_bene
FROM base
WINDOW w AS (PARTITION BY specialty, data_year);

CREATE UNIQUE INDEX IF NOT EXISTS idx_features_pk ON core.mv_features (npi, data_year);
CREATE INDEX IF NOT EXISTS idx_features_specialty ON core.mv_features (specialty, data_year);
ANALYZE core.mv_features;

-- Check 1: coverage
SELECT count(*) AS scored,
       count(*) FILTER (WHERE service_payment > 0)  AS with_service_payment,
       count(*) FILTER (WHERE skin_payment > 0)     AS skin_billers,
       count(*) FILTER (WHERE peer_n < 30)          AS in_small_peer_groups
FROM core.mv_features;

-- Check 2: payment parts add up to total (difference should be ~0)
SELECT round(sum(total_payment)) AS total,
       round(sum(skin_payment + drug_payment + service_payment)) AS parts_sum
FROM core.mv_features;

-- Check 3: what drives the top 1,000 service-payment z-scores now?
WITH top AS (
    SELECT * FROM core.mv_features
    WHERE peer_n >= 30 AND z_ln_service_payment IS NOT NULL
    ORDER BY z_ln_service_payment DESC LIMIT 1000
)
SELECT round(avg(drug_share)::numeric, 3) AS avg_drug_share,
       round(avg(skin_share)::numeric, 3) AS avg_skin_share,
       count(*) FILTER (WHERE drug_share > 0.5) AS majority_drug,
       count(*) FILTER (WHERE skin_share > 0.5) AS majority_skin
FROM top;