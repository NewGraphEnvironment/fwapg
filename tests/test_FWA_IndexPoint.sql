-- very basic FWA_IndexPoint tests, all should return result=t

-- simple closest stream
SELECT gnis_name = 'Bowker Creek' as result
FROM postgisftw.FWA_IndexPoint(1199447.0, 383113.0, 3005);

-- geometry form of function
SELECT gnis_name = 'Bowker Creek' as result
FROM FWA_IndexPoint(ST_SetSRID(ST_MakePoint(1199447.0, 383113.0), 3005));

-- outside BC
SELECT bc_ind = 'f' as result
FROM postgisftw.FWA_IndexPoint(1263072, 447879, 3005);

-- return up to 10 streams within 1km - 4 results in this case
SELECT COUNT(*) = 4 as result
FROM postgisftw.FWA_IndexPoint(1184984, 421568, 3005, 1000, 10);

-- try something really close
SELECT distance_to_stream < 1 as result
FROM postgisftw.FWA_IndexPoint(1179988, 407541, 3005);

-- try a UTMZ10 point
SELECT gnis_name = 'Shawnigan Creek' as result
FROM postgisftw.FWA_IndexPoint(458696, 5389371, 26910);

-- Teanook Lake is disconnected, ensure it is returned
SELECT blue_line_key = 354094227 as result
FROM postgisftw.FWA_IndexPoint(1184392,389012, 3005, 300, 3)
limit 1;

-- a point whose nearest point on two segments of one stream is the vertex they
-- share: take the segment starting at the vertex (here the segment above a tributary)
SELECT (
  SELECT linear_feature_id
  FROM postgisftw.FWA_IndexPoint(-126.697631836, 55.4265403748, 4326, 5000, 5)
  WHERE blue_line_key = 360886970
) = 5086970 as result;

SELECT (
  SELECT linear_feature_id
  FROM postgisftw.FWA_IndexPoint(-122.373062134, 54.0455589294, 4326, 5000, 5)
  WHERE blue_line_key = 356360570
) = 703862887 as result;

-- the measure returned at a vertex is one FWA_LocateAlong can find
SELECT count(*) = 1 as result
FROM FWA_LocateAlong(356360570, (
  SELECT downstream_route_measure
  FROM postgisftw.FWA_IndexPoint(-122.373062134, 54.0455589294, 4326, 5000, 5)
  WHERE blue_line_key = 356360570
));


-- the point has the z and m of the stream, in BC Albers
SELECT (
  SELECT ST_Zmflag(geom) = 3 AND ST_SRID(geom) = 3005
  FROM postgisftw.FWA_IndexPoint(804254.4, 1591269.4, 3005)
) IS TRUE as result;

-- the point is the closest point on the matched segment, with a z between the lowest and highest of the segment
SELECT (
  SELECT ST_Distance(i.geom, ST_ClosestPoint(s.geom, ST_SetSRID(ST_MakePoint(804254.4, 1591269.4), 3005))) < 1e-6
    AND ST_Z(i.geom) BETWEEN ST_ZMin(s.geom) AND ST_ZMax(s.geom)
  FROM postgisftw.FWA_IndexPoint(804254.4, 1591269.4, 3005) i
  JOIN whse_basemapping.fwa_stream_networks_sp s ON s.linear_feature_id = i.linear_feature_id
) IS TRUE as result;

-- the measure is calculated from length_metre, about 2mm from the m of the stream here
SELECT (
  SELECT abs(downstream_route_measure - 1885.0653221) < 1e-6
  FROM postgisftw.FWA_IndexPoint(804254.4, 1591269.4, 3005)
) IS TRUE as result;

-- a multipoint returns the same measure and point as the equivalent point
SELECT (
  SELECT m.downstream_route_measure = p.downstream_route_measure AND ST_Equals(m.geom, p.geom)
  FROM FWA_IndexPoint(ST_Multi(ST_SetSRID(ST_MakePoint(804254.4, 1591269.4), 3005))) m,
  FWA_IndexPoint(ST_SetSRID(ST_MakePoint(804254.4, 1591269.4), 3005)) p
) IS TRUE as result;

-- exclude disconnected streams, Teanook Lake is not returned but the next streams are
SELECT (
  SELECT count(*) = 2 AND bool_and(blue_line_key != 354094227)
  FROM postgisftw.FWA_IndexPoint(1184392, 389012, 3005, 300, 3, false, true)
) IS TRUE as result;

-- exclude segments with no local code, the nearest segment of this stream has none...
SELECT (
  SELECT localcode_ltree IS NULL
  FROM postgisftw.FWA_IndexPoint(1092971.0, 1530851.3, 3005, 5000, 5)
  WHERE blue_line_key = 359010948
) IS TRUE as result;

-- ...so the stream is returned on its nearest segment that has one
SELECT (
  SELECT linear_feature_id = 44074564
  FROM postgisftw.FWA_IndexPoint(1092971.0, 1530851.3, 3005, 5000, 5, true, false)
  WHERE blue_line_key = 359010948
) IS TRUE as result;

-- by default, nothing is excluded
SELECT (
  SELECT count(*) = 5
  FROM (
    SELECT i.*::text FROM FWA_IndexPoint(ST_SetSRID(ST_MakePoint(1092971.0, 1530851.3), 3005), 5000, 5) i
    INTERSECT
    SELECT i.*::text FROM FWA_IndexPoint(ST_SetSRID(ST_MakePoint(1092971.0, 1530851.3), 3005), 5000, 5, true, true) i
  ) f
) IS TRUE as result;

SELECT (
  SELECT bool_or(blue_line_key = 354094227)
  FROM FWA_IndexPoint(ST_SetSRID(ST_MakePoint(1184392, 389012), 3005), 300, 3)
) IS TRUE as result;

-- call with only a point, and with a named argument
SELECT (
  SELECT gnis_name = 'Bowker Creek'
  FROM FWA_IndexPoint(ST_SetSRID(ST_MakePoint(1199447.0, 383113.0), 3005))
) IS TRUE as result;

SELECT (
  SELECT count(*) = 2 AND bool_and(blue_line_key != 354094227)
  FROM FWA_IndexPoint(ST_SetSRID(ST_MakePoint(1184392, 389012), 3005), 300, 3, include_disconnected => false)
) IS TRUE as result;

-- a point on the boundary of two watershed groups returns one row
SELECT (
  SELECT count(*) = 1 AND bool_and(bc_ind)
  FROM FWA_IndexPoint(ST_SetSRID(ST_MakePoint(991961.3809999991, 1065362.4670000002), 3005))
) IS TRUE as result;
