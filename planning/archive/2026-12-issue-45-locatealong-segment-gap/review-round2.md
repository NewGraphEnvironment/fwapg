# Code check, round 2 (#45)

## Checklist read

- code-check-infra.md: in full
- code-check-python.md: in full
- code-check.md: the prose of all 14 headings under "Mechanisms", table rows and evidence blocks skipped; "Documentation Staleness" and "An assertion that matches an interpolated value cannot see the claim around it"; the other 25 from the index only
- code-check-spatial.md: "FWA `upstream_route_measure` misses the next segment's start" and "FWA main flow is not edge type 1000 alone"; the others from the index only
- code-check-r.md: "Postgres row order is never fixed unless the query fixes it, so a pick, a float sum and a presence check can each depend on it" (most of it); the others from the index only
- code-check-shell.md: "psql does not interpolate `:'var'` inside a dollar-quoted string, and `\quit N` exits 0"; the others from the index only
- index: headings used from the copy in the repo's `CLAUDE.md`; diff read from file in full; changed files read as the diff plus the tree, not from the combined file

## Findings

Nothing wrong in what the function returns, the tests, the migration, the research note or the upstream draft. The three findings are statements in the planning files. None is in a line round 1 changed.

- **[severity: bug]** planning/active/findings.md:148 and :149 — "the measure rounded up to a whole metre" is not what `bcfishobs` or the PSCIS script passes. Both compute `CEIL(GREATEST(segment start, FLOOR(LEAST(segment end, measure))))`, which rounds the measure **down**; only where that falls below the segment's start does it take the start, rounded up. (`bcfishobs` `sql/process.sql` line 539; PSCIS in `02_pscis_streams_150m.sql` lines 65 to 70, which fills the column the calls in `04_pscis.sql` read.) The exception in the same cells is right as counted: 23 lines whose top segment's start, rounded up, passes the head by more than 1 cm (re-run: 7 + 4 + 5 + 3 + 4). Read as written, though, an observation in the last part-metre of almost any line would pass its head, not only on those 23.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies"

- **[severity: bug]** planning/active/findings.md:121 — The fish observations row (81,264 run, 0 with no point today) cannot show a miss. `bcfishobs` fills that table with `FWA_LocateAlong` in its SELECT list, so an observation with no point was dropped before it was stored: 0 is true by construction. The `fresh` repo's `research/bcfishobs_observations.md` measured the loss: 375,965 matches in each of two builds, 375,959 and 375,963 stored, for this reason. So the row reads as "this caller loses nothing today" when it loses a few rows a build, and it is no evidence for the "no dropped observations" cell in the caller table. The row needs that said, or to go. PSCIS points matched to the nearest stream are stored the same way, so the crossings row can under-count too; the barrier rows are not affected, since `link` keeps a barrier with no point.
  - **Rule:** code-check.md "Verification that reads its own output"

- **[severity: fragile]** planning/active/task_plan.md:54 — "the maintainer's two other packages call this function with whole numbers only" is false for `bcfishpass`. `barriers_user_definite.sql` passes `user_barriers_definite.downstream_route_measure`, a double precision column, and 2 of its 227 rows today are fractional (463.62 and 2615.14). findings.md's own caller table says "measures from a file". The province-wide whole-number count itself is right; it just does not cover every measure those packages send.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies"

Noted, not a defect in the work: planning/active/progress.md:8 stops mid-sentence ("paste the block under"), so the resume step it names is missing.

## Checked and right

**Round 1's fixes**
- 622 + 246 + 13 + 18,020 = 18,901, and 246 is the sum of the five saved `INTERVAL` counts. Both interval functions join on `start <= m < end`, so the sentence about them holds.
- 1.8e-12 at heads matches the five saved outputs. 12,102 of 255,011 heads is 4.7%, "about 1 head in 20".
- The `wet` row: every measure within 1 cm of a segment gets a point (sweep below).
- The draft's fix 2, the pull request's first paragraph, the migration's comment and the research note's sentence on lines that start above 0 each match the code, which applies the 1 cm below the start of any stream.
- The upstream branch and this one hold the same migration and tests, the changed comment included.

**Function, probed with temporary functions only**
- A new sweep of 45,794 measures on a residue class no earlier sample used, at 10.1, 9.9, 0.06 and 0.04 mm off segment starts and ends, whole metres, one and three decimals, and random points: none of the 30,370 points found today lost or moved, and a point came back exactly when the measure is within 1 cm of a segment, with no exception either way. The largest difference in m was 9.9 mm.
- 0, -0.01 and -0.0101 on a line that starts at 0; both sides of the one real break; both limits at a head; an unknown line; 1e300, infinity, NaN and NULL: a point or nothing, as the text says.
- One case to know of: just below the upper side of the real break, 595.1569 returns nothing, because the lower segment is taken first; 595.15695 returns the start. The text claims the 1 cm only for the start of a stream, so it is not wrong.
- The five measures and the head that the `fresh` notes name: 0 points today, 1 each with the fix.
- Both functions on the database still have the recorded md5.

**Numbers**
- The sampled table, its 63,642, the (b) column, the stored-position table, the boundary counts' sum (3,124,152) and split, and the 7 red of 12 test lines all follow from the saved outputs. Each of the six reverts has at least one `f`.
- The draft's diff hunk counts (16 and 25 lines, offset 9) are right. Upstream's 79 and 61 are open, 81 is closed and about two rows for one measure, and the maintainer did ask on 204 for the issue-plus-pull-request form.

**Callers**
- GitHub code search, fresh clones of the two upstream packages and the local checkouts turned up no public caller whose kind of call the table lacks. One restoration repo reaches the function through `fwapgr`, which has a row.
- The `link` test named in the plan does skip once the gap is gone. The tests in `link` and `fresh` that need a head to resolve are helped by the fix.

**Not checked**
- The time per call (no saved output, machine loaded), the 6,370,020 two-decimal count, and the first "Measured" section's sampled tables.

**Private text**
- The diff's added lines were searched for home paths, host names, addresses, credentials and private repo names, and the six of our repos behind the caller table's rows are public. Nothing found.
