\pset pager off

CREATE SCHEMA IF NOT EXISTS core;

CREATE TABLE IF NOT EXISTS core.dim_provider (
    npi                 text PRIMARY KEY,
    last_org_name       text,
    first_name          text,
    credentials         text,
    entity_type         char(1) CHECK (entity_type IN ('I', 'O')),
    street1             text,
    city                text,
    state               char(2),
    zip5                text,
    ruca_code           text,
    ruca_desc           text,
    specialty           text,
    medicare_participating char(1)
);

CREATE TABLE IF NOT EXISTS core.dim_procedure (
    hcpcs_cd    text PRIMARY KEY,
    hcpcs_desc  text,
    drug_ind    char(1)
);

CREATE TABLE IF NOT EXISTS core.dim_exclusion (
    exclusion_id   bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    npi            text NOT NULL,
    excl_type      text,
    excl_date      date,
    general        text,
    specialty      text,
    state          text,
    exclusion_tier text
);

CREATE TABLE IF NOT EXISTS core.fact_billing (
    npi                text    NOT NULL REFERENCES core.dim_provider (npi),
    hcpcs_cd           text    NOT NULL REFERENCES core.dim_procedure (hcpcs_cd),
    place_of_srvc      char(1) NOT NULL CHECK (place_of_srvc IN ('F', 'O')),
    data_year          smallint NOT NULL,
    tot_benes          integer,
    tot_srvcs          numeric,
    tot_bene_day_srvcs integer,
    avg_sbmtd_chrg     numeric,
    avg_mdcr_alowd_amt numeric,
    avg_mdcr_pymt_amt  numeric,
    avg_mdcr_stdzd_amt numeric,
    total_mdcr_pymt    numeric GENERATED ALWAYS AS (tot_srvcs * avg_mdcr_pymt_amt) STORED,
    PRIMARY KEY (npi, hcpcs_cd, place_of_srvc, data_year)
);