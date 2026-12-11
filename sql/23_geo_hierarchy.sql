\pset pager off

CREATE TABLE IF NOT EXISTS core.dim_geo (
    geo_id    text PRIMARY KEY,
    geo_name  text,
    parent_id text REFERENCES core.dim_geo (geo_id),
    geo_level text
);

INSERT INTO core.dim_geo (geo_id, geo_name, parent_id, geo_level) VALUES
    ('US',   'United States', NULL, 'national'),
    ('R-NE', 'Northeast',     'US', 'region'),
    ('R-MW', 'Midwest',       'US', 'region'),
    ('R-S',  'South',         'US', 'region'),
    ('R-W',  'West',          'US', 'region')
ON CONFLICT DO NOTHING;

-- Census Bureau regions (written from memory; spot-check a few against the Census definition).
INSERT INTO core.dim_geo (geo_id, geo_name, parent_id, geo_level)
SELECT s, s, r, 'state' FROM (VALUES
    ('CT','R-NE'),('ME','R-NE'),('MA','R-NE'),('NH','R-NE'),('RI','R-NE'),('VT','R-NE'),
    ('NJ','R-NE'),('NY','R-NE'),('PA','R-NE'),
    ('IL','R-MW'),('IN','R-MW'),('MI','R-MW'),('OH','R-MW'),('WI','R-MW'),('IA','R-MW'),
    ('KS','R-MW'),('MN','R-MW'),('MO','R-MW'),('NE','R-MW'),('ND','R-MW'),('SD','R-MW'),
    ('DE','R-S'),('DC','R-S'),('FL','R-S'),('GA','R-S'),('MD','R-S'),('NC','R-S'),
    ('SC','R-S'),('VA','R-S'),('WV','R-S'),('AL','R-S'),('KY','R-S'),('MS','R-S'),
    ('TN','R-S'),('AR','R-S'),('LA','R-S'),('OK','R-S'),('TX','R-S'),
    ('AZ','R-W'),('CO','R-W'),('ID','R-W'),('MT','R-W'),('NV','R-W'),('NM','R-W'),
    ('UT','R-W'),('WY','R-W'),('AK','R-W'),('CA','R-W'),('HI','R-W'),('OR','R-W'),('WA','R-W')
) AS v(s, r)
ON CONFLICT DO NOTHING;

-- Check 1: 1 national + 4 regions + 51 states (50 + DC) = 56 nodes
SELECT geo_level, count(*) FROM core.dim_geo GROUP BY geo_level ORDER BY 2;

-- Rollup: walk each state up to its ancestors with a recursive CTE.
WITH RECURSIVE state_totals AS (
    SELECT state::text AS geo_id,
           count(*) AS providers,
           sum(total_payment) AS payment,
           count(*) FILTER (WHERE risk_band IN ('Top 1%', 'Top 5%')) AS top5
    FROM core.v_dash_provider
    GROUP BY state
),
walk AS (
    -- anchor: each state starts at itself
    SELECT g.geo_id AS leaf_id, g.geo_id AS node_id, 0 AS depth
    FROM core.dim_geo g
    WHERE g.geo_level = 'state'
    UNION ALL
    -- recursive step: move from a node to its parent until the root
    SELECT w.leaf_id, g.parent_id, w.depth + 1
    FROM walk w
    JOIN core.dim_geo g ON g.geo_id = w.node_id
    WHERE g.parent_id IS NOT NULL
)
SELECT n.geo_level, n.geo_id,
       count(*)                                         AS states,
       sum(s.providers)                                 AS providers,
       round(sum(s.payment) / 1e9, 2)                   AS payment_billion,
       round(100.0 * sum(s.top5) / sum(s.providers), 2) AS pct_top5
FROM walk w
JOIN core.dim_geo n ON n.geo_id = w.node_id
JOIN state_totals s ON s.geo_id = w.leaf_id
GROUP BY n.geo_level, n.geo_id
ORDER BY CASE n.geo_level WHEN 'national' THEN 1 WHEN 'region' THEN 2 ELSE 3 END,
         payment_billion DESC
LIMIT 12;

-- Check 2: providers whose state is not in the hierarchy (territories, foreign codes)
SELECT state, count(*) AS providers, round(sum(total_payment)) AS payment
FROM core.v_dash_provider
WHERE state::text NOT IN (SELECT geo_id FROM core.dim_geo)
GROUP BY state
ORDER BY providers DESC;