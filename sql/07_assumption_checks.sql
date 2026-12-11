\pset pager off

-- Check 1: NPIs whose attributes differ between rows (expect 0)
SELECT count(*) AS npis_with_conflicting_attributes
FROM (
    SELECT rndrng_npi
    FROM staging.phys_svc_raw
    GROUP BY rndrng_npi
    HAVING count(DISTINCT (
        rndrng_prvdr_last_org_name, rndrng_prvdr_first_name, rndrng_prvdr_crdntls,
        rndrng_prvdr_ent_cd, rndrng_prvdr_st1, rndrng_prvdr_city,
        rndrng_prvdr_state_abrvtn, rndrng_prvdr_zip5, rndrng_prvdr_ruca,
        rndrng_prvdr_type, rndrng_prvdr_mdcr_prtcptg_ind
    )) > 1
) x;

-- Check 2: HCPCS codes with more than one description or drug flag (expect 0)
SELECT count(*) AS codes_with_conflicting_descriptions
FROM (
    SELECT hcpcs_cd
    FROM staging.phys_svc_raw
    GROUP BY hcpcs_cd
    HAVING count(DISTINCT hcpcs_desc) > 1
        OR count(DISTINCT hcpcs_drug_ind) > 1
) x;

-- Check 3: duplicate rows at the fact grain (expect 0)
SELECT count(*) AS duplicate_grain_keys
FROM (
    SELECT rndrng_npi, hcpcs_cd, place_of_srvc
    FROM staging.phys_svc_raw
    GROUP BY rndrng_npi, hcpcs_cd, place_of_srvc
    HAVING count(*) > 1
) x;

-- Check 4a: values in the constrained columns
SELECT place_of_srvc, count(*) FROM staging.phys_svc_raw GROUP BY place_of_srvc ORDER BY 2 DESC;
SELECT rndrng_prvdr_ent_cd, count(*) FROM staging.phys_svc_raw GROUP BY rndrng_prvdr_ent_cd ORDER BY 2 DESC;
SELECT length(rndrng_prvdr_state_abrvtn) AS state_len, count(*)
FROM staging.phys_svc_raw GROUP BY length(rndrng_prvdr_state_abrvtn) ORDER BY 2 DESC;

-- Check 4b: missing keys
SELECT count(*) FILTER (WHERE rndrng_npi IS NULL OR rndrng_npi = '') AS missing_npi,
       count(*) FILTER (WHERE hcpcs_cd IS NULL OR hcpcs_cd = '')   AS missing_hcpcs
FROM staging.phys_svc_raw;

-- Check 5: numeric columns containing something that is not a number (expect 0)
SELECT count(*) AS rows_with_non_numeric_values
FROM staging.phys_svc_raw
WHERE tot_benes          !~ '^[0-9]+(\.[0-9]+)?$'
   OR tot_srvcs          !~ '^[0-9]+(\.[0-9]+)?$'
   OR tot_bene_day_srvcs !~ '^[0-9]+(\.[0-9]+)?$'
   OR avg_sbmtd_chrg     !~ '^-?[0-9]+(\.[0-9]+)?$'
   OR avg_mdcr_alowd_amt !~ '^-?[0-9]+(\.[0-9]+)?$'
   OR avg_mdcr_pymt_amt  !~ '^-?[0-9]+(\.[0-9]+)?$'
   OR avg_mdcr_stdzd_amt !~ '^-?[0-9]+(\.[0-9]+)?$';