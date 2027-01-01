# Task: Traces and watershed functions find nothing at a stream's head, then read `fwa_indexpoint()`'s measure from the stream's m (#73)

Five functions find nothing, or not the top segment, for a measure at a stream's head. `fwa_indexpoint()` returns a measure calculated from `length_metre`, not read from the stream, so about 1 nearest-stream snap in 11 gets no watershed. Reading the m fixes the second and makes the first more common, so the functions change first, then the measure. `extras/channel_width` then uses `fwa_indexpoint()` for its sample sites. Each function change gets its own migration, tests and upstream branch, and is carried to `newgraph`. The upstream texts are drafted, not sent.

## Decided at the gate

By the owner, 2026-10-24 and 2026-12-31 (in #41):

- The measure is read from the stream's m, and it changes together with the trace fix.
- `extras/channel_width/sql/fiss_stream_sample_sites_events.sql` moves onto `fwa_indexpoint()` here, with both filters `false`, so the sample sites are matched again once and not twice.

Mechanism, decided while planning on 2026-12-31:

- **The segment rule is `FWA_LocateAlong`'s** (migration `202612291625`), pending decision 2. In full, since half of it is easy to miss (review 1):

  ```sql
  -- inside: pick one segment
  WHERE s.blue_line_key = v_blkey AND s.downstream_route_measure <= v_measure + 0.01
  ORDER BY (s.downstream_route_measure <= v_measure) DESC, s.downstream_route_measure DESC
  LIMIT 1
  -- outside the LIMIT: nothing more than 1 cm past it (m_end is ST_M(ST_EndPoint(geom)))
  WHERE v_measure <= m_end + 0.01
  -- held measure
  LEAST(GREATEST(v_measure, m_start), m_end)
  ```

  The `+ 0.01` at the start finds the first segment for a measure just below a line that starts above 0. The limit stays outside the `LIMIT 1`: at the one real break (359011510, 559.5 to 595.2), inside it would pick another segment than `FWA_LocateAlong` does.
- **How each compares the start stays as it is**: the traces at 4 decimals, in the `ORDER BY` above, the two watershed functions unrounded. That decides which segment a measure just below a junction is on.
- **`FWA_UpstreamBorderCrossings` keeps its own selection**, as the issue says. It gains the line's top segment only, when the measure is within 1 cm of its end, through `a8d00b9`'s `NOT EXISTS` (that commit compared at 4 decimals). Adding 1 cm to the end of every segment instead would select two segments just above every junction, and one border name as the result would hide it (review 3). Its slice fraction is held in 0 to 1. That fraction fails today: `FWA_UpstreamBorderCrossings(359555315, 23.047877060573192)` gives "2nd arg isn't within [0,1]".
- **Two migrations, the five functions first.** The first does not touch `fwa_indexpoint()`, so its code can go upstream on its own. Its stamp cannot go before #41's two: `db/migrate.sh` would then skip them. It is offered after them, or they are stamped again. The second starts from the stream filters' body (`202612311002`), which upstream does not have yet, so its upstream branch is cut from `indexpoint-stream-filters`.
- **The second migration must also run after the filters one.** If upstream merges the point or the filters under a later stamp, running either puts the calculated measure back without an error. So the rule in `CLAUDE.md` for a late merge gains this migration, last, for both (Phase 2).
- **How to build the options not recommended below:** 1(b) takes today's selection first and the new rule only when that finds nothing. 2(b) is `a8d00b9`'s closed top, and the cases below for a recorded end, a gap and a line's start are then left out.
- **Unchanged:** `FWA_LocateAlongInterval` and `FWA_SegmentAlongInterval` (the issue), `db/schema.sql`, `CHANGES.txt`, and `channel_width_measured.sql`, which is #69.
- The issue's one comment is the session claim; nothing in it asks for work.

## Open decisions

1. **At a junction, should a trace start from one segment, or keep what it returns today?** At about half of junctions the lower segment's recorded end passes the next one's start by a few mm. A trace from exactly that point returns almost every row twice today (84 of 84 tried), so a length or count summed from it is about double. The upstream trace often also includes the stream that joins right there (13 of 24). At the other half of junctions neither happens. About 3 in 1,000 nearest-stream snaps land on such a point. The issue asks for two things that cannot both hold here: the same rows as today, and one starting segment.
   - (a) Recommended: one segment, the one that starts there, at every junction. The doubled rows go, so those totals drop by about half to the right value, and a stream joining exactly at that point is no longer counted as upstream of it. This drops the issue's "same rows" line for these points. No stored data changes until it is rebuilt. On our databases it can be undone; once merged upstream, undoing it there is the maintainer's decision.
   - (b) keep today's rows wherever a trace returns any, and change only the measures that return nothing. The doubled rows and doubled totals stay. No stored data changes, and it can be undone in the same way.
   If not answered: the build uses (a), and the upstream text says plainly which results change.
2. **Which measures should the traces and watershed functions accept near the end of a stream or in a tiny gap between two segments?** The issue leaves this to the plan gate. You chose the wider rule for `FWA_LocateAlong` on 2026-12-29.
   - (a) Recommended: the same rule as `FWA_LocateAlong`. Any measure on a stream gives a result, up to 1 cm past its end, and a measure that finds a point can also be traced. No stored data changes, and on our databases it can be undone.
   - (b) the smaller rule from October, which accepts a stream's end and no gaps. Every snapped point works. A stored end measure can still give no watershed (20 of 20 tried, all a hair above the stream's own value), and so can a measure in a gap. No stored data changes, and on our databases it can be undone.
   If not answered: the build uses (a).

## Phase 1: The five functions

- [ ] `git fetch upstream`; if `upstream/main` holds a migration this branch lacks, merge it first (level at planning, 2026-12-31)
- [ ] Baseline: each test file in its own rolled-back transaction on the loaded database, with the pending migrations applied first (their `BEGIN;` and `COMMIT;` stripped, and a grep that none is left). `psql -v ON_ERROR_ROLLBACK=on` without `ON_ERROR_STOP`; an error counts as red
- [ ] Branch `measure-at-stream-head` off `upstream/main`, in a separate worktree: no `planning/`, no issue numbers of this fork, no session trailers
- [ ] Tests first, each a scalar subquery with `IS TRUE` so that no row prints `f`:
  - `FWA_DownstreamTrace(354089767, 740.681385359615)` returns 4 rows (0 today); one metre past the head, none
  - `FWA_UpstreamBorderCrossings(356364911, 1045.8644239278228) = 'USA_49'` (null today); `(359555315, 23.047877060573192)` is null and does not fail (an error today)
  - the head of blue line 356014037: `FWA_WatershedStream` returns 1 row, not empty, and `FWA_WatershedHex` at least 1
  - a head called with its recorded end, 642.7987403468859, above the last m by float noise (360536974): both watershed functions return a result
  - one metre past a head, both watershed functions and the border function: nothing
  - a measure in a gap, (356360570, 14040.0053), both traces: rows (0 today)
  - a measure just below a line's start, 356457664 at 1399.23 (it starts at 1399.2315): `FWA_WatershedStream` and both traces accept it, no `linear_feature_id` twice in the first; nothing at 1399.22
  - a measure at an overlapped junction (356340254, 8195.38049196344): under 1(a) no `linear_feature_id` twice in either trace (red today: 17 rows for 9 segments upstream), and `FWA_WatershedStream` returns only 703717917 (today also 703717581, a piece under 1 mm); under 1(b) the rows of today
  - `FWA_UpstreamTrace(356364911, 1045.8644239278228)`: the same count as at 1045.0 (0 today). At most heads nothing is upstream, and no rows is correct
  - `FWA_NetworkTrace`, which calls the downstream trace: at a head, (354089767, 740.681385359615, 354089767, 100) returns 1 row (4 today, the wrong path); at the overlap, (356340254, 8195.38049196344, 356340254, 5000) returns each segment once (32 rows for 16 today; under 1(b) unchanged)
  - the `postgisftw` copies, which an unqualified call never reaches: `postgisftw.fwa_downstreamtrace` by name, since its body differs; the other three by equal `md5(prosrc)` in both schemas
  - a new `tests/test_FWA_Watershed.sql` for the two watershed functions, listed in `tests/README.md` with `test_FWA_DownstreamTrace.sql`, which is missing there
- [ ] Migration `measure_at_stream_head`: `CREATE OR REPLACE` for both schemas of the four, and the one `FWA_UpstreamBorderCrossings`. Start from the bodies installed by `db/schema.sql`, not from `a8d00b9`. `whse_basemapping.fwa_downstreamtrace` reads `fwa_streams` and the `postgisftw` one reads `fwa_stream_networks_sp`; keep that
- [ ] In the two watershed functions, use the held measure for `ST_LocateAlong`, `ST_LocateBetween` (up to the segment's last m, not the recorded end) and `local_segment.measure`. With the original measure there, `FWA_WatershedStream`'s last join matches the starting segment again just below a line's start, and returns it twice
- [ ] At a head `FWA_WatershedStream`'s one row is a point, since no stream is left above it. With the slice as above it was a `MultiPoint` at both heads tried, and a `GeometryCollection` when sliced to the recorded end. Return one type, test `GeometryType`, and say so in the function's comment
- [ ] Old against new, as a hash per row, in parts that run side by side and take about a minute each: segment midpoints and two-decimal measures (identical wherever today returns rows, outside overlaps); heads (rows gained, none lost); overlapped junctions (under 1(a) today's set without doubles and without the streams joining there, listed by cause; under 1(b) identical)
- [ ] The functions in this repo that call these: `FWA_NetworkTrace` and `FWA_NetworkTraceAgg` in both schemas, and `FWA_WatershedAtMeasure` (the border function). Old against new on a sample of heads, overlaps and midpoints
- [ ] Segments the border function selects 5 mm above a junction: still one
- [ ] Time per call, old against new
- [ ] Reverts, each turning a test red: the open top; the closed top with no hold; no `LIMIT 1` (under 1(a)); no 1 cm limit; the border function's fraction not held, and its head case removed
- [ ] `docs/03_functions.md`: what each trace does at a head and, under 1(a), at a junction
- [ ] Commit, and cherry-pick onto this branch. Its timestamp sorts after `202612311002`

## Phase 2: `fwa_indexpoint()`'s measure

- [ ] Branch `indexpoint-measure` off `indexpoint-stream-filters`, with Phase 1's commit on it
- [ ] Tests first: at (804254.4, 1591269.4) the measure is 1885.0632794 (replaces the pinned 1885.0653221); the measure equals the point's own m; on 111006060 and 831802657, clearly below the head, it equals the point's m and `FWA_LocateAlong` returns that point (exactly at the head only on `newgraph`, since that needs #45, which upstream lacks); snapped from (1002014.9, 1018388.1), `FWA_WatershedStream` returns 1 row and `FWA_WatershedHex` at least 1; a MultiPoint still gives its Point's result
- [ ] Migration `indexpoint_measure_from_m`: `CREATE OR REPLACE` of `whse_basemapping.fwa_indexpoint` with the same signature, from `202612311002`'s body. The measure becomes `ST_M()` of the point already returned. `postgisftw.fwa_indexpoint` passes it through and does not change
- [ ] The issue's table again, on the same 2,933 points: each function's own selection, copied from the migration, against the table it reads. Expect 0 misses, except `whse_basemapping.fwa_downstreamtrace`: it reads `fwa_streams`, which lacks about 8% of the segments a snap can land on, and its misses should be exactly those. Then call the real functions on a small sample. Do not count rows returned as the test: none is a correct answer at many heads
- [ ] Every other column identical; the measure moves by less than 1 cm, except on the two segments
- [ ] Reverts, each red: the calculated measure put back; Phase 1's migration left out
- [ ] `docs/03_functions.md` (the `geom` row says the two can differ, and the example outputs), `docs/01_usage.md` and `README.md` (the Sooke River measure)
- [ ] `CLAUDE.md`: the rule on a late merge of the point's migration and the filters one repeats this one last
- [ ] Commit, and cherry-pick here

## Phase 3: `extras/channel_width` onto `fwa_indexpoint()`

- [ ] The sample sites are not in the local database. Load them with `bcdata bc2pg --no_timestamp` (without it, a row goes into `bcdata.log`) into a scratch schema made for this, and drop only that schema at the end
- [ ] Replace both hand-written picks in `fiss_stream_sample_sites_events.sql` with `fwa_indexpoint(..., false, false)`, 150 m and 10 streams, then 100 m and 1, starting from `a8d00b9`'s version. Keep the column set and the `geometry(PointZM, 3005)` cast, and order by the function's own order
- [ ] Old against new, site by site, in rolled-back transactions with the schema name replaced and `BEGIN;` and `COMMIT;` stripped: sites gained, lost and moved to another stream, each with its cause. October's trial: 88 gained of about 63,500, 14 moved. One row per site in both
- [ ] How many sites `channel_width_measured.sql` then joins to no segment (439 before and 450 after in October), recorded for #69
- [ ] Time, old against new (37 and 105 seconds in October)
- [ ] Commit on its own upstream branch off `indexpoint-measure`, and cherry-pick here

## Phase 4: The callers, the record and the upstream texts

- [ ] Every test file with all pending migrations applied, side by side only where no two replace the same function: nothing that was `t` in the baseline is `f`, apart from the pinned measure
- [ ] The packages that call these functions: run each one's live tests through its own trial variable, one package at a time, with `NOT_CRAN=true`, and read the skips before the total. Look for a pinned measure, a count taken from a trace at a junction (under 1(a)), and a place that writes its own snap to match `fwa_indexpoint()`'s. A red one is recorded with its cause, and whether its package needs an issue of its own
- [ ] `research/fwa_position_codes.md`: a dated revision with the rule the functions now follow, the doubled rows at junctions, and the two open statements about #73 closed
- [ ] `md5(prosrc)` of every function touched is on the database what it was at planning (`findings.md`)
- [ ] `drafts.md`: for each of the three branches, an issue text with the query that shows it and the main change as a diff on `schema.sql`, and a matching pull request text. Behaviour first, nothing about the maintainer's own work. The first says which results change at junctions and in `FWA_NetworkTrace`
- [ ] Every number in them checked against `findings.md`
- [ ] Push the upstream branches to `origin` before this one, so that this branch's docs are the last built (#56), and look at the site after
- [ ] Update #73's row in #71

## Owed at the end (reported, done after merge)

- [ ] Send each upstream text once it is approved and the order in #71 reaches it: the measure only after the point and the filters are settled, and the five functions after those two as well, or stamped to suit. Upstream squashes its merges, so each stacked branch is first moved with `git rebase --onto upstream/main <the merged branch>`, checked to hold only its own change, tested again and pushed under a new name (no force push)
- [ ] Apply the pending migrations to the local loaded database, only when the owner says so. Six will be pending, in order, and the last needs the one before it
- [ ] Before they are applied to a shared database: read the grants on `fwa_indexpoint()` first, put them back after, and restart the feature service

## Validation

- [ ] Tests pass
- [ ] `/code-check` clean (each commit, or once over the branch with `/code-check branch`)
- [ ] PWF checkboxes match landed work
- [ ] `/planning-archive` on completion

How each change is proved: its tests are red on today's function and green with the migration, in a transaction that rolls back; old against new, row by row, shows that only the named measures changed; the reverts show that the tests can fail. Nothing is written to the loaded database except the scratch schema of Phase 3.
