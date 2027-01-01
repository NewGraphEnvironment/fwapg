# Code check of #41, round 1, 2026-12-31

## Checklist read

- `code-check-infra.md`: in full.
- `code-check-python.md`: in full.
- `code-check-r.md`: 2 headings read ("Postgres row order is never fixed unless the query fixes it, ..."; "A CTE used once can re-run for every outer row"), 140 not.
- `code-check-shell.md`: 4 headings read ("psql does not interpolate ...", "`git diff a..b` compares TIPS ...", "On a fork, `main` may track upstream by design ...", and the first part of "`gh` CLI"), 75 not.
- `code-check-spatial.md`: 7 headings read ("A point on a polygon edge can test outside on arm64 and inside on amd64", the three that start with "FWA", "A relation between FWA watershed codes is not a place", "A Freshwater Atlas main stem's downstream end ...", "A name is not a key ..."), 96 not.
- `code-check.md`: the prose of all 14 H3 under Mechanisms (table rows skipped), plus "Documentation Staleness" and "Do not edit files a long test run is reading"; 23 not.
- One gap: of the changed files, the synced conventions part of `CLAUDE.md` was read as loaded in the session, not from the file; this branch changes one line of `CLAUDE.md`, above that part. Long lines of the two docs pages were cut at 150 to 330 characters outside the changed sections.

index, diff and changed files read from file, with that gap

## Findings

- **[severity: fragile]** `extras/pcic_crosswalk/README.md:84` ("`FWA_IndexPoint` keeps one segment per stream and can exclude only `6010`", step 3, Snapping) and `extras/pcic_crosswalk/sql/pcic_crosswalk02_candidates.sql:7` ("cannot exclude any but 6010"): both sentences are false once `202612311002` is applied, and the branch does not touch either file. They are the stated reason that the job has its own search, so a reader is told the function cannot do what this branch adds. The job still needs its own pick, for the reason the research note gives: the options do not cover segments with no fundamental watershed or edge type 1425. The 651 streams were counted without the options.
  - **Rule:** code-check.md "Documentation Staleness"

- **[severity: fragile]** `research/fwa_position_codes.md:37` and `:47`: two present-tense statements now contradict the sentences this branch adds to the same file. Under "`fwa_indexpoint()` keeps one segment per stream, then you filter", the first paragraph still says it "can exclude only edge type 6010", while the next one now says the options are on `newgraph`. In the "Revised again 2026-10-24" paragraph, "`fwa_indexpoint` builds its point with `ST_ClosestPoint`, which drops the line's z and m" is no longer so on `newgraph`, while the `ST_LineMerge` bullet now says it returns a PointZM. Someone who reads only the earlier paragraph takes the old behaviour as current.
  - **Rule:** code-check.md "Documentation Staleness"

- **[severity: fragile]** `planning/active/findings.md:77`, the "Time per point" bullet under "Built and measured 2026-12-31": a hardware size of the machine used, in a public repo. The timing does not depend on it.
  - **Rule:** none

No bug found in the two migrations, the tests, the docs examples or the drafted diffs.

## What was run

In rolled-back transactions through the trial script; the four function md5s on the database were unchanged after each run.

- `test_FWA_IndexPoint.sql` 21 of 21 and `test_FWA_LocateAlong.sql` 12 of 12, with the four pending migrations applied.
- The 2,933 random points again: 14,640 rows before and after, and the measure, distance, in-BC flag, blue line and name are equal on all of them. The point moves by at most 2.3e-10 m, every point is ZM, and its m is at most 3.8 mm from the measure. Both options `false`: 14,631 rows, 1,363 unfiltered rows excluded, 26 streams kept on another segment.
- Every changed example output that was checked matches: Sooke River, the six rows of the second example in `docs/03_functions.md`, and the outputs quoted in both drafted comments. The `ST_Force2D` cast loads into a 2D column.
- Both drafted diffs apply, one after the other, to `schema.sql` on upstream's `main` at the line numbers they give.
- The filters migration runs twice. The point's migration after it makes a one-argument call fail with "is not unique", and running the filters one again repairs it, as `CLAUDE.md` says.
- A point on a group boundary: of 305 boundary vertices from five groups, all test as in BC on this database, which is arm64. amd64 was not tried.
- A null point and an empty point return no rows. No segment has a null watershed code, so `include_disconnected => false` drops nothing else.

Not run: the reverts table, the timings, the row-for-row comparison with the independent query, and the `wet` and `link` package tests.
