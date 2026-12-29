BEGIN;

-- FWA_LocateAlong - return a point for every measure on a stream, including:
--   - a measure in the gap (<1cm) between the end of one segment and the start of the next
--   - a measure at the head of a stream
--
-- Find the segment with the highest start at or below the measure, and hold the measure within the m values
-- of that segment. For a measure up to 1cm below the start of the stream, use the first segment (some streams start above 0).
-- A measure more than 1cm from the segment is not on the stream, return nothing.

CREATE OR REPLACE FUNCTION postgisftw.fwa_locatealong(blue_line_key integer, downstream_route_measure double precision) RETURNS TABLE(geom public.geometry)
    LANGUAGE plpgsql IMMUTABLE STRICT PARALLEL SAFE
    AS $$

DECLARE
   v_blkey    integer := blue_line_key;
   v_measure  float   := downstream_route_measure;

BEGIN

RETURN QUERY
SELECT
  (ST_Dump(ST_LocateAlong(seg.geom, LEAST(GREATEST(v_measure, seg.m_start), seg.m_end)))).geom as geom
FROM (
  SELECT
    s.geom,
    s.downstream_route_measure as m_start,
    ST_M(ST_EndPoint(s.geom)) as m_end
  FROM whse_basemapping.fwa_stream_networks_sp AS s
  WHERE s.blue_line_key = v_blkey
  AND s.downstream_route_measure <= v_measure + 0.01
  ORDER BY
    round(s.downstream_route_measure::numeric, 4) <= round(v_measure::numeric, 4) desc,
    s.downstream_route_measure desc
  LIMIT 1
) AS seg
WHERE v_measure <= seg.m_end + 0.01
LIMIT 1;
END

$$;

CREATE OR REPLACE FUNCTION whse_basemapping.fwa_locatealong(blue_line_key integer, downstream_route_measure double precision) RETURNS TABLE(geom public.geometry)
    LANGUAGE plpgsql IMMUTABLE STRICT PARALLEL SAFE
    AS $$

DECLARE
   v_blkey    integer := blue_line_key;
   v_measure  float   := downstream_route_measure;

BEGIN

RETURN QUERY
SELECT
  (ST_Dump(ST_LocateAlong(seg.geom, LEAST(GREATEST(v_measure, seg.m_start), seg.m_end)))).geom as geom
FROM (
  SELECT
    s.geom,
    s.downstream_route_measure as m_start,
    ST_M(ST_EndPoint(s.geom)) as m_end
  FROM whse_basemapping.fwa_stream_networks_sp AS s
  WHERE s.blue_line_key = v_blkey
  AND s.downstream_route_measure <= v_measure + 0.01
  ORDER BY
    round(s.downstream_route_measure::numeric, 4) <= round(v_measure::numeric, 4) desc,
    s.downstream_route_measure desc
  LIMIT 1
) AS seg
WHERE v_measure <= seg.m_end + 0.01
LIMIT 1;
END

$$;

COMMIT;
