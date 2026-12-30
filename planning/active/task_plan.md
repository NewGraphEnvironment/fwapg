# Task: `FWA_LocateAlong()` returns no point for a measure at a segment's rounded end (#45)

`FWA_LocateAlong()` returns no row for a measure that falls where one segment's recorded end and the next one's start differ by a fraction of a millimetre, or for a measure at a stream's head. In a SELECT list that drops the caller's whole row. This builds the fix on its own branch off upstream's `main`, carries it to `newgraph`, and leaves the upstream text ready for approval. #45 goes first in the order kept in #71.

## Decided at the gate

Mechanism, decided while planning on 2026-12-29:

- **`newgraph` takes upstream's `main` first.** It lacks upstream pull request 204 (migration `202611191911`). `db/migrate.sh` applies only migrations newer than the database's last one, so a database that ran this issue's migration first would skip 204's for good.
- **The fix is carried to `newgraph` now**, by cherry-pick, as #71 and `CLAUDE.md` say, not held until upstream merges. If upstream changes it, upstream's file wins at the next merge; a database that already ran our copy, or that has passed the file's timestamp, then needs a new, later migration on `newgraph` (review O2).
- **Both copies change**, `whse_basemapping` and `postgisftw`: their bodies are identical today and stay identical.
- **`CREATE OR REPLACE`, same signature**, so grants stand and pg_featureserv needs no restart.
- **Only `FWA_LocateAlong`.** The traces and watershed functions that share the stream-head gap stay in #41 item 2. The interval functions' code is not changed; they call this function, so a few rows they drop today may appear, and a whole-number measure inside a gap still gets no row from them.
- **No edit to `db/schema.sql`, `CHANGES.txt` or `docs/`.** The first is a snapshot upstream regenerates, the second is the maintainer's, and the call and its output are as documented.
- #45 has no comments beyond the session claim, so none is taken in or declined.

Decided by the owner, 2026-12-29 (answer on #45):

1. **Which fix should be offered upstream for a measure that falls between two segments?** (a): every measure on a stream gets a point, stream heads included. Two conditions:
   - Before the text is drafted, list what each package that calls the function needs from it now and is likely to need later, and check that (a) covers each. Done: `findings.md`, "What each caller needs". It found one case the planned rule missed, which the fix now covers.
   - The upstream text asks the maintainer which fix to use, in an existing issue if one fits, else a new one. None fits (`findings.md`, "Where to ask upstream"), so the draft is a new issue.

## Phase 1: Bring upstream's `main` into this branch

- [x] `git fetch upstream && git merge upstream/main`; the merge brings three files (migration `202611191911__slicewatershedatpoint_clamp.sql`, `tests/README.md`, `tests/test_FWA_WatershedAtMeasure.sql`) and nothing else. If upstream has moved further, read what came in and note it (upstream had not moved further)

## Phase 2: The fix, on a branch off upstream's `main`

- [x] Branch `locatealong-segment-gap` off `upstream/main`, in a separate worktree. It carries no `planning/`, no issue numbers of this fork and no session trailers
- [x] Tests first, in `tests/test_FWA_LocateAlong.sql`: end the existing line with `;`, then add the cases below, each a scalar subquery with `IS TRUE`, so an empty result prints `f` and not nothing. Two more were added for a stream that starts above 0 (356457664 at 1399.23 and 1399.22)
  - the reported measure, blue line 360611439 at 1153.64: one point
  - a measure in the gap (blue line 356360570 at 14040.0053): one point, the end of segment 703862843
  - a junction measure (356360570 at 14040.0058125527): the start of segment 703862887
  - a stream's head (356067104 at 143.22395295247208): one point
  - 1 m past that head: no row
  - a start rounded to just below itself, where the segments overlap (356300002 at 12.7759): one point (review A1)
  - the one real break in a line (359011510, 559.5068585 to 595.156957): one point at 559.516, no row at 559.52 (review A2)
  - `postgisftw` returns the same point as `whse_basemapping` at the reported measure
- [x] Run them on the loaded database against today's function and record which are red: the reported measure, the gap, the head, the rounded start, 559.516 and the `postgisftw` case should be. They were, and so was 1399.23
- [x] Migration from `db/create_migration.sh locatealong_segment_gap`, both functions by the rule chosen above. Keep the 4-decimal rounding on the segment's start with the clamp at both ends: together they place a measure rounded to just below a line's first segment (1,099 lines start above 0). `LIMIT 1` is what keeps upstream issue 81's case at one row (review S1) `202612291625`. Changed after the caller check: the limit is 1 cm below a line's first segment as well as above its end
- [x] Build the trial: a migration carries its own `BEGIN;` and `COMMIT;`, which would end an outer transaction and leave the change in the database. Strip both from a copy and grep that none is left before running anything (review B1)
- [x] Run the tests one transaction per test file, each rolled back, with these applied first, stripped the same way: `202610131654`, `202610240132`, `202611191911`, then the new one. When this was planned the local database had run none of them (it has since run the first two), so without the first three `test_FWA_IndexPoint.sql` prints two `f` and `test_FWA_WatershedAtMeasure.sql` errors. Leave out `202611131236`, which rebuilds a table (review G1)
- [x] Take a baseline the same way without the new migration. With it, every `FWA_LocateAlong` and `FWA_IndexPoint` line reads `t`, and no line of another file turns from `t` to `f` (`test_hydroshed.sql` prints an empty value both before and after)
- [x] Three reverts, each turning a test red: the lower clamp removed, the upper clamp removed, and the 1 cm limit raised to 1 m or more. Six were run, the other three for the rule below a line's start; each turned a test red
- [x] After every run, `md5(prosrc)` of both functions on the database is still `a1e4e47e17c0ced74aa073690f2b7e3f`
- [x] Phase 3's measurement, before the push (review O1)
- [ ] `/code-check`, commit, push the branch to `origin`. No upstream pull request

## Phase 3: Measure old against new

- [x] Before the text is drafted: list what each caller needs now and later, and check the fix covers each (condition on decision 1)
- [x] Script in the scratchpad, both rules as temporary functions, run on several samples of blue lines side by side, each about a minute: counts of no-point before and after, points lost and points moved, at segment starts, ends, 4- and 2-decimal ends, starts at 4 decimals, gap middles, midpoints, heads, and 1 m past heads
- [x] Lost and moved are both 0, or each one is explained (both 0)
- [x] Whole-number measures that gain a point, province-wide, since the maintainer's two other packages call this function mostly with whole numbers (18,901)
- [x] Time per call, old against new, on the same 10,000 measures
- [x] Record the numbers in `findings.md`

## Phase 4: Carry it to this branch

- [x] Cherry-pick the Phase 2 commit or commits; the migration's timestamp sorts after `202611191911`
- [x] `research/fwa_position_codes.md`: a dated revision under "A stream's head is outside `[downstream, upstream)`" with the boundary-gap counts and the new rule, and a correction to both paragraphs there that say the #41 migration gives functions that rule: it was not merged, and only the `FWA_SliceWatershedAtPoint` clamp has been since, as 204 (review G4)

## Phase 5: The upstream text, drafted and not sent

- [x] `drafts.md`: an issue (what happens, a query that shows it, the change as a diff on `schema.sql`, on offer as a pull request) and a matching pull request body with the migration, the shape agreed on upstream's 204 and 205. It states what was measured, says nothing of the maintainer's own work, and names no repo of ours but the branch
- [x] Check every number in it against Phase 3
- [x] The draft stays in `drafts.md`, and is posted nowhere, #45's body included, until its text is approved (review G2)

## Owed at the end (reported, done after merge)

- [ ] Once the text is approved: put it in #45's body in place of the first draft, then send the upstream issue and pull request
- [ ] Mark #45 done by hand once the upstream text is sent, update the rows in #71, and in #41 tick off that `newgraph` has 204 and change "cherry-picked onto `newgraph` after he merges it" to match #71
- [ ] Tell the `link` package's repo: its workaround keeps working, and takes this function's point where it used its own. Its test "a measure in FWA's segment gap still gets a point" will skip once a database has the fix, so the workaround's own arm goes untested
- [ ] Apply the pending migrations to the local loaded database, only when the owner says so: `202611191911` and `202612291625` are left

## Validation

- [x] Tests pass
- [x] `/code-check` clean, ended by enumeration at round 4 (each commit, or once over the branch with `/code-check branch`)
- [ ] PWF checkboxes match landed work
- [ ] `/planning-archive` on completion

How each change is proved: the tests go red on today's function and green with the migration, in a transaction that rolls back; the old-against-new samples show no point lost or moved; the reverts show the tests can fail.
