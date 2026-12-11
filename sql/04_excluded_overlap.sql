\pset pager off

-- Excluded providers that appear in CMS 2024, grouped by exclusion year.
WITH matched AS (
    SELECT DISTINCT l.npi, l.excltype, l.excldate, l.reindate
    FROM staging.leie l
    WHERE l.npi <> '0'
      AND EXISTS (
          SELECT 1 FROM staging.phys_svc_raw c
          WHERE c.rndrng_npi = l.npi
      )
)
SELECT left(excldate, 4) AS exclusion_year,
       count(*) AS providers,
       count(*) FILTER (WHERE reindate <> '0') AS reinstated
FROM matched
GROUP BY left(excldate, 4)
ORDER BY exclusion_year;