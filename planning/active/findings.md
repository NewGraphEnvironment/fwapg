# Findings — Traces and watershed functions find nothing at a stream's head, then read `fwa_indexpoint()`'s measure from the stream's m (#73)

## Issue context

**If we do it:** the traces and watershed functions work at the very top of a stream, and `fwa_indexpoint()` returns a measure that every other function can find. **If we never do:** about 1 nearest-stream snap in 10 gets no trace, and about 1 in 11 gets no watershed.

Split out of #41 on 2026-12-31 (item 2 of its list, and the second half of item 4). The order against the other upstream fixes is in #71.

### Problem

**1. Five functions find nothing, or not the top segment, at a stream's head.** `FWA_UpstreamTrace`, `FWA_DownstreamTrace`, `FWA_WatershedHex`, `FWA_WatershedStream` and `FWA_UpstreamBorderCrossings` take the segment whose end is strictly above the measure (`upstream_route_measure > measure`, some of them at 4 decimals). A measure at a stream's head equals the top segment's end, so no segment qualifies. `FWA_LocateAlong` had the same fault and was fixed in #45.

**2. The measure `fwa_indexpoint()` returns is calculated, not read.** It is `downstream_route_measure + fraction * length_metre`, less than 1 cm from the stream's own m on all but two segments. There `length_metre` does not match the geometry, and the measure is wrong by metres: 111006060 (blue line 380887761) by up to 175 m, 831802657 (blue line 360726990) by up to 82 m. Where it runs past the segment's m range, `FWA_WatershedAtMeasure` finds no point and returns no watershed.

**The two depend on each other.** Reading the m fixes `FWA_WatershedAtMeasure` outright, but a snap to a head then has exactly the top segment's end as its measure, which the five functions reject. So the first has to land before the second, or with it.

Measured 2026-12-30 on a loaded provincial database: 2,933 random points, up to 5 streams each within 5 km. Each function's own segment rule was applied to the measure.

| | rows | measure today | measure from m |
|---|---|---|---|
| `FWA_WatershedAtMeasure`'s point step finds nothing | 14,640 | 1,831 | 0 |
| the same, nearest stream only | 2,930 | 257 | 0 |
| the traces' starting segment is not found | 14,640 | 1,998 | 3,677 |
| the same, nearest stream only | 2,930 | 281 | 525 |

### Decided (owner, 2026-10-24 and 2026-12-31, in #41)

- The measure is read from the stream's m, and it changes together with the trace fix.
- `extras/channel_width/sql/fiss_stream_sample_sites_events.sql` moves onto `fwa_indexpoint()` here, with both filters `false`, so that the sample sites are matched again once and not twice. In October's trial 88 more of about 63,500 sites matched, 14 changed stream, and the step went from 37 to 105 seconds.

### The rule, from commit `a8d00b9` (branch `indexpoint-tiebreak`, not merged)

That commit holds working bodies for all five functions.

- **`FWA_UpstreamTrace`, `FWA_DownstreamTrace`, `FWA_WatershedHex`, `FWA_WatershedStream`** (both schemas): the highest segment whose range, closed at the top, holds the measure.

  ```sql
  AND round(s.downstream_route_measure::numeric, 4) <= round(v_measure::numeric, 4)
  AND round(s.upstream_route_measure::numeric, 4) >= round(v_measure::numeric, 4)
  ORDER BY s.downstream_route_measure DESC
  LIMIT 1
  ```

  A closed top alone gives two segments at a junction, hence the `ORDER BY ... LIMIT 1`. The top has to stay: without one, `FWA_DownstreamTrace` traced from a measure 49 m past the last segment `fwa_streams` holds for that line. The two watershed functions compare the start unrounded.
- **`FWA_UpstreamBorderCrossings`** keeps its own selection, which takes both segments within 1 cm below a junction, and also accepts the top segment at the head. Its slice fraction is held in 0 to 1, since `(meas - downstream_route_measure) / length_metre` can pass 1 near a segment's top and `ST_LineSubstring` then fails.
- **`fwa_indexpoint()`**: `ST_M()` of the point it already returns, once the point keeps its m (#41).

Decide at the plan gate whether the five should instead follow the rule `FWA_LocateAlong` has now (migration `202612291625`), which also covers the few-mm gaps between segments.

### Test cases

- `FWA_DownstreamTrace(354089767, 740.681385359615)` returns 4 rows; at `741.681385359615`, one metre past the head, none
- `FWA_UpstreamBorderCrossings(356364911, 1045.8644239278228) = 'USA_49'`; `FWA_UpstreamBorderCrossings(359555315, 23.047877060573192)` is null and does not fail
- the head of blue line 356014037, snapped from BC Albers (1002014.9, 1018388.1): `FWA_WatershedStream` returns 1 row and `FWA_WatershedHex` at least 1
- `fwa_indexpoint` at (804254.4, 1591269.4): the measure is the stream's m, 1885.0632794, not 1885.0653221. #41 pins the second value, so that test changes here
- at the top of 111006060 and 831802657 the measure equals the point's m, and `FWA_LocateAlong` returns that point
- every measure that already returned rows returns the same rows (compared as hashes of each row: whole traces joined into one string ran out of memory)

### Phases

1. The five functions: tests first, migration, old against new at heads and at interior measures
2. `fwa_indexpoint()`'s measure: tests first, migration, and the table above again
3. `extras/channel_width` onto `fwa_indexpoint()`, compared site by site
4. Check the packages that call these functions, then draft the upstream texts. Nothing is sent until its text is approved

`FWA_LocateAlongInterval` and `FWA_SegmentAlongInterval` have the same open top, but only for whole-number measures they generate, so they stay as they are.

Background: `research/fwa_position_codes.md`, "A stream's head is outside `[downstream, upstream)`".

Relates to #41, #45, #71.



## Measured while planning, 2026-12-31

On the loaded provincial database, read only, with temporary tables and functions. "Closed top" is `a8d00b9`'s rule.

**Which rule finds a snap's segment.** 2,933 random points (`ST_GeneratePoints(geom, 12, 41)`), up to 5 streams each. Rows where no segment is found:

| rule | nearest stream, 2,930 rows: calculated measure | measure from m | all 14,640 rows: calculated | measure from m |
|---|---|---|---|---|
| today's traces (open top) | 281 | 525 | 1,998 | 3,677 |
| closed top | 235 | 0 | 1,669 | 0 |
| `FWA_LocateAlong`'s rule | 0 | 0 | 0 | 0 |

The first line agrees with the issue's table.

**A head's recorded end against its last m.** On 44,620 sampled blue lines the two never differ at 4 decimals, and by at most 1.8e-12. 20 heads whose recorded end is the larger were called with it: with the closed top `FWA_WatershedHex` returned nothing for all 20, and something for all 20 at the last m. In the two looked at, `FWA_WatershedStream` returned a row with an empty geometry. So the closed top alone is not enough for a stored measure.

**Two segments at a junction.** Of 685,449 sampled boundaries, 310,103 (45%) have the lower segment's end above the next one's start at 4 decimals, by at most 9.3 mm. Today's rules have no `LIMIT`, so a measure there matches both. At the measure where the upper segment starts:

| function | junctions | rows today | rows with one segment | same | doubled today | set of segments changed |
|---|---|---|---|---|---|---|
| `FWA_DownstreamTrace`, overlap | 60 | 216,996 | 108,498 | 0 | 60 | 0 |
| `FWA_DownstreamTrace`, no overlap | 60 | 93,264 | 93,264 | 60 | 0 | 0 |
| `FWA_UpstreamTrace`, overlap | 24 | 38,851 | 19,395 | 0 | 24 | 13 |
| `FWA_UpstreamTrace`, no overlap | 10 | 11,233 | 11,233 | 10 | 0 | 0 |
| `FWA_WatershedStream`, overlap | 24 | 570 | 175 | 0 | 10 | 24 |
| `FWA_WatershedStream`, no overlap | 10 | 54 | 45 | 8 | 3 | 2 |

- The segments the upstream trace loses (61 over 13 junctions) were not traced one by one. They fit the stream that joins at the junction, which is upstream of the lower segment and not of the upper one. Phase 1 lists them by cause.
- `FWA_WatershedStream` loses the lower segment itself, whose piece there is a few mm long. Its 2 changed junctions without an overlap are overlaps of under 0.05 mm, or something else: not looked into. It can also return a segment twice with one starting segment (4 of 34), which this work does not change.
- Of 2,930 nearest-stream snaps, 9 match two segments today and 9 with the measure from m; 81 are exactly at a segment's start.

**The issue's test cases today:** `FWA_DownstreamTrace(354089767, 740.681385359615)` 0 rows, 4 with the closed top, and 0 one metre past the head. `FWA_UpstreamBorderCrossings(356364911, 1045.8644239278228)` null. `FWA_UpstreamBorderCrossings(359555315, 23.047877060573192)` fails with "line_interpolate_point: 2nd arg isn't within [0,1]".

**The two segments with a wrong length:** 111006060 runs 271.908 to 513.528 with `length_metre` 416.838; 831802657 runs 1318.557 to 1537.115 with `length_metre` 136.99.

## State at planning

- `upstream/main` has no migration that `newgraph` lacks.
- The local database has run `202610131654`, `202610240132` and `202611131236`. Pending, for the owner's word: `202611191911`, `202612291625`, `202612310959`, `202612311002`.
- `fwapg.fiss_stream_sample_sites_sp` and its events table are not in the local database. October's comparison loaded the sites into a scratch schema (68,842 of them).
- `md5(prosrc)`, `whse_basemapping` then `postgisftw`: `fwa_upstreamtrace` d5fc4df01b910210becf758a31154aed (both); `fwa_downstreamtrace` f71d39bfd4011374a83b17a5874ca5a2, a4fda84b99d2fd65223cbdc91212d393; `fwa_watershedhex` b6e760bfaa71455df80184130ed8ec6b (both); `fwa_watershedstream` cb339128ef0db3be6dccbe57eb4c3388 (both); `fwa_upstreambordercrossings` c9b94b9cfd68ed6dd9a4e80445e32dfd; `fwa_indexpoint` d87266e169cca2072475ce2d7b5f3d0a, 9359a1ece14f3afa0a2f1ae5302950c2.

## Who calls these functions

From a search of the local checkouts on 2026-12-31, not of every repo:

- `FWA_DownstreamTrace`: one package, for the path below a cluster. Under 1(a) it stops getting each row twice at an overlapped junction.
- `fwa_indexpoint()`: two packages and several scripts, for the segment and the measure. Two more packages have their own snap that is meant to follow the same tie rule.
- In this repo: `FWA_NetworkTrace` and `FWA_NetworkTraceAgg` (both schemas) call `FWA_DownstreamTrace`, and `FWA_WatershedAtMeasure` calls `FWA_UpstreamBorderCrossings`. Today `FWA_NetworkTrace` returns 4 rows from the head of 354089767 to 100 on the same line, and 1 from 740.0; at the overlap on 356340254 it returns 32 rows for 16 segments, 6,390.8 m against 3,195.4 m just above it.
- `FWA_UpstreamTrace`, the two watershed functions and `FWA_UpstreamBorderCrossings`: no caller found outside this repo and its docs.

## Checked after the plan review

- Just below the start of 356457664 (1399.23), the full rule with the original measure in `FWA_WatershedStream`'s last join returns the starting segment twice; with the held measure, once. Today: nothing, and 1 row at the exact start.
- `fwa_streams` lacks 3,710 of 48,762 sampled segments that are not type 6010.
- 5 mm above a segment's start, on 24,665 boundaries, the border function selects 1 segment; with 1 cm added to every segment's end it would select 2 on nearly all.
- At the recorded ends of 111006060 and 831802657 the installed `FWA_LocateAlong`, without #45, returns nothing.
