\pset pager off

ALTER TABLE core.dim_procedure ADD COLUMN IF NOT EXISTS product_category text;

-- Rule: description says "square centimeter" AND code is in the Q4 or A2 family.
-- This deliberately leaves out J7336; check the listing below and tell me if it is wrong.
UPDATE core.dim_procedure
SET product_category = CASE
        WHEN hcpcs_desc ILIKE '%square centimeter%'
             AND (hcpcs_cd LIKE 'Q4%' OR hcpcs_cd LIKE 'A2%')
        THEN 'skin_substitute'
        ELSE 'other'
    END;

SELECT product_category, count(*) AS codes
FROM core.dim_procedure GROUP BY product_category;

-- The matches that are NOT in the Q4 family: read these descriptions.
SELECT hcpcs_cd, drug_ind, product_category, left(hcpcs_desc, 75) AS description
FROM core.dim_procedure
WHERE hcpcs_desc ILIKE '%square centimeter%' AND hcpcs_cd NOT LIKE 'Q4%'
ORDER BY hcpcs_cd;