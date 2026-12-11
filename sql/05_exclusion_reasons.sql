\pset pager off

-- Exclusion reason codes among the providers who appear in CMS 2024.
WITH matched AS (
    SELECT DISTINCT l.npi, l.excltype
    FROM staging.leie l
    WHERE l.npi <> '0'
      AND EXISTS (
          SELECT 1 FROM staging.phys_svc_raw c
          WHERE c.rndrng_npi = l.npi
      )
)
SELECT excltype, count(*) AS providers
FROM matched
GROUP BY excltype
ORDER BY providers DESC;