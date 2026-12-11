-- ALREADY RUN on 2026-11-22. DO NOT RUN AGAIN: loading twice would duplicate every row.

-- Load LEIE (84,224 rows)
\copy staging.leie FROM 'C:/Users/nehas/projects/healthcare-claims-analytics/data/raw/leie.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

-- Load CMS 2024 (9,781,673 rows). This must stay on ONE line.
\copy staging.phys_svc_raw (rndrng_npi, rndrng_prvdr_last_org_name, rndrng_prvdr_first_name, rndrng_prvdr_mi, rndrng_prvdr_crdntls, rndrng_prvdr_ent_cd, rndrng_prvdr_st1, rndrng_prvdr_st2, rndrng_prvdr_city, rndrng_prvdr_state_abrvtn, rndrng_prvdr_state_fips, rndrng_prvdr_zip5, rndrng_prvdr_ruca, rndrng_prvdr_ruca_desc, rndrng_prvdr_cntry, rndrng_prvdr_type, rndrng_prvdr_mdcr_prtcptg_ind, hcpcs_cd, hcpcs_desc, hcpcs_drug_ind, place_of_srvc, tot_benes, tot_srvcs, tot_bene_day_srvcs, avg_sbmtd_chrg, avg_mdcr_alowd_amt, avg_mdcr_pymt_amt, avg_mdcr_stdzd_amt) FROM 'C:/Users/nehas/projects/healthcare-claims-analytics/data/raw/phys_svc_2024.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')