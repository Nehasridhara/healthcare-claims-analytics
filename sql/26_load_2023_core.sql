\pset pager off

-- 1. Providers that billed in 2023 but not 2024: attributes from their 2023 rows.
INSERT INTO core.dim_provider
    (npi, last_org_name, first_name, credentials, entity_type, street1, city,
     state, zip5, ruca_code, ruca_desc, specialty, medicare_participating)
SELECT s.rndrng_npi,
       max(nullif(s.rndrng_prvdr_last_org_name, '')),
       max(nullif(s.rndrng_prvdr_first_name, '')),
       max(nullif(s.rndrng_prvdr_crdntls, '')),
       max(s.rndrng_prvdr_ent_cd),
       max(nullif(s.rndrng_prvdr_st1, '')),
       max(nullif(s.rndrng_prvdr_city, '')),
       max(s.rndrng_prvdr_state_abrvtn),
       max(nullif(s.rndrng_prvdr_zip5, '')),
       max(nullif(s.rndrng_prvdr_ruca, '')),
       max(nullif(s.rndrng_prvdr_ruca_desc, '')),
       max(nullif(s.rndrng_prvdr_type, '')),
       max(nullif(s.rndrng_prvdr_mdcr_prtcptg_ind, ''))
FROM staging.phys_svc_raw s
WHERE s.data_year = 2023
  AND NOT EXISTS (SELECT 1 FROM core.dim_provider d WHERE d.npi = s.rndrng_npi)
GROUP BY s.rndrng_npi;

-- 2. Codes that appear only in 2023.
INSERT INTO core.dim_procedure (hcpcs_cd, hcpcs_desc, drug_ind)
SELECT s.hcpcs_cd, max(s.hcpcs_desc), max(s.hcpcs_drug_ind)
FROM staging.phys_svc_raw s
WHERE s.data_year = 2023
  AND NOT EXISTS (SELECT 1 FROM core.dim_procedure p WHERE p.hcpcs_cd = s.hcpcs_cd)
GROUP BY s.hcpcs_cd;

-- 3. Classify the new codes with the SAME rule used before (only rows still NULL).
UPDATE core.dim_procedure
SET product_category = CASE
        WHEN hcpcs_desc ILIKE '%square centimeter%'
             AND (hcpcs_cd LIKE 'Q4%' OR hcpcs_cd LIKE 'A2%')
        THEN 'skin_substitute'
        ELSE 'other'
    END
WHERE product_category IS NULL;

-- 4. Load the 2023 facts (one statement: all or nothing).
INSERT INTO core.fact_billing
    (npi, hcpcs_cd, place_of_srvc, data_year, tot_benes, tot_srvcs,
     tot_bene_day_srvcs, avg_sbmtd_chrg, avg_mdcr_alowd_amt,
     avg_mdcr_pymt_amt, avg_mdcr_stdzd_amt)
SELECT rndrng_npi, hcpcs_cd, place_of_srvc, data_year,
       tot_benes::integer, tot_srvcs::numeric, tot_bene_day_srvcs::integer,
       avg_sbmtd_chrg::numeric, avg_mdcr_alowd_amt::numeric,
       avg_mdcr_pymt_amt::numeric, avg_mdcr_stdzd_amt::numeric
FROM staging.phys_svc_raw
WHERE data_year = 2023;

ANALYZE core.dim_provider;
ANALYZE core.dim_procedure;
ANALYZE core.fact_billing;

-- Check 1: dimension sizes (expect 1,311,175 providers and 6,911 codes)
SELECT (SELECT count(*) FROM core.dim_provider)  AS providers,
       (SELECT count(*) FROM core.dim_procedure) AS procedures,
       (SELECT count(*) FROM core.dim_procedure WHERE product_category IS NULL) AS unclassified_codes;

-- Check 2: fact table by year
SELECT data_year, count(*) AS fact_rows, round(sum(total_mdcr_pymt)) AS fact_payment
FROM core.fact_billing GROUP BY data_year ORDER BY data_year;

-- Check 3: the same totals computed independently from staging (must match Check 2)
SELECT data_year, count(*) AS staging_rows,
       round(sum(tot_srvcs::numeric * avg_mdcr_pymt_amt::numeric)) AS staging_payment
FROM staging.phys_svc_raw GROUP BY data_year ORDER BY data_year;