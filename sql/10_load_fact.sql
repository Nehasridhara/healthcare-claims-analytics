\pset pager off

-- Convert text columns to real types. Scientific notation like 9.7e-05 casts fine to numeric.
INSERT INTO core.fact_billing
    (npi, hcpcs_cd, place_of_srvc, data_year, tot_benes, tot_srvcs,
     tot_bene_day_srvcs, avg_sbmtd_chrg, avg_mdcr_alowd_amt,
     avg_mdcr_pymt_amt, avg_mdcr_stdzd_amt)
SELECT rndrng_npi, hcpcs_cd, place_of_srvc, data_year,
       tot_benes::integer, tot_srvcs::numeric, tot_bene_day_srvcs::integer,
       avg_sbmtd_chrg::numeric, avg_mdcr_alowd_amt::numeric,
       avg_mdcr_pymt_amt::numeric, avg_mdcr_stdzd_amt::numeric
FROM staging.phys_svc_raw;

-- Refresh the planner's statistics for the new table.
ANALYZE core.fact_billing;

-- Verify: row count should be 9,781,673.
SELECT count(*) AS fact_rows, round(sum(total_mdcr_pymt)) AS total_payment_2024
FROM core.fact_billing;

-- Reconcile against staging: this must match total_payment_2024 exactly.
SELECT round(sum(tot_srvcs::numeric * avg_mdcr_pymt_amt::numeric)) AS staging_total
FROM staging.phys_svc_raw;