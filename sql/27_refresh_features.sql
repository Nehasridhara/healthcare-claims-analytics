\pset pager off

REFRESH MATERIALIZED VIEW core.mv_features;
ANALYZE core.mv_features;

-- Check: per-year coverage and the three-way payment split reconciling to the total.
SELECT data_year,
       count(*)                         AS scored,
       count(*) FILTER (WHERE peer_n < 30) AS small_peer_groups,
       round(sum(total_payment))        AS total_payment,
       round(sum(skin_payment + drug_payment + service_payment)) AS parts_sum
FROM core.mv_features
GROUP BY data_year
ORDER BY data_year;