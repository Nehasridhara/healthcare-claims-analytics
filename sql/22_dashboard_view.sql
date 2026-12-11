\pset pager off

CREATE OR REPLACE VIEW core.v_dash_provider AS
SELECT f.npi,
       f.specialty,
       f.state,
       d.ruca_code,
       d.ruca_desc,
       f.total_payment,
       f.service_payment,
       f.drug_payment,
       f.skin_payment,
       f.skin_share,
       f.drug_share,
       f.n_service_codes,
       f.max_srvcs_per_bene,
       f.top_service_line_share,
       f.z_ln_service_payment,
       f.pctl_service_payment,
       f.pctl_srvcs_per_bene,
       f.pctl_top_line_share,
       f.peer_n,
       s.iso_score,
       s.iso_pctl,
       CASE
           WHEN s.iso_pctl IS NULL  THEN 'Not scored (peer group < 30)'
           WHEN s.iso_pctl >= 0.99  THEN 'Top 1%'
           WHEN s.iso_pctl >= 0.95  THEN 'Top 5%'
           WHEN s.iso_pctl >= 0.90  THEN 'Top 10%'
           ELSE 'Below top 10%'
       END AS risk_band,
       (f.skin_payment > 0) AS bills_skin_substitute
FROM core.mv_features f
JOIN core.dim_provider d USING (npi)
LEFT JOIN core.provider_scores s
       ON s.npi = f.npi AND s.data_year = f.data_year
WHERE f.data_year = 2024;

-- Check 1: row count (expect 1,147,466 = scored 1,147,374 + 92 unscored)
SELECT count(*) AS providers,
       count(*) FILTER (WHERE risk_band = 'Not scored (peer group < 30)') AS unscored
FROM core.v_dash_provider;

-- Check 2: providers per risk band
SELECT risk_band, count(*) AS providers
FROM core.v_dash_provider
GROUP BY risk_band
ORDER BY min(coalesce(iso_pctl, -1)) DESC;