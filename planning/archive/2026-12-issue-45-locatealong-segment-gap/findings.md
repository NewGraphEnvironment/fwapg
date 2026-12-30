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

**Prototype body** (both schemas), as planned. The built one also takes a segment starting within 1 cm above the measure when none starts at or below it ("Built and measured"):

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
- The local loaded database had no version table when this was planned. By the build it held `202610131654`, `202610240132` and `202611131236`, applied 2026-12-29 at 19:41 UTC by other work; `202611191911` and this issue's are pending. None of the three touches `FWA_LocateAlong`, and the trials applied the first two again without effect on it.
- The #41 rework had a `FWA_LocateAlong` with the closed top. It was not merged. Its test asserted that a gap measure returns nothing; the rule here returns the lower segment's end instead.
- Upstream issue 81: a measure shared by two endpoints used to return two rows. One row is the behaviour to keep.
- The maintainer asked, on 204, for an issue with the change as a diff on `schema.sql` plus a matching pull request as a migration.

## Built and measured, 2026-12-29

Migration `202612291625`. Same database, rolled-back transactions or temporary functions only; both functions' md5 was `a1e4e47e17c0ced74aa073690f2b7e3f` after every trial. "(b)" is the smaller fix, `>=` in place of `>` on the segment's end, run rather than worked out.

**Sampled measures**, four new samples together (5,967 blue lines, 16,194 segments):

| measure | n | none today | none, built | none, (b) |
|---|---|---|---|---|
| segment start | 16,194 | 0 | 0 | 0 |
| segment start, 4 decimals | 16,194 | 5,118 | 0 | 5,118 |
| segment middle | 16,194 | 0 | 0 | 0 |
| segment end, m | 10,227 | 5,135 | 0 | 473 |
| segment end, 4 decimals | 10,227 | 5,126 | 0 | 2,656 |
| boundary, 2 decimals | 10,227 | 242 | 0 | 223 |
| middle of the gap | 5,135 | 5,135 | 0 | 5,135 |
| stream head, m | 5,967 | 5,967 | 0 | 0 |
| 1 m past the head | 5,967 | 5,967 | 5,967 | 5,967 |

Neither rule lost a point or moved one by a byte, on the 63,642 of these measures that return a point today. No call returned two rows. The largest difference between the measure asked for and the point's m was 2.4 mm.

**Positions the callers store**, up to 150,000 distinct ones from each table:

| positions | run | none today | none, built | none, (b) |
|---|---|---|---|---|
| barriers (`link`, first sample) | 150,000 | 100 | 0 | 87 |
| barriers (`link`, second sample) | 150,000 | 101 | 0 | not run |
| crossings | 150,000 | 15 | 0 | 6 |
| modelled crossings | 150,000 | 4 | 0 | not run |
| fish observations | 81,264 | 0 | 0 | not run |

None lost, none moved. The fish observations could not show a miss: the table is filled by this function in a SELECT list, so a missed row was never stored (`fresh`'s notes record 375,965 matches in each of two builds, with 375,959 and 375,963 stored). The PSCIS part of the crossings has the same limit; the barriers do not, because `link` keeps a barrier with no point. Of the 87 that (b) leaves, 73 are in a gap, 12 are rounded to just below a segment's start and 2 are just below a line's start.

**A line that starts above 0.** The planned rule left 2 of the first 150,000 barriers with no point: 359263914 at 58.27 (its first segment starts at 58.27087) and 356457664 at 1399.23 (1399.23154). It allowed 1 cm above a line's end but 0.05 mm below its start. The built rule allows 1 cm at both. On the 1,099 lines that start above 0: the start at two decimals, 535 return nothing today and 0 now; 5 mm below the start, 1,099 and 0; 2 cm below, 1,099 and 1,099.

**Heads at the column's value.** `upstream_route_measure` can sit a hair above the geometry's last m (at most 1.8e-12 at a head). Sent as the measure at 255,011 heads: none return a point today, all do with the built rule, and 12,102 still do not with (b).

**Whole-number measures, whole province:** 18,901 gain a point, none is lost. 18,020 are up to 1 cm past a stream's head, 622 are in a gap, 246 are inside a segment less than 0.05 mm below its end, and 13 are just below a line's start. (b) gains 165. The interval functions look a measure up only inside a segment, so those 246 are the measures at which they can return a row they drop today.

**Time:** 10,000 measures, three runs each, interleaved: 0.060 to 0.063 ms a call for both.

**Reverts**, each red: no lower clamp, no upper clamp, 1 m in place of 1 cm above the end, 0.1 mm in place of 1 cm below the start, 1 m below the start, and no preference for a segment at or below the measure.

## What each caller needs

Read 2026-12-29 from each repo's default branch, from a code search of GitHub and of the local checkouts. Code that calls PostGIS's own `ST_LocateAlong` on a segment is not affected by either fix and is left out: that is most of `bcfishpass`, and `extras/channel_width` here.

Where the code calculates the measure from a point, it does it in one of two ways, A or B, described below the table. The rest are given by the user, or stored by another step. "Yes" means every measure on the stream gets a point; A and B can each, rarely, give a measure that is off it.

| caller | what it passes | needs now | likely later | covered by (a) |
|---|---|---|---|---|
| `link`, `lnk_barriers_unify()` | stored barrier positions, many at two decimals | a point for each; has a fallback for the missing ones | drop the fallback | yes, 0 of 300,000 missing |
| `link`, habitat threshold script | `bcfishobs`' stored measure (A), and one 100 m up capped at the line's top | a point at a stream's head | the same | yes; (b) misses about 1 head in 20 |
| `fresh`, `frs_point_locate()` | whatever its caller gives, in full precision; its own snap uses A | a point at a head, and at crossings' fractional measures | the same | yes, the five measures and the head its notes name |
| `wet`, gauge snapping checks | `fwa_indexpoint()`'s measure, B | a point at every candidate | the same | yes |
| `knowledge`, a figure's site points | A, from `fresh`'s snap, stored, in a SELECT list | no dropped rows | the same | yes |
| `fissr_explore` | A, stored, in a SELECT list | no dropped rows | the same | yes |
| `extras/pcic_crosswalk` review layers | B, stored; 7 of 38,146 placed rows were rewritten by later steps (1 mm below a segment's end, or a segment's own start); in a SELECT list | no dropped rows | the same | yes |
| `bcfishobs` | A, in a SELECT list | no dropped observations | the same | yes |
| `bcfishpass`, PSCIS and user barriers | A for PSCIS, a file's measures for the barriers, in a SELECT list | no dropped rows | the same | yes |
| `nr-water-notations` | B | a point for each | the same | yes |
| `fwapgr`, `fwatlasbc` | any measure; whole-number intervals | a point, or an empty result past the end | the same | yes; past the end is still empty |

The two calculations, and the only places they give a measure more than 1 cm off the line, where (a) returns nothing, as today's function does:

- **A, a whole metre:** `CEIL(GREATEST(start, FLOOR(LEAST(end, measure))))`, the measure rounded down, or the segment's start rounded up where that falls below it. On 23 lines in the province the top segment is so short that its start, rounded up, passes the head.
- **B, start plus a fraction of `length_metre`:** passes a line's end by at most 6.4 mm, except on two of the 1,783,289 lines, where the column is far too long (380887761 by 175 m, 359572098 by 261 km).

Analysis scripts that read a point's elevation at a stored measure are covered the same way.

"Likely later" is a reading of the code: no open issue in our packages that names the function asks for more.

- **Some positions never reach the function.** `bcfishpass`' user barriers, and `link`'s falls and user barriers, first join the file's measure to a segment by its range, which drops a measure at a head and most of those in a gap, with or without this fix.
- **Nothing found relies on an empty result inside a stream.** One `link` test skips when the gap is gone.
- **The returned point's m is not always the measure asked for** (up to 1 cm). No caller above reads it back.

## Where to ask upstream

- `smnorris/fwapg#81` is this function, but closed, about two rows for one measure.
- `smnorris/fwapg#79`, open, would generate the measure columns from the geometry. They already match it on every segment (to 7e-12), so that would not close the gaps between segments, and its subject is the table.
- `smnorris/fwapg#61`, open, is about rounding `FWA_IndexPoint`'s output.

None fits, so a new issue, naming the first two.
