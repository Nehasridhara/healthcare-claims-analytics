-- Creates the staging area. Safe to rerun (IF NOT EXISTS).
CREATE SCHEMA IF NOT EXISTS staging;

CREATE TABLE IF NOT EXISTS staging.leie (
    lastname text, firstname text, midname text, busname text,
    general text, specialty text, upin text, npi text, dob text,
    address text, city text, state text, zip text,
    excltype text, excldate text, reindate text,
    waiverdate text, wvrstate text
);

CREATE TABLE IF NOT EXISTS staging.phys_svc_raw (
    rndrng_npi text,
    rndrng_prvdr_last_org_name text,
    rndrng_prvdr_first_name text,
    rndrng_prvdr_mi text,
    rndrng_prvdr_crdntls text,
    rndrng_prvdr_ent_cd text,
    rndrng_prvdr_st1 text,
    rndrng_prvdr_st2 text,
    rndrng_prvdr_city text,
    rndrng_prvdr_state_abrvtn text,
    rndrng_prvdr_state_fips text,
    rndrng_prvdr_zip5 text,
    rndrng_prvdr_ruca text,
    rndrng_prvdr_ruca_desc text,
    rndrng_prvdr_cntry text,
    rndrng_prvdr_type text,
    rndrng_prvdr_mdcr_prtcptg_ind text,
    hcpcs_cd text,
    hcpcs_desc text,
    hcpcs_drug_ind text,
    place_of_srvc text,
    tot_benes text,
    tot_srvcs text,
    tot_bene_day_srvcs text,
    avg_sbmtd_chrg text,
    avg_mdcr_alowd_amt text,
    avg_mdcr_pymt_amt text,
    avg_mdcr_stdzd_amt text,
    data_year smallint DEFAULT 2024
);