# Drafts (#45)

Not posted. Each goes out only once its text is approved. A new issue, because none of the open ones fits (`findings.md`, "Where to ask upstream").

## 1. Issue on `smnorris/fwapg`

Title: `FWA_LocateAlong returns nothing for some measures at segment ends`

> Thanks for fwapg, we lean on it daily.
>
> `FWA_LocateAlong` returns nothing for some measures that are on a stream:
>
> ```sql
> -- one segment ends at 1153.6400063, the next starts at 1153.6404458
> SELECT count(*) FROM whse_basemapping.FWA_LocateAlong(360611439, 1153.64);            -- 0
> -- the head of a stream
> SELECT count(*) FROM whse_basemapping.FWA_LocateAlong(356067104, 143.22395295247208); -- 0
> ```
>
> Called in a SELECT list, that drops the row. We saw it for about 100 in 150,000 barrier positions.
>
> We can see two fixes. Which would you prefer?
>
> 1. `>=` in place of `>` on the segment's end. It is one character, and both queries above return a point. 87 of those 100 positions still return nothing, most of them because the measure falls in the gap between two segments (up to 7.7mm).
> 2. Take the highest segment that starts at or below the measure (or the first one, for a measure up to 1cm below the start of a stream), and hold the measure within its m values. All 100 return a point. The point's m can be up to 1cm from the measure asked for, and anything further off a segment still returns nothing.
>
> In about 64,000 sampled measures that return a point now, neither one moved it. This looks related to #79 and #81, but the measure columns already match the m values, so generating them would leave the gaps.
>
> The second as a diff on `schema.sql` (the `postgisftw` copy changes the same way):
>
> ```diff
> @@ -2467,16 +2476,25 @@ DECLARE
>     v_blkey    integer := blue_line_key;
>     v_measure  float   := downstream_route_measure;
> -   v_geom     geometry;
>
>  BEGIN
>
>  RETURN QUERY
> -SELECT distinct on (s.blue_line_key)
> -  (ST_Dump(ST_LocateAlong(s.geom, v_measure))).geom as geom
> -FROM whse_basemapping.fwa_stream_networks_sp AS s
> -WHERE s.blue_line_key = v_blkey
> -AND round(s.downstream_route_measure::numeric, 4) <= round(v_measure::numeric, 4)
> -AND round(s.upstream_route_measure::numeric, 4) > round(v_measure::numeric, 4)
> -order by s.blue_line_key, s.downstream_route_measure desc;
> +SELECT
> +  (ST_Dump(ST_LocateAlong(seg.geom, LEAST(GREATEST(v_measure, seg.m_start), seg.m_end)))).geom as geom
> +FROM (
> +  SELECT
> +    s.geom,
> +    s.downstream_route_measure as m_start,
> +    ST_M(ST_EndPoint(s.geom)) as m_end
> +  FROM whse_basemapping.fwa_stream_networks_sp AS s
> +  WHERE s.blue_line_key = v_blkey
> +  AND s.downstream_route_measure <= v_measure + 0.01
> +  ORDER BY
> +    round(s.downstream_route_measure::numeric, 4) <= round(v_measure::numeric, 4) desc,
> +    s.downstream_route_measure desc
> +  LIMIT 1
> +) AS seg
> +WHERE v_measure <= seg.m_end + 0.01
> +LIMIT 1;
>  END
>
> ```
>
> Glad to open a pull request with a migration and tests for either.
>
> 🤖 Generated with [Claude Code](https://claude.com/claude-code)

## 2. Matching pull request, if the second fix is chosen

Branch `locatealong-segment-gap`. Title: `FWA_LocateAlong - return a point for every measure on a stream`

> `FWA_LocateAlong` returned nothing for a measure in the few mm between two segments, or at the head of a stream (#<issue>). It now takes the highest segment that starts at or below the measure and holds the measure within that segment's m values. A measure more than 1cm from the segment still returns nothing. The same 1cm applies below the start of a stream, since some start above 0.
>
> Points returned before are unchanged in about 64,000 sampled measures, and the time per call is the same. The signature is unchanged.
>
> Added cases to `tests/test_FWA_LocateAlong.sql`.
>
> 🤖 Generated with [Claude Code](https://claude.com/claude-code)

If the first fix is chosen, the pull request is the one-character change in both schemas, with the first and fourth test cases that go with it, and `newgraph` keeps the second.

## Where each number comes from

All in `findings.md`, "Built and measured" unless named: 100 in 150,000 and 87 of 100 (73 of them in a gap), the barriers' first sample; 7.7 mm, "Measured", the boundary table; 64,000, 63,642 sampled measures; the columns matching the m values, "Where to ask upstream".
