-- The outlets SSNbler should find in one subset of the main-flow tree, counted
-- from the geometry as qa_topology.sql counts nodes: segment ends snapped to
-- 1 cm, a segment's start its downstream node. Run by ssnbler_sweep.sh, once per
-- subset, in one session (the temporary table sweep_nodes is built once):
--
--   psql -v name=sw_ltre -v wscode=- -v grp=LTRE -f sql/ssnbler_outlets.sql
--
-- :wscode is a watershed code or - (no code filter); :grp a watershed group code
-- or - (every group). Prints one tab-separated row:
--
--   name lines outlets outlet_segments onward edge dead_end cut_off no_parent near_1m
--
-- outlets: distinct downstream nodes of subset segments that are no subset
-- segment's upstream node (SSNbler counts nodes; two segments ending at one such
-- node would be a convergence, so outlet_segments > outlets predicts an error).
-- Each outlet segment gets one class: onward (its node is the upstream node of a
-- tree segment outside the subset: the water goes on into the tree), dead_end,
-- cut_off or no_parent (fwapg.mainflow_tree_qa), or edge (none of these: a mouth
-- at BC's edge). near_1m: outlet nodes with another subset segment end within
-- 1 m in another cell, which SSNbler's 1 m topo_tolerance could read as an
-- unsnapped node instead of an outlet.

\set ON_ERROR_STOP on

SELECT to_regclass('pg_temp.sweep_nodes') IS NULL AS need_nodes \gset
\if :need_nodes
CREATE TEMPORARY TABLE sweep_nodes AS
SELECT
  t.linear_feature_id,
  t.watershed_group_code AS grp,
  s.wscode_ltree,
  round(ST_X(ST_StartPoint(s.geom)) * 100)::bigint AS dn_x,
  round(ST_Y(ST_StartPoint(s.geom)) * 100)::bigint AS dn_y,
  round(ST_X(ST_EndPoint(s.geom)) * 100)::bigint AS up_x,
  round(ST_Y(ST_EndPoint(s.geom)) * 100)::bigint AS up_y
FROM whse_basemapping.fwa_stream_networks_mainflow_tree t
INNER JOIN whse_basemapping.fwa_stream_networks_sp s ON s.linear_feature_id = t.linear_feature_id;
CREATE INDEX ON sweep_nodes (grp);
CREATE INDEX ON sweep_nodes USING gist (wscode_ltree);
CREATE INDEX ON sweep_nodes (up_x, up_y);
ANALYZE sweep_nodes;
\endif

DROP TABLE IF EXISTS sweep_sub;
CREATE TEMPORARY TABLE sweep_sub AS
SELECT n.*
FROM sweep_nodes n
WHERE (:'wscode' = '-' OR n.wscode_ltree <@ text2ltree(:'wscode'))
AND (:'grp' = '-' OR n.grp = :'grp');
CREATE INDEX ON sweep_sub (up_x, up_y);
CREATE INDEX ON sweep_sub (linear_feature_id);
ANALYZE sweep_sub;

WITH outlet AS (
  SELECT o.*
  FROM sweep_sub o
  WHERE NOT EXISTS (SELECT 1 FROM sweep_sub u WHERE u.up_x = o.dn_x AND u.up_y = o.dn_y)
),
classed AS (
  SELECT
    o.*,
    CASE
      WHEN EXISTS (SELECT 1 FROM sweep_nodes u WHERE u.up_x = o.dn_x AND u.up_y = o.dn_y) THEN 'onward'
      ELSE coalesce((SELECT q.kind FROM fwapg.mainflow_tree_qa q WHERE q.linear_feature_id = o.linear_feature_id
                     AND q.kind IN ('dead_end', 'cut_off', 'no_parent') LIMIT 1), 'edge')
    END AS class
  FROM outlet o
),
near AS (
  -- the ends of other subset segments within 1 m of an outlet node, in another
  -- cell; found through the network's spatial index, then kept if in the subset
  SELECT DISTINCT o.dn_x, o.dn_y
  FROM outlet o
  INNER JOIN whse_basemapping.fwa_stream_networks_sp so ON so.linear_feature_id = o.linear_feature_id
  INNER JOIN whse_basemapping.fwa_stream_networks_sp se
    ON ST_DWithin(ST_StartPoint(so.geom), se.geom, 1) AND se.linear_feature_id <> o.linear_feature_id
  INNER JOIN sweep_sub e ON e.linear_feature_id = se.linear_feature_id
  WHERE (ST_DWithin(ST_StartPoint(so.geom), ST_StartPoint(se.geom), 1) AND (e.dn_x, e.dn_y) <> (o.dn_x, o.dn_y))
  OR (ST_DWithin(ST_StartPoint(so.geom), ST_EndPoint(se.geom), 1) AND (e.up_x, e.up_y) <> (o.dn_x, o.dn_y))
)
SELECT
  :'name' AS name,
  (SELECT count(*) FROM sweep_sub) AS lines,
  (SELECT count(DISTINCT (dn_x, dn_y)) FROM outlet) AS outlets,
  count(*) AS outlet_segments,
  count(*) FILTER (WHERE class = 'onward') AS onward,
  count(*) FILTER (WHERE class = 'edge') AS edge,
  count(*) FILTER (WHERE class = 'dead_end') AS dead_end,
  count(*) FILTER (WHERE class = 'cut_off') AS cut_off,
  count(*) FILTER (WHERE class = 'no_parent') AS no_parent,
  (SELECT count(*) FROM near) AS near_1m
FROM classed;
