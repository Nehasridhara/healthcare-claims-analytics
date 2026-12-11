\pset pager off

-- One row per NPI. max() picks one value per column; attributes are identical
-- across a provider's rows (checked), except participation, where 'Y' wins.
-- nullif(x, '') turns empty strings into real NULLs.
INSERT INTO core.dim_provider
    (npi, last_org_name, first_name, credentials, entity_type, street1, city,
     state, zip5, ruca_code, ruca_desc, specialty, medicare_participating)
SELECT rndrng_npi,
       max(nullif(rndrng_prvdr_last_org_name, '')),
       max(nullif(rndrng_prvdr_first_name, '')),
       max(nullif(rndrng_prvdr_crdntls, '')),
       max(rndrng_prvdr_ent_cd),
       max(nullif(rndrng_prvdr_st1, '')),
       max(nullif(rndrng_prvdr_city, '')),
       max(rndrng_prvdr_state_abrvtn),
       max(nullif(rndrng_prvdr_zip5, '')),
       max(nullif(rndrng_prvdr_ruca, '')),
       max(nullif(rndrng_prvdr_ruca_desc, '')),
       max(nullif(rndrng_prvdr_type, '')),
       max(nullif(rndrng_prvdr_mdcr_prtcptg_ind, ''))
FROM staging.phys_svc_raw
GROUP BY rndrng_npi;

INSERT INTO core.dim_procedure (hcpcs_cd, hcpcs_desc, drug_ind)
SELECT hcpcs_cd, max(hcpcs_desc), max(hcpcs_drug_ind)
FROM staging.phys_svc_raw
GROUP BY hcpcs_cd;

-- Only LEIE rows that have an NPI. exclusion_tier is left NULL on purpose:
-- we fill it after verifying the code meanings on OIG's authorities page.
INSERT INTO core.dim_exclusion (npi, excl_type, excl_date, general, specialty, state)
SELECT npi,
       excltype,
       CASE WHEN excldate ~ '^[0-9]{8}$' THEN to_date(excldate, 'YYYYMMDD') END,
       general, specialty, state
FROM staging.leie
WHERE npi <> '0';

-- Row counts to verify against what we already know.
SELECT (SELECT count(*) FROM core.dim_provider)  AS providers,
       (SELECT count(*) FROM core.dim_procedure) AS procedures,
       (SELECT count(*) FROM core.dim_exclusion) AS exclusions;