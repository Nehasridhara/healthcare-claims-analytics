\pset pager off

-- Part 1: for the 513 conflicting NPIs, which columns actually differ?
-- coalesce(col, '') treats NULL and empty string as the same value.
WITH conflicting AS (
    SELECT rndrng_npi,
           count(DISTINCT coalesce(rndrng_prvdr_last_org_name, '')) AS n_last,
           count(DISTINCT coalesce(rndrng_prvdr_first_name, ''))    AS n_first,
           count(DISTINCT coalesce(rndrng_prvdr_crdntls, ''))       AS n_cred,
           count(DISTINCT coalesce(rndrng_prvdr_ent_cd, ''))        AS n_ent,
           count(DISTINCT coalesce(rndrng_prvdr_st1, ''))           AS n_st1,
           count(DISTINCT coalesce(rndrng_prvdr_city, ''))          AS n_city,
           count(DISTINCT coalesce(rndrng_prvdr_state_abrvtn, ''))  AS n_state,
           count(DISTINCT coalesce(rndrng_prvdr_zip5, ''))          AS n_zip,
           count(DISTINCT coalesce(rndrng_prvdr_ruca, ''))          AS n_ruca,
           count(DISTINCT coalesce(rndrng_prvdr_type, ''))          AS n_type,
           count(DISTINCT coalesce(rndrng_prvdr_mdcr_prtcptg_ind, '')) AS n_part
    FROM staging.phys_svc_raw
    GROUP BY rndrng_npi
    HAVING count(DISTINCT (
        rndrng_prvdr_last_org_name, rndrng_prvdr_first_name, rndrng_prvdr_crdntls,
        rndrng_prvdr_ent_cd, rndrng_prvdr_st1, rndrng_prvdr_city,
        rndrng_prvdr_state_abrvtn, rndrng_prvdr_zip5, rndrng_prvdr_ruca,
        rndrng_prvdr_type, rndrng_prvdr_mdcr_prtcptg_ind
    )) > 1
)
SELECT count(*)                         AS conflicting_npis,
       count(*) FILTER (WHERE n_last  > 1) AS last_name_differs,
       count(*) FILTER (WHERE n_first > 1) AS first_name_differs,
       count(*) FILTER (WHERE n_cred  > 1) AS credentials_differ,
       count(*) FILTER (WHERE n_ent   > 1) AS entity_type_differs,
       count(*) FILTER (WHERE n_st1   > 1) AS street_differs,
       count(*) FILTER (WHERE n_city  > 1) AS city_differs,
       count(*) FILTER (WHERE n_state > 1) AS state_differs,
       count(*) FILTER (WHERE n_zip   > 1) AS zip_differs,
       count(*) FILTER (WHERE n_ruca  > 1) AS ruca_differs,
       count(*) FILTER (WHERE n_type  > 1) AS specialty_differs,
       count(*) FILTER (WHERE n_part  > 1) AS participation_differs
FROM conflicting;

-- Part 2: look at a few of them directly.
WITH sample AS (
    SELECT rndrng_npi
    FROM staging.phys_svc_raw
    GROUP BY rndrng_npi
    HAVING count(DISTINCT (
        rndrng_prvdr_last_org_name, rndrng_prvdr_first_name, rndrng_prvdr_crdntls,
        rndrng_prvdr_ent_cd, rndrng_prvdr_st1, rndrng_prvdr_city,
        rndrng_prvdr_state_abrvtn, rndrng_prvdr_zip5, rndrng_prvdr_ruca,
        rndrng_prvdr_type, rndrng_prvdr_mdcr_prtcptg_ind
    )) > 1
    LIMIT 5
)
SELECT DISTINCT rndrng_npi, rndrng_prvdr_last_org_name, rndrng_prvdr_first_name,
       rndrng_prvdr_crdntls, rndrng_prvdr_st1, rndrng_prvdr_city,
       rndrng_prvdr_state_abrvtn, rndrng_prvdr_zip5, rndrng_prvdr_type,
       rndrng_prvdr_mdcr_prtcptg_ind
FROM staging.phys_svc_raw
WHERE rndrng_npi IN (SELECT rndrng_npi FROM sample)
ORDER BY rndrng_npi, rndrng_prvdr_st1;

-- Part 3: the 6 rows with non-numeric values.
SELECT rndrng_npi, hcpcs_cd, tot_benes, tot_srvcs, tot_bene_day_srvcs,
       avg_sbmtd_chrg, avg_mdcr_alowd_amt, avg_mdcr_pymt_amt, avg_mdcr_stdzd_amt
FROM staging.phys_svc_raw
WHERE tot_benes          !~ '^[0-9]+(\.[0-9]+)?$'
   OR tot_srvcs          !~ '^[0-9]+(\.[0-9]+)?$'
   OR tot_bene_day_srvcs !~ '^[0-9]+(\.[0-9]+)?$'
   OR avg_sbmtd_chrg     !~ '^-?[0-9]+(\.[0-9]+)?$'
   OR avg_mdcr_alowd_amt !~ '^-?[0-9]+(\.[0-9]+)?$'
   OR avg_mdcr_pymt_amt  !~ '^-?[0-9]+(\.[0-9]+)?$'
   OR avg_mdcr_stdzd_amt !~ '^-?[0-9]+(\.[0-9]+)?$';