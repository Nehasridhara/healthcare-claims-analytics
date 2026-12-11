\pset pager off

CREATE MATERIALIZED VIEW IF NOT EXISTS core.mv_peer_scores AS
WITH base AS (
    SELECT m.npi, m.data_year, p.specialty, p.state,
           m.total_payment, m.n_codes,
           m.max_srvcs_per_bene_nondrug AS srvcs_per_bene,
           m.top_line_payment_share,
           ln(m.total_payment)          AS ln_payment
    FROM core.mv_provider_year m
    JOIN core.dim_provider p USING (npi)
    WHERE p.entity_type = 'I'
      AND p.specialty IS NOT NULL
      AND m.total_payment > 0
)
SELECT npi, data_year, specialty, state,
       total_payment, n_codes, srvcs_per_bene, top_line_payment_share,
       count(*) OVER w                                           AS peer_n,
       percent_rank() OVER (w ORDER BY total_payment)            AS pctl_payment,
       (ln_payment - avg(ln_payment) OVER w)
           / NULLIF(stddev_samp(ln_payment) OVER w, 0)           AS z_ln_payment,
       CASE WHEN srvcs_per_bene IS NOT NULL THEN
            percent_rank() OVER (
                PARTITION BY specialty, data_year, (srvcs_per_bene IS NULL)
                ORDER BY srvcs_per_bene)
       END                                                       AS pctl_srvcs_per_bene,
       percent_rank() OVER (w ORDER BY top_line_payment_share)   AS pctl_top_line_share
FROM base
WINDOW w AS (PARTITION BY specialty, data_year);

CREATE UNIQUE INDEX IF NOT EXISTS idx_peer_scores_pk
    ON core.mv_peer_scores (npi, data_year);
CREATE INDEX IF NOT EXISTS idx_peer_scores_specialty
    ON core.mv_peer_scores (specialty, data_year);
ANALYZE core.mv_peer_scores;

-- Check 1: coverage
SELECT count(*)                           AS scored_providers,
       count(DISTINCT specialty)          AS specialties,
       count(*) FILTER (WHERE peer_n < 30) AS in_small_peer_groups
FROM core.mv_peer_scores;

-- Check 2: z-scores are computed within each group, so overall mean ~0 and sd ~1
SELECT round(avg(z_ln_payment)::numeric, 3)         AS mean_z,
       round(stddev_samp(z_ln_payment)::numeric, 3) AS sd_z
FROM core.mv_peer_scores
WHERE peer_n >= 30;

-- Check 3: ten highest z-scores (no names: a high score is not an accusation)
SELECT npi, specialty, state, round(total_payment) AS total_payment, peer_n,
       round(z_ln_payment::numeric, 2) AS z
FROM core.mv_peer_scores
WHERE peer_n >= 30
ORDER BY z_ln_payment DESC
LIMIT 10;