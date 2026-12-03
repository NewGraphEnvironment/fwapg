-- The search behind case3.sql, and the counts its text quotes. Run by hand
-- (seconds); the extract reads the id fixed in case3.sql.
--
-- 1. What rule 3 (pair_side) gives to side channels, province-wide: land or
--    water (a polygon with a waterbody_key is a piece of a lake or a
--    double-line river), by the edge type of the segment it went to. On
--    2026-12-02: 243 land polygons (38,071 ha), 227 of them to single-line
--    side channels (edge types 1100 and 1150); 1,577 pieces of water (57,789 ha), on
--    construction lines (1300, 1350, 1450, 1475 lake arm).
SELECT (w.waterbody_key <> 0) AS water, s.edge_type, count(*) AS polygons, round(sum(p.area_ha)) AS ha
FROM fwapg.mainflow_tree_area_polygons p
INNER JOIN whse_basemapping.fwa_watersheds_poly w ON w.watershed_feature_id = p.watershed_feature_id
INNER JOIN whse_basemapping.fwa_stream_networks_sp s ON s.linear_feature_id = p.linear_feature_id
WHERE p.method = 'pair_side'
GROUP BY 1, 2
ORDER BY 1, 3 DESC;

-- 2. Land given to a single-line side channel in the 23 groups with mapped
--    floodplain (stac-floodplains-bc, 2026-12-03): 20 polygons, in FRAN, LNTH,
--    LSAL, MCGR, MORR, PCEA, PINE and UFRA; case 3 maps 9964564 (MORR).
SELECT w.watershed_group_code, w.watershed_feature_id, round(p.area_ha::numeric, 1) AS ha, p.linear_feature_id
FROM fwapg.mainflow_tree_area_polygons p
INNER JOIN whse_basemapping.fwa_watersheds_poly w ON w.watershed_feature_id = p.watershed_feature_id
INNER JOIN whse_basemapping.fwa_stream_networks_sp s ON s.linear_feature_id = p.linear_feature_id
WHERE p.method = 'pair_side' AND w.waterbody_key = 0 AND s.edge_type IN (1100, 1150)
  AND w.watershed_group_code IN ('BOWR', 'BULK', 'DUNC', 'FRAN', 'KISP', 'KOTL', 'LARL', 'LCHL', 'LNTH', 'LSAL', 'MCGR', 'MORK',
    'MORR', 'NECR', 'PARS', 'PCEA', 'PINE', 'SLOC', 'TABR', 'THOM', 'UFRA', 'UNTH', 'WILL')
ORDER BY w.watershed_feature_id;
