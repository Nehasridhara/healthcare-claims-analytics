\pset pager off

-- Table sizes
SELECT pg_size_pretty(pg_total_relation_size('core.fact_billing')) AS fact_total_size,
       pg_size_pretty(pg_relation_size('core.fact_billing'))       AS fact_table_only,
       pg_size_pretty(pg_indexes_size('core.fact_billing'))        AS fact_indexes;

-- Q1: no index helps (PK starts with npi)
EXPLAIN (ANALYZE)
SELECT count(*), sum(total_mdcr_pymt)
FROM core.fact_billing
WHERE hcpcs_cd = '99221';

-- Q2: no index on state/specialty
EXPLAIN (ANALYZE)
SELECT count(*)
FROM core.dim_provider
WHERE state = 'NJ' AND specialty = 'Cardiology';

-- Q3: control, PK index should be used
EXPLAIN (ANALYZE)
SELECT count(*), sum(total_mdcr_pymt)
FROM core.fact_billing
WHERE npi = '1003000126';