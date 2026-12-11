\pset pager off
-- Check 1: do values sit in the right columns, and is data_year set?
SELECT rndrng_npi, rndrng_prvdr_last_org_name, rndrng_prvdr_type, hcpcs_cd,
       place_of_srvc, tot_benes, tot_srvcs, avg_mdcr_pymt_amt, data_year
FROM staging.phys_svc_raw
LIMIT 3;

-- Check 2: how many distinct providers?
SELECT count(DISTINCT rndrng_npi) AS providers
FROM staging.phys_svc_raw;

-- Check 3: how many excluded NPIs appear in the billing data?
SELECT count(*) AS excluded_npis_in_cms
FROM (SELECT DISTINCT npi FROM staging.leie WHERE npi <> '0') l
WHERE EXISTS (
    SELECT 1 FROM staging.phys_svc_raw c
    WHERE c.rndrng_npi = l.npi
);