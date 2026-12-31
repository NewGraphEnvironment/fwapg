# Task: `fwa_indexpoint()` follow-ups: the point's z, then the stream filters (#41)

Most of the `fwa_indexpoint()` rework was not merged upstream. What is left goes there one fix at a time. The tie-break and the slice limit are merged, and `FWA_LocateAlong` is #45. This builds the two pieces that change `fwa_indexpoint()` itself: a returned point that keeps the stream's z and m (upstream issue 161), and two options for which streams are returned (upstream issue 86). Each gets its own migration, tests and upstream branch, and both are carried to `newgraph`. The upstream texts are drafted, not sent.

## Decided at the gate

By the owner, 2026-10-24, on the earlier rework and kept:

- **Filters:** `include_disconnected` and `include_null_localcodes`, applied before the nearest segment of each stream is picked, both defaulting to today's rows. `match_type = flow`, a better `bc_ind` and a marine flag stay out.
- **The measure is read from the stream's m.** Decision 1 below asks when, not whether.

Mechanism, decided while planning on 2026-12-30:

- **The point first, then the filters.** The first is a small `CREATE OR REPLACE` with the same signature. The second changes the signature. Both replace the same function body, so the second branch is cut from the first and is offered only once the first is settled.
- **Split out: the other functions that take a measure.** `FWA_UpstreamTrace`, `FWA_DownstreamTrace`, `FWA_WatershedHex`, `FWA_WatershedStream` and `FWA_UpstreamBorderCrossings` find nothing, or not the top segment, at a stream's head. It is a fault of its own today (about 1 nearest-stream snap in 10) and changes nine function bodies, so it gets its own issue (Phase 1). It is item 2 of #41's list.
- **The filters migration can run twice.** It drops the old signatures with `IF EXISTS` and creates the new ones with `CREATE OR REPLACE`. If upstream merges it under another timestamp, `newgraph` gets both files and the second must not fail.
- **The point's migration must not run after the filters one** (review 3, checked). It would add a 3-argument function beside the 5-argument one, and every existing call then fails with "is not unique". If upstream merges the point under a timestamp later than the filters migration on `newgraph`, the same merge adds a later `newgraph` migration that repeats the filters one.
- **The point is PointZM**, not PointZ: the stream's own m comes with it, and a later change of the measure then needs no second change of type.
- **The watershed-group boundary error is fixed in the filters migration.** A point exactly on the line between two groups fails with "more than one row returned by a subquery". The in-BC flag becomes an `EXISTS`; upstream issue 86 also discusses that flag.
- **The PCIC crosswalk keeps its own pick**: it also leaves out segments with no watershed, which the filters do not (`research/fwa_position_codes.md`).
- **`docs/` changes with each function**, because the example in `docs/01_usage.md` casts the point to a 2D type and would fail. No edit to `db/schema.sql` or `CHANGES.txt`.
- #41's comments: the first lists follow-ups in three packages, all closed; Phase 4 runs their tests against this change. The second is the session claim.

## Open decisions

1. **When should the measure `fwa_indexpoint()` returns change?** You chose in October to read it from the stream's own m; this asks when. In every option, a query that stores the returned point in a 2D column fails until it adds `ST_Force2D`; the only one found is an example in the docs, fixed here. Today it is calculated from the segment's length, and is up to 4 mm off. Of 2,930 random points snapped to their nearest stream, 257 have a measure at which `FWA_WatershedAtMeasure` finds no point. Reading the m fixes all 257, but the trace functions then find nothing for 525 of the points, against 281 now, until they are fixed at stream heads.
   - (a) Recommended: add the z now, and change the measure together with the trace fix, as the next issue. No measure moves in this step. Until then the 257 stay without a watershed, and the point's own m and the returned measure differ by up to 4 mm. No stored data changes, and on our databases it can be undone.
   - (b) change the measure now, with the z. The 257 get a watershed at once, and 244 more points get no trace until the next issue. Newly returned measures move by up to 4 mm; stored ones do not change until they are rebuilt. On our databases it can be undone.
   - (c) fix the trace functions first, in this pull request, then change the measure with the z. Both problems go at once, but the pull request is several times larger and the z reaches upstream one step later. No stored data changes until it is rebuilt, and on our databases it can be undone.
   If not answered: the build uses (a). Nothing goes upstream until its text is approved, whichever is chosen.
2. **Should the channel width script use `fwa_indexpoint()` now?** You chose that in October, so that the script and the function match a sample site to a stream the same way. The filters built here make it possible. In October's trial it matched 88 more of about 63,500 sites, 14 sites changed stream, and the step went from 37 to 105 seconds.
   - (a) Recommended: leave the script as it is, and put the change in the issue for the measure, so the sites are matched again once and not twice. No channel width changes now.
   - (b) change it here, on its own upstream branch. The next time channel widths are rebuilt, a few sites match differently. The current table is not touched, and the change can be undone.
   If not answered: the build leaves it, as (a).

## Phase 1: Set up, and the issue for the split-out piece

- [ ] `git fetch upstream`; if `upstream/main` holds a migration this branch lacks, merge it first (level at planning, 2026-12-30)
- [ ] Open the issue for the split-out piece: the five functions at a stream's head, then the measure read from m (left out under (b)). Its body carries the numbers from `findings.md`, the channel width change (left out under 2(b)), the rule that `a8d00b9` used, its test cases and the phases, so it can be built from the body alone
- [ ] Add it to #71 as a member after #41, and note in #41's list that item 2's remainder moved there
- [ ] Baseline on the loaded database, each test file in its own transaction that rolls back, one after another, with the pending migrations applied first (their own `BEGIN;` and `COMMIT;` stripped, and a grep that none is left). Read `fwapg.db_version` for what is pending; at planning it was `202611191911` and `202612291625`. Use `psql -v ON_ERROR_ROLLBACK=on` without `ON_ERROR_STOP`, and count an error as red: otherwise the first error hides every later result in its transaction (review 6)

## Phase 2: The point keeps z and m

- [ ] Branch `indexpoint-point-z` off `upstream/main`, in a separate worktree. No `planning/`, no issue numbers of this fork, no session trailers
- [ ] Tests first in `tests/test_FWA_IndexPoint.sql`, each a scalar subquery with `IS TRUE` so that no row prints `f`. Only the z and m cases are red today; the last two hold what must not change
  - the point has z and m, in BC Albers (red today)
  - it is within 1e-6 m of the closest point on the matched segment, and its z is between that segment's lowest and highest (the z half red today)
  - the measure is the one returned before, pinned at a point where the two ways of calculating it differ by about 2 mm (804254.4, 1591269.4). Under (b) or (c): the measure equals the point's m
  - a MultiPoint input gives the same point and measure as its Point. Select the columns: an inlined function does not compute one that nobody reads
- [ ] Migration `indexpoint_point_z`: `CREATE OR REPLACE` of `whse_basemapping.fwa_indexpoint`, starting from `202610240132`'s body. Drop `ST_LineMerge`, which loses the m, and return `ST_LineInterpolatePoint` at the fraction of the closest point. The measure's expression stays. `postgisftw.fwa_indexpoint` passes the result through and does not change
- [ ] `docs/03_functions.md` (the `geom` row, that its m can differ from the returned measure by a few mm under 1(a), and the two example outputs) and `docs/01_usage.md` (the 2D cast becomes `ST_Force2D(i.geom)::geometry(Point, 3005) AS geom`; without the `AS` the column is named `st_force2d`)
- [ ] The Sooke River example, in both files and `README.md`, prints 350.2530543284006, but today's function already gives 350.300359816298. Update it, calling `postgisftw.` by name, and say in the commit message that the old output came from older data and not from this change. Leave the hydrometric tables in `01_usage.md`, which need an outside download
- [ ] Old against new on the 2,933 random points at 5 streams each: every column but `geom` identical, and the 2D position within 1e-6 m
- [ ] Reverts, each turning a test red: `ST_LineMerge` put back; `ST_ClosestPoint` put back as the point; the measure read from m (the pinned measure, under 1(a)); `ST_LineLocatePoint` given the input itself (the MultiPoint case errors)
- [ ] `/code-check`, commit

## Phase 3: The stream filters

- [ ] Branch `indexpoint-stream-filters` off `indexpoint-point-z`
- [ ] Tests first, taken from `a8d00b9`. Red today, as errors: the calls that use a flag, and the boundary point
  - `include_disconnected => false` leaves out Teanook Lake (354094227) and still returns the next streams
  - `include_null_localcodes => false` returns blue line 359010948 on segment 44074564, not on its nearest segment, which has no local code
  - with no flags given, the rows equal those with both `true`, and are not empty
  - calls with 1, 3 and 5 arguments and with named arguments resolve, and `postgisftw` passes both flags on
  - a point on a watershed-group boundary (991961.3809999991, 1065362.4670000002) returns one row
- [ ] Migration `indexpoint_stream_filters`: both functions, both comments, the filters beside `edge_type != 6010` inside the 100-nearest search, written as in `a8d00b9`: `($4 OR NOT str.wscode_ltree <@ '999'::public.ltree)` and `($5 OR str.localcode_ltree IS NOT NULL)`, and the `EXISTS` for the in-BC flag. `postgisftw` calls the other by its full name. Do not take `a8d00b9`'s change of the measure under 1(a)
- [ ] Apply it twice in one rolled-back transaction: the second run does not fail, and one function of each name is left. Then the point's migration once more: record that a 1-argument call is now ambiguous, which is why the rule above exists
- [ ] `docs/03_functions.md`: both parameters, and that they apply before the per-stream pick
- [ ] Old against new, no flags: identical on the 2,933 points. With both flags `false`: equal, row for row, to an independent query that filters before the pick
- [ ] Time per call, old against new, no flags, on the same points, interleaved
- [ ] Reverts, each red: the filters moved after the pick, each filter removed, the `EXISTS` put back to a join
- [ ] `/code-check`, commit

## Phase 4: Carry both here, and check the callers

- [ ] Cherry-pick both commits. Check that both timestamps sort after `202612291625`
- [ ] All tests with every pending migration applied, in rolled-back transactions one after another: every line of `test_FWA_IndexPoint.sql` and `test_FWA_LocateAlong.sql` reads `t`, and no line of another file that read `t` in the Phase 1 baseline has changed
- [ ] The `wet` and `link` packages turn on their own tests of the rework once the function has `include_disconnected`, which comes true here before the measure changes. Run those tests against the four migrations through each package's trial variable, one package at a time (it rolls back). `wet`: `WET_FWAPG_TRIAL` takes one file, so join the four in a scratch file with every `BEGIN;` and `COMMIT;` removed, and run `test-wet_station_snap.R`. `link`: `LNK_FWAPG_TRIAL` takes the four absolute paths joined with `:`; run `test-lnk_fwapg_gate.R`. A red one is recorded with its cause, and decides whether that package needs an issue before a database is migrated
- [ ] No caller found while planning writes the point to a 2D column, except the example in the docs (`findings.md`, "Who uses the point"). Check `fresh` and the extras again at build time
- [ ] `research/fwa_position_codes.md`: a dated revision with the stream-head numbers for the trace functions, and which parts of the rework are now on `newgraph`
- [ ] After every run, `md5(prosrc)` of both `fwa_indexpoint` functions and both `fwa_locatealong` functions on the database is what it was at planning (`findings.md`)

## Phase 5: The upstream texts, drafted and not sent

- [ ] `drafts.md`, one set for each piece, in the shape agreed on upstream's 204 and 205: an issue comment (161, 86) with the change as a diff on `schema.sql`, and a matching pull request body. Short, the behaviour first, nothing about the maintainer's own work. The first says that a 2D column needs `ST_Force2D`, that web service coordinates gain a z, and under 1(a) that the point's m can differ from the measure by a few mm. The second says that the functions are dropped and recreated, so any grants on them are reset and `pg_featureserv` may need a restart
- [ ] Every number in them checked against `findings.md`
- [ ] Push both upstream branches to `origin` before this branch: creating or pushing a branch can publish the docs site (#56), so this branch's docs should be the last ones built. Look at the site after

## Owed at the end (reported, done after merge)

- [ ] Send the first text once it is approved and #71's order reaches it, then the second once the first is settled. Upstream squashes its merges, so first move the second branch: `git rebase --onto upstream/main indexpoint-point-z indexpoint-stream-filters`, check that its diff holds one migration, run its tests again, and push it under a new branch name (no force push)
- [ ] Update #41's list and its row in #71. #41 stays open until both are sent
- [ ] Apply the pending migrations to the local loaded database, only when the owner says so
- [ ] Where the filters migration is applied to a shared database: read the grants on both functions first, put them back after, and restart `pg_featureserv`. The grants there were not read while planning

## Validation

- [ ] Tests pass
- [ ] `/code-check` clean (each commit, or once over the branch with `/code-check branch`)
- [ ] PWF checkboxes match landed work
- [ ] `/planning-archive` on completion

How each change is proved: its tests are red on today's function and green with the migration, in a transaction that rolls back; the old-against-new comparison shows nothing else moved; the reverts show that the tests can fail. Trials that replace a function run one after another, since each holds its lock until it rolls back; read-only and temporary-function measurements run side by side, each about a minute or less.
