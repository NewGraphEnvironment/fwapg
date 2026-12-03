-- Case 3: land given to a side channel. Rule 3 (pair_side) gives a polygon to
-- a side channel; province-wide 1,577 of the 1,820 it places are pieces of
-- lakes and double-line rivers on construction lines, and 243 are land
-- (sql/case3_search.sql). In the 23 groups with mapped floodplain
-- (stac-floodplains-bc) 20 land polygons go to single-line side channels, in
-- 8 groups; the case shows one: 9964564 (MORR, 171 ha), given to 139031066 on
-- side channel 360213244.
picked (watershed_feature_id, kind) AS (VALUES (9964564, 'given_to_side_channel')),
view AS (
  SELECT ST_Buffer(ST_Envelope(ST_Collect(w.geom)), 600) AS geom
  FROM whse_basemapping.fwa_watersheds_poly w INNER JOIN picked USING (watershed_feature_id)
),
seg_set AS (
  SELECT s.linear_feature_id, false AS focus
  FROM whse_basemapping.fwa_stream_networks_sp s CROSS JOIN view v
  WHERE s.geom && v.geom AND ST_Intersects(s.geom, v.geom)
),
poly_set AS (
  SELECT w.watershed_feature_id, k.kind IS NOT NULL AS focus, k.kind, NULL::boolean AS moved
  FROM whse_basemapping.fwa_watersheds_poly w CROSS JOIN view v
  LEFT JOIN picked k ON k.watershed_feature_id = w.watershed_feature_id
  WHERE w.geom && v.geom AND ST_Intersects(w.geom, v.geom)
)
