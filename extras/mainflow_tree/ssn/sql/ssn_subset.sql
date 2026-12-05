-- The tree subset an SSN object is built on (NewGraphEnvironment/fwapg#62): every
-- placed site's path down the tree to the basin's mouth, plus the sibling stubs,
-- the tree segments that flow into a path edge and are not one. Run with
-- -v wscode=<basin watershed code>, after fwapg.mainflow_tree_ssn_sites is
-- loaded, and in the same session as ssn_subset_qa.sql, which reads
-- ssn_tree_nodes.
--
-- Nodes are segment ends snapped to 1 cm, as sql/qa_topology.sql joins them: FWA
-- digitizes from the downstream end, so a segment's start is its downstream node
-- (dn) and its end its upstream node (up). The tree does not split, so each
-- segment flows into at most one other, the one whose upstream node is its
-- downstream node.
--
-- A segment's share is its upstream area over the summed area of every tree
-- segment flowing into the same segment, counted over the whole tree, not the
-- subset; its additive function value (afv_tree) is its share times the value of
-- the segment below, 1 at the basin's mouth. The path stops at the mouth: the
-- lowest path edge in the basin is the subset's outlet, whatever the tree holds
-- below it.

CREATE TEMPORARY TABLE ssn_tree_nodes AS
SELECT
  t.linear_feature_id,
  t.upstream_area_ha,
  s.wscode_ltree <@ :'wscode'::ltree AS in_basin,
  round(ST_X(ST_StartPoint(s.geom)) * 100)::bigint AS dn_x,
  round(ST_Y(ST_StartPoint(s.geom)) * 100)::bigint AS dn_y,
  round(ST_X(ST_EndPoint(s.geom)) * 100)::bigint AS up_x,
  round(ST_Y(ST_EndPoint(s.geom)) * 100)::bigint AS up_y
FROM whse_basemapping.fwa_stream_networks_mainflow_tree t
INNER JOIN whse_basemapping.fwa_stream_networks_sp s ON s.linear_feature_id = t.linear_feature_id;

CREATE INDEX ON ssn_tree_nodes (linear_feature_id);
CREATE INDEX ON ssn_tree_nodes (up_x, up_y);
CREATE INDEX ON ssn_tree_nodes (dn_x, dn_y);
ANALYZE ssn_tree_nodes;

DROP TABLE IF EXISTS fwapg.mainflow_tree_ssn_edges;

CREATE TABLE fwapg.mainflow_tree_ssn_edges AS
WITH RECURSIVE path AS (
  SELECT n.linear_feature_id, n.dn_x, n.dn_y
  FROM fwapg.mainflow_tree_ssn_sites s
  INNER JOIN ssn_tree_nodes n ON n.linear_feature_id = s.linear_feature_id
  WHERE n.in_basin
  UNION
  SELECT d.linear_feature_id, d.dn_x, d.dn_y
  FROM path p
  INNER JOIN ssn_tree_nodes d ON d.up_x = p.dn_x AND d.up_y = p.dn_y
  WHERE d.in_basin
),
stubs AS (
  SELECT DISTINCT n.linear_feature_id
  FROM path p
  INNER JOIN ssn_tree_nodes pn ON pn.linear_feature_id = p.linear_feature_id
  INNER JOIN ssn_tree_nodes n ON n.dn_x = pn.up_x AND n.dn_y = pn.up_y
  WHERE n.linear_feature_id NOT IN (SELECT linear_feature_id FROM path)
),
edges AS (
  SELECT DISTINCT linear_feature_id, 'path' AS role FROM path
  UNION ALL
  SELECT linear_feature_id, 'stub' FROM stubs
)
SELECT
  e.linear_feature_id,
  e.role,
  n.dn_x, n.dn_y, n.up_x, n.up_y,
  n.upstream_area_ha,
  -- the path edge below; NULL at the basin's mouth
  (SELECT d.linear_feature_id
   FROM ssn_tree_nodes d
   INNER JOIN path p ON p.linear_feature_id = d.linear_feature_id
   WHERE d.up_x = n.dn_x AND d.up_y = n.dn_y) AS downstream_id,
  NULL::double precision AS share,
  NULL::double precision AS afv_tree
FROM edges e
INNER JOIN ssn_tree_nodes n ON n.linear_feature_id = e.linear_feature_id;

ALTER TABLE fwapg.mainflow_tree_ssn_edges ADD PRIMARY KEY (linear_feature_id);

-- shares over the whole tree: every tree segment whose downstream node is the
-- same as this one's, in the subset or not
UPDATE fwapg.mainflow_tree_ssn_edges e
SET share = CASE WHEN e.downstream_id IS NULL THEN 1 ELSE e.upstream_area_ha / (
  SELECT sum(n.upstream_area_ha)
  FROM ssn_tree_nodes n
  WHERE n.dn_x = e.dn_x AND n.dn_y = e.dn_y
) END;

WITH RECURSIVE afv AS (
  SELECT linear_feature_id, share AS afv
  FROM fwapg.mainflow_tree_ssn_edges
  WHERE downstream_id IS NULL
  UNION ALL
  SELECT e.linear_feature_id, a.afv * e.share
  FROM afv a
  INNER JOIN fwapg.mainflow_tree_ssn_edges e ON e.downstream_id = a.linear_feature_id
)
UPDATE fwapg.mainflow_tree_ssn_edges e
SET afv_tree = a.afv
FROM afv a
WHERE a.linear_feature_id = e.linear_feature_id;
