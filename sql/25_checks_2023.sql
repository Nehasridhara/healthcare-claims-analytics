\pset pager off

-- Check 1: 2023 providers whose identity attributes differ between rows (expect 0)
SELECT count(*) AS npis_with_conflicting_identity_2023
FROM (
    SELECT rndrng_npi
    FROM staging.phys_svc_raw
    WHERE data_year = 2023
    GROUP BY rndrng_npi
    HAVING count(DISTINCT (
        rndrng_prvdr_last_org_name, rndrng_prvdr_first_name, rndrng_prvdr_crdntls,
        rndrng_prvdr_ent_cd, rndrng_prvdr_st1, rndrng_prvdr_city,
        rndrng_prvdr_state_abrvtn, rndrng_prvdr_zip5, rndrng_prvdr_ruca,
        rndrng_prvdr_type
    )) > 1
) x;

-- Check 2: 2023 codes with more than one description or drug flag (expect 0)
SELECT count(*) AS codes_with_conflicts_2023
FROM (
    SELECT hcpcs_cd
    FROM staging.phys_svc_raw
    WHERE data_year = 2023
    GROUP BY hcpcs_cd
    HAVING count(DISTINCT hcpcs_desc) > 1 OR count(DISTINCT hcpcs_drug_ind) > 1
) x;

-- Check 3: duplicate rows at the fact grain in 2023 (expect 0)
SELECT count(*) AS duplicate_grain_keys_2023
FROM (
    SELECT rndrng_npi, hcpcs_cd, place_of_srvc
    FROM staging.phys_svc_raw
    WHERE data_year = 2023
    GROUP BY rndrng_npi, hcpcs_cd, place_of_srvc
    HAVING count(*) > 1
) x;

-- Check 4: constrained columns and missing keys, 2023 only
SELECT place_of_srvc, count(*) FROM staging.phys_svc_raw
WHERE data_year = 2023 GROUP BY place_of_srvc ORDER BY 2 DESC;
SELECT rndrng_prvdr_ent_cd, count(*) FROM staging.phys_svc_raw
WHERE data_year = 2023 GROUP BY rndrng_prvdr_ent_cd ORDER BY 2 DESC;
SELECT length(rndrng_prvdr_state_abrvtn) AS state_len, count(*) FROM staging.phys_svc_raw
WHERE data_year = 2023 GROUP BY 1 ORDER BY 2 DESC;
SELECT count(*) FILTER (WHERE rndrng_npi IS NULL OR rndrng_npi = '') AS missing_npi,
       count(*) FILTER (WHERE hcpcs_cd IS NULL OR hcpcs_cd = '')   AS missing_hcpcs
FROM staging.phys_svc_raw WHERE data_year = 2023;

-- Check 5: non-numeric values in the numeric columns, per year (pattern now allows e-notation)
SELECT data_year, count(*) AS non_numeric_rows
FROM staging.phys_svc_raw
WHERE tot_benes          !~ '^-?[0-9]+(\.[0-9]+)?([eE][-+]?[0-9]+)?$'
   OR tot_srvcs          !~ '^-?[0-9]+(\.[0-9]+)?([eE][-+]?[0-9]+)?$'
   OR tot_bene_day_srvcs !~ '^-?[0-9]+(\.[0-9]+)?([eE][-+]?[0-9]+)?$'
   OR avg_sbmtd_chrg     !~ '^-?[0-9]+(\.[0-9]+)?([eE][-+]?[0-9]+)?$'
   OR avg_mdcr_alowd_amt !~ '^-?[0-9]+(\.[0-9]+)?([eE][-+]?[0-9]+)?$'
   OR avg_mdcr_pymt_amt  !~ '^-?[0-9]+(\.[0-9]+)?([eE][-+]?[0-9]+)?$'
   OR avg_mdcr_stdzd_amt !~ '^-?[0-9]+(\.[0-9]+)?([eE][-+]?[0-9]+)?$'
GROUP BY data_year
ORDER BY data_year;

-- Check 6: what does 2023 add to the existing dimensions?
SELECT count(DISTINCT s.rndrng_npi) AS providers_in_2023,
       count(DISTINCT s.rndrng_npi) FILTER (WHERE NOT EXISTS (
           SELECT 1 FROM core.dim_provider d WHERE d.npi = s.rndrng_npi)) AS new_providers
FROM staging.phys_svc_raw s
WHERE s.data_year = 2023;

SELECT count(DISTINCT s.hcpcs_cd) AS codes_in_2023,
       count(DISTINCT s.hcpcs_cd) FILTER (WHERE NOT EXISTS (
           SELECT 1 FROM core.dim_procedure p WHERE p.hcpcs_cd = s.hcpcs_cd)) AS new_codes
FROM staging.phys_svc_raw s
WHERE s.data_year = 2023;

-- Check 7: for providers in both years, how many changed specialty or state?
WITH s23 AS (
    SELECT DISTINCT rndrng_npi, nullif(rndrng_prvdr_type, '') AS specialty,
           rndrng_prvdr_state_abrvtn AS state
    FROM staging.phys_svc_raw WHERE data_year = 2023
)
SELECT count(*) AS providers_in_both_years,
       count(*) FILTER (WHERE s23.specialty IS DISTINCT FROM d.specialty) AS specialty_changed,
       count(*) FILTER (WHERE s23.state::text IS DISTINCT FROM d.state::text) AS state_changed
FROM s23
JOIN core.dim_provider d ON d.npi = s23.rndrng_npi;

-- Check 8: codes in both years whose description or drug flag changed
WITH c23 AS (
    SELECT DISTINCT hcpcs_cd, hcpcs_desc, hcpcs_drug_ind
    FROM staging.phys_svc_raw WHERE data_year = 2023
)
SELECT count(*) AS codes_in_both_years,
       count(*) FILTER (WHERE c23.hcpcs_desc IS DISTINCT FROM p.hcpcs_desc)       AS description_changed,
       count(*) FILTER (WHERE c23.hcpcs_drug_ind IS DISTINCT FROM p.drug_ind::text) AS drug_flag_changed
FROM c23
JOIN core.dim_procedure p USING (hcpcs_cd);