# Findings — `fwa_indexpoint()` follow-ups: send the rest of the rework upstream one small PR at a time (#41)

## Issue context

What is left of the rework (`a8d00b9` on `indexpoint-tiebreak`), as #41 lists it:

1. Done: `FWA_SliceWatershedAtPoint` keeps its fraction at 1 or below. Upstream's 204, merged 2026-11-30, on `newgraph` since #72.
2. `FWA_LocateAlong` and the other functions that take a measure: a measure at a stream's head falls in no segment's `[downstream, upstream)`. `FWA_LocateAlong` is #45, on `newgraph` since #72.
3. Upstream issue 86: `include_disconnected` and `include_null_localcodes`.
4. Upstream issue 161: a PointZM, with the measure taken from m.

Each goes upstream as an issue with a query that shows it and the change as a diff on `db/schema.sql`, plus a pull request with the same change as a migration, on its own branch off upstream's `main`. Each is carried to `newgraph` whether or not it has merged upstream (#71). The original October body, its decisions and measurements are in #41 and in `planning/archive/2026-10-issue-41-indexpoint-measure-rule/`.

Upstream issue 161 has a title only: the returned geometry has x and y, add z. In issue 86 the maintainer proposes the two flags by those names, along with `match_type`, and notes that `bc_ind` rests only on the watershed-group polygons. On the closed rework he called measure precision a bigger, separate issue that would touch almost every function.

## Measured 2026-12-30, on the loaded provincial database

Temporary functions only; nothing was changed. 2,933 random points, 12 to a watershed group (`ST_GeneratePoints(geom, 12, 41)`), 5 streams each within 5 km. "New" is the October rework's function without its other changes.

**The point.** 14,640 rows, old and new, all matched. No segment changed, the 2D position moved by at most 2.3e-10 m, and every new point has z and m. `ST_LineMerge` takes the geometry from 4 dimensions to 3, which is where the m goes.

**The measure**, calculated from `length_metre` (today) against the stream's m:

| | rows | today's measure | measure from m |
|---|---|---|---|
| largest difference | 14,640 | | 3.8 mm |
| `FWA_WatershedAtMeasure`'s point step finds nothing | 14,640 | 1,831 | 0 |
| the same, nearest stream only | 2,930 | 257 | 0 |
| the traces' starting segment is not found | 14,640 | 1,998 | 3,677 |
| the same, nearest stream only | 2,930 | 281 | 525 |

The last two pairs apply each function's own segment rule to the measure; the functions were not called. The traces' rule is `round(start, 4) <= m` and `round(end, 4) > m`. Reading the m loses 1,679 rows there and gains none: a snap to a stream's head has exactly the top segment's end as its m, which `>` rejects. So the two changes depend on each other, and the trace fix has to come first or together.

**The filters**, both `false`: 14,631 rows against 14,640 with none, 1,363 of the unfiltered rows are ones the filters exclude, and 26 streams stay on another of their segments. Filtering afterwards would drop those 26.

**Two failures reproduced:** casting the new point to `geometry(Point, 3005)` gives "Geometry has Z dimension but column does not", and today's function at a watershed-group boundary vertex gives "more than one row returned by a subquery used as an expression".

## State at planning

- `upstream/main` is at 88b5536 (204), and `newgraph` holds all of it.
- The local database has run `202610131654`, `202610240132` and `202611131236`. `202611191911` and `202612291625` are pending, for the owner's word.
- `md5(prosrc)`: `whse_basemapping.fwa_indexpoint` d87266e169cca2072475ce2d7b5f3d0a, `postgisftw.fwa_indexpoint` 9359a1ece14f3afa0a2f1ae5302950c2, both `fwa_locatealong` a1e4e47e17c0ced74aa073690f2b7e3f.
- Nothing in the database depends on `fwa_indexpoint`, so a drop is not blocked. Neither function has grants of its own, there or in `db/`; a shared database may, and was not read.
- `newgraph`'s `FWA_LocateAlong` gives a point for every measure on a stream, so neither way of calculating the measure misses there.

## Who uses the point

Read 2026-12-30 from each repo's default branch, from a code search of GitHub.

| caller | what it reads | affected by z and m on the point |
|---|---|---|
| `wet` (station snapping, two gauge scripts, the Fraser check) | attributes and the measure | no |
| `knowledge` (site placement) | attributes and the measure | no |
| `extras/pcic_crosswalk` QA | attributes | no |
| `extras/mainflow_tree` reference rebuild | the point, through `sf`, with z and m dropped by `st_zm` before use | no |
| `fwapgr` (through the web service) | the point as an `sf` object | the coordinates gain a z |
| `bcbasins` (web service) | attributes, and it writes the points to `point.shp` | the coordinates and that file gain a z |
| `stac_uav_bc`, `PGMaps` (web service) | attributes | no |
| `docs/01_usage.md`, the events table example | the point, cast to a 2D type | fails; fixed in Phase 2 |

`fresh` and `link` do not call it. `wet` and `link` have live tests that turn on when the function's arguments include `include_disconnected`. They check the tie, a measure at a head in `FWA_LocateAlong`, and one watershed that used to fail, all of which other migrations on `newgraph` now cover; Phase 4 runs them. `fresh` checks `FWA_LocateAlong`'s own source instead.

## For the split-out issue

- In `db/schema.sql` the open top is `round(upstream_route_measure, 4) > round(measure, 4)`. A closed top alone gives two segments at a junction, so it needs the highest one: `ORDER BY downstream_route_measure DESC LIMIT 1`.
- `a8d00b9` has working bodies for all five functions, and tests: heads in `FWA_WatershedStream`, `FWA_WatershedHex` and `FWA_DownstreamTrace`, and `FWA_UpstreamBorderCrossings(356364911, 1045.8644239278228) = 'USA_49'`.
- Its closed top matters: with no top at all, `FWA_DownstreamTrace` traced from a measure 49 m past the last segment it had.
- `FWA_UpstreamBorderCrossings` can also get a slice fraction above 1 there, and fail.

## Built and measured 2026-12-31

On the loaded provincial database, with temporary functions or in transactions that rolled back. The same 2,933 random points, 5 streams each within 5 km.

- **The point** (`202612310959`): 14,640 rows, old and new. Every column but `geom` is identical, exact values compared. The 2D position moves by at most 2.3e-10 m, every point is ZM, and its m is at most 3.8 mm from the returned measure.
- **The filters** (`202612311002`), no options given: whole rows identical to the point's migration on all 14,640, `geom` included.
- **Both options `false`:** 14,631 rows, the same as an independent query (every segment within 5 km that passes, nearest per stream, first 5), with no row on one side only. Of the unfiltered rows, 1,363 are ones the options exclude. 26 streams stay, on another of their segments.
- **Time per point**, 5 streams, six interleaved runs of 978 points: 2.0 ms before, 1.8 ms with the point's migration, 1.2 ms with both. The machine was busy, so the order is firmer than the values.
- **Applied twice:** the filters migration runs a second time without an error and leaves one function of each name. Running the point's migration after it leaves two in `whse_basemapping`, and a call with one argument fails with "is not unique".

**Where `length_metre` is wrong** (found by review round 2). The 3.8 mm above is the largest value in the sample, not a limit. Over all 4,907,441 segments, `length_metre` differs from the segment's own m range by more than 1 cm on three: 111006060 (175.2 m too long), 831802657 (81.6 m too short), and 868144444, a 6010 connector the function never returns. The largest difference elsewhere is 9.3 mm. On the first two the returned measure is wrong by up to that much, before this change as after it. The decision to change the measure later (answer 1) was made with "up to 4 mm" in front of it; #73 now carries the two segments.

**Tests, red before and green after.** Point: 2 of the 4 new cases were red (z and m present, z within the segment's range); the measure and the MultiPoint case hold what must not change. Filters: 5 of the 8 new cases were errors; the default's null local code, Teanook Lake by default and the one-argument call hold what must not change. `test_FWA_IndexPoint.sql` is 22 of 22, and the other eight files print exactly what they did in the baseline.

| one-change revert | red cases |
|---|---|
| `ST_LineMerge` put back | 1, the point has z and m |
| `ST_ClosestPoint` as the point | 2, that and the z range |
| the measure read from m | 1, the pinned measure |
| `ST_LineLocatePoint` on the input itself | 1, MultiPoint (error) |
| filters moved after the pick | 1, null local code |
| no disconnected filter | 2, Teanook Lake by position and by name |
| no null local code filter | 1 |
| `EXISTS` back to a join | 1, the boundary point (error) |
| the `postgisftw` function drops the options | 2 |
| the `postgisftw` function swaps them | 2 |
| any one of the four defaults set to `false` | 1 each |

**The packages.** `wet` 34949689, `test-wet_station_snap.R`: 70 expectations, none failed. `link` 7075cdba, `test-lnk_fwapg_gate.R`: 8, none failed. Each skips one test, which asks whether the change is already committed to the database. Without `NOT_CRAN=true` their live tests skip as "On CRAN", which reads as a pass.

**Callers checked again:** `fresh` does not call `fwa_indexpoint()` in its package code, and the extras' three callers read attributes, or read the point through `sf` (`reference_rebuild.R`). None writes it to a 2D column.

## Errors Encountered

| Error | Resolution |
|-------|------------|
| `wet` and `link` trials passed with 8 and 3 tests skipped "On CRAN" | Set `NOT_CRAN=true`, and read the skip list before the total |
| "parse error - invalid geometry" reading points back from a CSV | `\copy` writes EWKB as `\x...`; drop the prefix |
