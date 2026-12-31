# Code check of #41, round 2, 2026-12-31

## Checklist read

- `code-check-infra.md`: in full.
- `code-check-python.md`: in full.
- `code-check-r.md`: 2 headings read ("Postgres row order is never fixed unless the query fixes it, ..."; "A CTE used once can re-run for every outer row"), 140 not.
- `code-check-shell.md`: 3 headings read ("psql does not interpolate ...", "`git diff a..b` compares TIPS ...", "On a fork, `main` may track upstream by design ..."), 76 not.
- `code-check-spatial.md`: 7 headings read ("A point on a polygon edge can test outside on arm64 and inside on amd64", "FWA `upstream_route_measure` misses the next segment's start", "FWA main flow is not edge type 1000 alone", "FWA lookup area follows watershed codes, ...", "A relation between FWA watershed codes is not a place", "A Freshwater Atlas main stem's downstream end ...", "A name is not a key ..."), 96 not.
- `code-check.md`: the prose of all 14 H3 under Mechanisms (table rows skipped), plus "Documentation Staleness" and "Test the cold/create path of idempotent code, not just the warm no-op"; 23 not.
- One gap: the synced conventions part of `CLAUDE.md` was read as loaded in the session, not from the changed-files dump. This branch adds one line to `CLAUDE.md`, above that part, and that was read from the file.

index, diff and changed files read from file, with that gap

## Findings

- **[severity: fragile]** `docs/03_functions.md:230`, `db/migrations/202612310959__indexpoint_point_z.sql:7-8`, `planning/active/drafts.md:45` and `:57`, `research/fwa_position_codes.md:66`, `planning/active/task_plan.md:26`: the difference between the returned measure and the m of the point is stated as a general limit ("a few mm", "up to 3.8 mm", "up to 4 mm"). It is the largest value in the 14,640 sampled rows, and it does not hold for the province. Over all 4,907,191 segments the function can return (edge type not 6010), `length_metre` against the segment's own m range differs by more than 3.8 mm on 379, by 5 to 9.3 mm on 72, and by 175.2 m and 81.6 m on two:
  - segment 111006060 (blue line 380887761): `length_metre` 416.84, m range 241.62. For a point at 99% of the segment, the new function returns measure 684.58 and a point whose m is 511.11. The segment and the line's m there end at 513.53, and `FWA_LocateAlong(380887761, 684.58)` returns nothing.
  - segment 831802657 (blue line 360726990): `length_metre` 136.99, m range 218.56. The same point gives measure 1454.18 and m 1534.93.

  The returned measure on these two is an existing fault, not caused by this branch. What this branch adds is the statement that the two agree to a few mm, in the user docs and in two texts meant for the upstream maintainer, and a point whose m now shows the difference. A reader who treats them as interchangeable is wrong by up to 175 m there. `research/fwa_position_codes.md:66` also disagrees with its own section, which gives up to 4.6 mm on FISS sample sites two bullets above. `drafts.md:45` is right in its bracket ("at most in those rows") and too wide before it. The same limit is in the body of #73 ("up to 4 mm") and in the message of the point's commit on both branches. The two segments belong in #73, since reading the measure from m changes them by metres, not millimetres.
  - **Rule:** code-check.md "A fixture that cannot reach the failure mode" ; code-check-spatial.md "FWA `upstream_route_measure` misses the next segment's start"

- **[severity: fragile]** `tests/test_FWA_IndexPoint.sql:102` ("by default, nothing is excluded"): the case cannot fail for `include_disconnected`. With only the `whse_basemapping` function's `include_disconnected` default changed to `false`, the file still prints 21 `t`, while `FWA_IndexPoint(<the Teanook Lake point>, 300, 3)` drops the lake (2 rows, not 3). No disconnected stream is among the 5 streams at the point the case uses, and the older Teanook Lake case goes through `postgisftw`, which passes the option explicitly. The other three defaults are covered: changing each turns one case red. Comparing at the Teanook Lake point as well would cover it.
  - **Rule:** code-check.md "A fixture that cannot reach the failure mode"

No bug found in the SQL of the two migrations. No finding is on a line an earlier round changed.

## What was run

Read-only queries, or rolled-back transactions through the trial script, one at a time. The four function md5s on the database were unchanged afterwards.

- `test_FWA_IndexPoint.sql` with the four pending migrations: 21 of 21.
- The reverts table: all ten recorded mutants were read as diffs against the migrations and run again. Each gives the red cases the table lists.
- Four more mutants, one per default: three red, one not (the second finding).
- Time per point, 5 streams, 13 interleaved runs of 489 points: about 2.2 ms before, 2.0 ms with the point's migration, 1.5 ms with both. The order in `findings.md` holds; the machine was busy.
- The independent query: not run again. Its recorded output adds up to 14,631 rows each way, 14,640 unfiltered, 1,363 excluded, and none on one side only.
- `drafts.md` against its sources: the "now" point output, that `ST_LineMerge` drops the m and `ST_ClosestPoint` gives a 2D point, the 2D cast error, the z in GeoJSON, and what upstream issues 86 and 161 and the comments on 201 say. All hold apart from the first finding.
- The branch's migrations, tests and docs pages are the same as on `indexpoint-stream-filters`.
- The three callers in `extras/` read attributes, or drop z and m before use, as `findings.md` says.
- Added lines were searched for home paths, addresses, hardware sizes, host labels and credentials: nothing found.
