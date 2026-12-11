\pset pager off

CREATE INDEX IF NOT EXISTS idx_fact_hcpcs
    ON core.fact_billing (hcpcs_cd);

CREATE INDEX IF NOT EXISTS idx_provider_state_specialty
    ON core.dim_provider (state, specialty);

CREATE INDEX IF NOT EXISTS idx_exclusion_npi
    ON core.dim_exclusion (npi);

ANALYZE core.fact_billing;
ANALYZE core.dim_provider;
ANALYZE core.dim_exclusion;