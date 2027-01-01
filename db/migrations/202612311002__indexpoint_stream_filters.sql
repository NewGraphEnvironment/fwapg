BEGIN;

-- FWA_IndexPoint - add options for which streams are returned:
--   - include_disconnected: if false, exclude streams with watershed code 999
--   - include_null_localcodes: if false, exclude stream segments with no local code
-- Both default to true, returning the same streams as before.
--
-- Also fix the error raised for a point on the boundary of two watershed groups
-- ("more than one row returned by a subquery used as an expression").
--
-- The new parameters change the signatures, drop the existing functions first.

DROP FUNCTION IF EXISTS postgisftw.fwa_indexpoint(double precision, double precision, integer, double precision, integer);
DROP FUNCTION IF EXISTS whse_basemapping.fwa_indexpoint(public.geometry, double precision, integer);

CREATE OR REPLACE FUNCTION whse_basemapping.fwa_indexpoint(point public.geometry, tolerance double precision DEFAULT 5000, num_features integer DEFAULT 1, include_disconnected boolean DEFAULT true, include_null_localcodes boolean DEFAULT true) RETURNS TABLE(linear_feature_id bigint, gnis_name text, wscode_ltree public.ltree, localcode_ltree public.ltree, blue_line_key integer, downstream_route_measure double precision, distance_to_stream double precision, bc_ind boolean, geom public.geometry)
    LANGUAGE sql IMMUTABLE PARALLEL SAFE
    AS $_$

WITH pt AS

(
    SELECT
      $1 as geom,
      -- a point on the boundary of two watershed groups intersects both, EXISTS ensures just one row is returned
      EXISTS (
        SELECT 1
        FROM whse_basemapping.fwa_watershed_groups_poly wsg
        WHERE ST_Intersects($1, wsg.geom)
      ) as bc_ind
)

SELECT
    linear_feature_id,
    gnis_name,
    wscode_ltree,
    localcode_ltree,
    blue_line_key,
    (ST_LineLocatePoint(stream_geom,
      ST_ClosestPoint(stream_geom, pt_geom))
      * length_metre
    ) + downstream_route_measure AS downstream_route_measure,
    ROUND(distance_to_stream::numeric, 3) AS distance_to_stream,
    bc_ind,
    ST_LineInterpolatePoint(stream_geom,
      ST_LineLocatePoint(stream_geom,
        ST_ClosestPoint(stream_geom, pt_geom))
    ) as geom
FROM
(
    SELECT DISTINCT ON (blue_line_key)
        linear_feature_id,
        gnis_name,
        wscode_ltree,
        localcode_ltree,
        blue_line_key,
        length_metre,
        downstream_route_measure,
        stream_geom,
        pt_geom,
        bc_ind,
        distance_to_stream
    FROM
        (
            SELECT
                linear_feature_id,
                gnis_name,
                wscode_ltree,
                localcode_ltree,
                blue_line_key,
                length_metre,
                downstream_route_measure,
                str.geom as stream_geom,
                pt.geom as pt_geom,
                ST_Distance(str.geom, pt.geom) as distance_to_stream,
                pt.bc_ind
            FROM whse_basemapping.fwa_stream_networks_sp AS str,
            pt
            -- do not use 6010 lines, only return nearest stream inside BC
            WHERE edge_type != 6010
            -- apply filters before finding the nearest segment of each stream, so that a stream is still returned
            -- (on its nearest segment that passes) when its nearest segment is excluded
            AND ($4 OR NOT str.wscode_ltree <@ '999'::public.ltree)
            AND ($5 OR str.localcode_ltree IS NOT NULL)
            ORDER BY str.geom <-> (select geom from pt)
            LIMIT 100
        ) AS f
    -- when two segments of the same stream are equidistant, order by measure in descending order to always return upper segment
    ORDER BY blue_line_key, distance_to_stream, downstream_route_measure DESC
) b
WHERE distance_to_stream <= $2
ORDER BY b.distance_to_stream asc, linear_feature_id  -- order by unrounded distance, plus by id (so equidistant records are always in the same order)
LIMIT $3

$_$;

COMMENT ON FUNCTION whse_basemapping.fwa_indexpoint(point public.geometry, tolerance double precision, num_features integer, include_disconnected boolean, include_null_localcodes boolean) IS 'Provided a BC Albers point geometry, return the point indexed (snapped) to nearest stream(s) within specified tolerance (m). Optionally exclude disconnected streams (watershed code 999) and stream segments with no local code.';

CREATE OR REPLACE FUNCTION postgisftw.fwa_indexpoint(x double precision, y double precision, srid integer, tolerance double precision DEFAULT 5000, num_features integer DEFAULT 1, include_disconnected boolean DEFAULT true, include_null_localcodes boolean DEFAULT true) RETURNS TABLE(linear_feature_id bigint, gnis_name text, wscode_ltree public.ltree, localcode_ltree public.ltree, blue_line_key integer, downstream_route_measure double precision, distance_to_stream double precision, bc_ind boolean, geom public.geometry)
    LANGUAGE sql IMMUTABLE PARALLEL SAFE
    AS $_$

WITH pt AS

(
  SELECT ST_Transform(ST_SetSRID(ST_Makepoint($1, $2), $3), 3005) as geom
)

SELECT whse_basemapping.FWA_IndexPoint(pt.geom, $4, $5, $6, $7)
FROM pt

$_$;

COMMENT ON FUNCTION postgisftw.fwa_indexpoint(x double precision, y double precision, srid integer, tolerance double precision, num_features integer, include_disconnected boolean, include_null_localcodes boolean) IS 'Provided a point (as x,y coordinates and EPSG code), return the point indexed (snapped) to nearest stream(s) within specified tolerance (m). Optionally exclude disconnected streams (watershed code 999) and stream segments with no local code.';

COMMIT;
