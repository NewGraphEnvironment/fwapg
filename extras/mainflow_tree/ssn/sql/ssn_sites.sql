-- Checks on the sites an SSN object is built for (fwapg.mainflow_tree_ssn_sites,
-- loaded by ssn_build.sh from wet's logger registry), all should return result =
-- t. Run with -v wscode=<basin watershed code>. A site wet left unplaced
-- (linear_feature_id NULL) is reported by ssn_build.sh, never placed here.

SELECT 'there are placed sites' AS test,
  count(*) FILTER (WHERE linear_feature_id IS NOT NULL) > 0 AS result
FROM fwapg.mainflow_tree_ssn_sites;

SELECT 'every placed site is on a tree segment' AS test,
  bool_and(t.linear_feature_id IS NOT NULL) AS result
FROM fwapg.mainflow_tree_ssn_sites s
LEFT JOIN whse_basemapping.fwa_stream_networks_mainflow_tree t ON t.linear_feature_id = s.linear_feature_id
WHERE s.linear_feature_id IS NOT NULL;

SELECT 'every placed site is in the basin' AS test,
  bool_and(n.wscode_ltree <@ :'wscode'::ltree) AS result
FROM fwapg.mainflow_tree_ssn_sites s
INNER JOIN whse_basemapping.fwa_stream_networks_sp n ON n.linear_feature_id = s.linear_feature_id;

-- wet places a site within 103 m of its stream (nhg_15053907_placement.csv); a
-- site farther than that from its segment was placed on a segment that moved
SELECT 'every placed site is within 150 m of its segment' AS test,
  bool_and(ST_Distance(n.geom, ST_Transform(ST_SetSRID(ST_MakePoint(s.lon, s.lat), 4326), 3005)) < 150) AS result
FROM fwapg.mainflow_tree_ssn_sites s
INNER JOIN whse_basemapping.fwa_stream_networks_sp n ON n.linear_feature_id = s.linear_feature_id;
