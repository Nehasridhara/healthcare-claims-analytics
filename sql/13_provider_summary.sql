\pset pager off

CREATE MATERIALIZED VIEW IF NOT EXISTS core.mv_provider_year AS
WITH line AS (
    SELECT f.npi, f.data_year, f.hcpcs_cd, p.drug_ind,
           f.tot_benes, f.tot_srvcs, f.total_mdcr_pymt,
           f.tot_srvcs / NULLIF(f.tot_benes, 0) AS srvcs_per_bene
    FROM core.fact_billing f
    JOIN core.dim_procedure p USING (hcpcs_cd)
),
ranked AS (
    SELECT *,
           row_number() OVER (
               PARTITION BY npi, data_year
               ORDER BY total_mdcr_pymt DESC
           ) AS rn
    FROM line
)
SELECT npi,
       data_year,
       sum(total_mdcr_pymt)                                        AS total_payment,
       count(DISTINCT hcpcs_cd)                                    AS n_codes,
       sum(tot_srvcs) FILTER (WHERE drug_ind = 'N')                AS nondrug_services,
       max(srvcs_per_bene) FILTER (WHERE drug_ind = 'N')           AS max_srvcs_per_bene_nondrug,
       max(total_mdcr_pymt) FILTER (WHERE rn = 1)
           / NULLIF(sum(total_mdcr_pymt), 0)                       AS top_line_payment_share
FROM ranked
GROUP BY npi, data_year;

CREATE UNIQUE INDEX IF NOT EXISTS idx_mv_provider_year
    ON core.mv_provider_year (npi, data_year);

ANALYZE core.mv_provider_year;

-- Reconciliation: both must match earlier results.
SELECT count(*) AS providers, round(sum(total_payment)) AS total_payment
FROM core.mv_provider_year;