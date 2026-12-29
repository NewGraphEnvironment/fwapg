# Findings — `FWA_LocateAlong()` returns no point for a measure at a segment's rounded end (#45)

## Issue context

Draft of an upstream report, found while the group's `link` package placed gradient barriers; that package works around it. In short:

Where one segment's `upstream_route_measure` falls a fraction of a millimetre short of the next segment's `downstream_route_measure`, `FWA_LocateAlong()` returns no row for a measure equal to the lower segment's end at four decimals. Both tests in its WHERE clause round to four places, so the measure fails `round(upstream) > round(measure)` on the lower segment and `round(downstream) <= round(measure)` on the upper one.

```sql
-- blue_line_key 360611439: segment 139051606 ends at 1153.6400063,
-- segment 139051732 starts at 1153.6404458
SELECT count(*) FROM whse_basemapping.FWA_LocateAlong(360611439, 1153.64);  -- 0
SELECT ST_IsEmpty(ST_LocateAlong(geom, 1153.64))
FROM whse_basemapping.fwa_stream_networks_sp WHERE linear_feature_id = 139051606;  -- false
```

Hit with gradient-barrier positions written at two decimals: about 4 to 9 per watershed group, 1 in roughly 7,000. Because the function returns a set, a SELECT-list call drops the whole row. Options given: a closed upper bound on the last segment that matches, or the nearest segment when none matches.

## Measured 2026-12-29, on the loaded provincial database

Nothing was changed: temporary tables and functions only. The reported case reproduces (0 rows at 1153.64).

**Boundaries.** 4,907,441 segments on 1,783,289 blue lines. Next segment's start minus this one's end, by the geometry's m:

| next start against this end | boundaries |
|---|---|
| more than 1 m above (a real break in the line) | 1 |
| 1 cm to 1 m above | 0 |
| 1 mm to 1 cm above | 68,221 |
| 0.05 mm to 1 mm above | 1,340,688 |
| under 0.05 mm above | 151,513 |
| equal | 10 |
| below (overlap, at most 9.3 mm) | 1,563,719 |

The largest gap short of the real break is 7.7 mm, so 1 cm covers every one.

**Two-decimal measures beside a boundary** (6,370,020; worked out from the m ranges, not by calling the function):

| rule | no point |
|---|---|
| today, `[start, end)` at 4 decimals | 76,600 |
| closed top, `[start, end]` at 4 decimals | 69,287 |

The closed top helps little because a two-decimal measure usually falls inside the gap, or rounds onto a segment whose own m range stops just short of it.

**The clamp rule** (highest segment starting at or below the measure at 4 decimals; measure clamped to its m range; nothing if more than 1 cm past its end), called against today's function on blue lines in three residue classes of 400:

| measure | n | none today | none, clamp |
|---|---|---|---|
| segment start | 37,022 | 0 | 0 |
| segment middle | 37,022 | 0 | 0 |
| segment end, m | 23,601 | 11,736 | 0 |
| segment end, 4 decimals | 23,601 | 11,649 | 0 |
| boundary, 2 decimals | 23,601 | 567 | 0 |
| middle of the gap | 11,736 | 11,736 | 0 |
| stream head, m | 13,421 | 13,421 | 0 |
| 1 m past the head | 13,421 | 13,421 | 13,421 |

No point found today was lost, and none changed by a byte.

**A third kind of miss** (from the plan review, checked): a measure rounded to just below a segment's start. Today's rule picks that segment by its rounded start, then looks for a measure below its m range and finds nothing, even where the segment below overlaps and holds the measure. Blue line 356300002 at 12.7759 is one (start 12.7759023). Of 39,345 starts rounded to 4 decimals, on three more residue classes, 12,835 return nothing today. The closed top does not help: 7,524 of 15,075 in the reviewer's range with or without it.

**A simpler form, not taken:** `downstream_route_measure <= v_measure` with no rounding and only the upper clamp. It lost and moved nothing either, but missed 2 of those 39,345, on lines whose first segment starts above 0 (1,099 lines).

**Prototype body** (both schemas):

```sql
RETURN QUERY
SELECT (ST_Dump(ST_LocateAlong(seg.geom, LEAST(GREATEST(v_measure, seg.m_start), seg.m_end)))).geom
FROM (
  SELECT s.geom, s.downstream_route_measure AS m_start, ST_M(ST_EndPoint(s.geom)) AS m_end
  FROM whse_basemapping.fwa_stream_networks_sp s
  WHERE s.blue_line_key = v_blkey
  AND round(s.downstream_route_measure::numeric, 4) <= round(v_measure::numeric, 4)
  ORDER BY s.downstream_route_measure DESC
  LIMIT 1
) seg
WHERE v_measure <= seg.m_end + 0.01
LIMIT 1;
```

The returned point's m is the clamped one, so it can differ from the measure asked for by up to 1 cm.

## State of the branches

- `newgraph` is one commit behind upstream's `main`: 204, `FWA_SliceWatershedAtPoint`, merged 2026-11-30.
- `db/migrate.sh` compares each file's timestamp with the last one recorded, so order of arrival matters.
- The local loaded database has no version table: no migration has been applied to it.
- The #41 rework had a `FWA_LocateAlong` with the closed top. It was not merged. Its test asserted that a gap measure returns nothing; the rule here returns the lower segment's end instead.
- Upstream issue 81: a measure shared by two endpoints used to return two rows. One row is the behaviour to keep.
- The maintainer asked, on 204, for an issue with the change as a diff on `schema.sql` plus a matching pull request as a migration.
