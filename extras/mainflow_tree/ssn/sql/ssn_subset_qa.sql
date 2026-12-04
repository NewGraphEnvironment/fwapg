-- Tests for the SSN subset (ssn_subset.sql), all should return result = t.
-- ssn_build.sh stops before SSNbler if any is f, or if one returns no row.
--
-- The subset is every placed site's path down the tree to the basin's mouth,
-- plus the sibling stubs: every tree segment that flows into a path edge and is
-- not one. With every sibling present, a path edge's share of its node is the
-- same as in the whole tree, so the additive function values SSNbler computes
-- on the subset are the whole tree's (ssn_build.R holds SSNbler's to afv_tree).

SELECT 'every placed site is on a tree segment in the basin' AS test,
  count(*) > 0 AND bool_and(e.linear_feature_id IS NOT NULL) AS result
FROM fwapg.mainflow_tree_ssn_sites s
LEFT JOIN fwapg.mainflow_tree_ssn_edges e
  ON e.linear_feature_id = s.linear_feature_id AND e.role = 'path'
WHERE s.linear_feature_id IS NOT NULL;

-- the completeness the shares depend on, from the geometry: any tree segment
-- whose downstream node is a path edge's upstream node is in the subset
SELECT 'no tree segment outside the subset flows into a path edge' AS test,
  NOT EXISTS (
    SELECT 1
    FROM fwapg.mainflow_tree_ssn_edges p
    INNER JOIN ssn_tree_nodes n ON n.dn_x = p.up_x AND n.dn_y = p.up_y
    LEFT JOIN fwapg.mainflow_tree_ssn_edges e ON e.linear_feature_id = n.linear_feature_id
    WHERE p.role = 'path' AND e.linear_feature_id IS NULL
  ) AS result;

-- the same, from the area build's own routing (sql/mainflow_tree_area.sql): a
-- separate build, by the same 1 cm node rule, so it catches a fault in this
-- file's walk, not one in the rule. A segment routed into a path edge across a gap
-- (by line or junction) is not in the subset: SSNbler sees no node there, and its
-- area is in the path edge's already.
SELECT 'no segment the area build routes into a path edge by node is outside the subset' AS test,
  NOT EXISTS (
    SELECT 1
    FROM fwapg.mainflow_tree_area a
    INNER JOIN fwapg.mainflow_tree_ssn_edges p ON p.linear_feature_id = a.downstream_id AND p.role = 'path'
    LEFT JOIN fwapg.mainflow_tree_ssn_edges e ON e.linear_feature_id = a.linear_feature_id
    WHERE a.downstream_method = 'node' AND e.linear_feature_id IS NULL
  ) AS result;

SELECT 'a stub is a single segment flowing into a path edge' AS test,
  bool_and(d.role = 'path') AS result
FROM fwapg.mainflow_tree_ssn_edges e
INNER JOIN fwapg.mainflow_tree_ssn_edges d ON d.linear_feature_id = e.downstream_id
WHERE e.role = 'stub';

SELECT 'the subset has one outlet' AS test,
  count(*) FILTER (WHERE downstream_id IS NULL) = 1 AS result
FROM fwapg.mainflow_tree_ssn_edges;

SELECT 'no node in the subset is the upstream node of two edges' AS test,
  NOT EXISTS (
    SELECT 1 FROM fwapg.mainflow_tree_ssn_edges
    GROUP BY up_x, up_y HAVING count(*) > 1
  ) AS result;

SELECT 'every subset edge has an area above zero' AS test,
  count(*) > 0 AND bool_and(upstream_area_ha > 0) AS result
FROM fwapg.mainflow_tree_ssn_edges;

-- areas are additive on the tree, so the shares of the edges flowing into one
-- edge sum to 1 only when none of them is missing
SELECT 'the shares at every node of the subset sum to 1' AS test,
  bool_and(abs(total - 1) < 1e-12) AS result
FROM (
  SELECT downstream_id, sum(share) AS total
  FROM fwapg.mainflow_tree_ssn_edges
  WHERE downstream_id IS NOT NULL
  GROUP BY downstream_id
) s;

SELECT 'tree additive function values are in (0, 1], and 1 at the outlet' AS test,
  bool_and(afv_tree > 0 AND afv_tree <= 1)
    AND bool_and(abs(afv_tree - 1) < 1e-12) FILTER (WHERE downstream_id IS NULL) AS result
FROM fwapg.mainflow_tree_ssn_edges;
