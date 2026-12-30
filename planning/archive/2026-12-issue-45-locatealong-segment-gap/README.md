## Outcome

`FWA_LocateAlong()` returned nothing for a measure in the few mm where two segments do not quite meet, for some measures rounded to just below a segment's start, and at a stream's head. Migration `202612291625` takes the highest segment starting at or below the measure and holds the measure within that segment's m values. It returns nothing more than 1 cm from the stream. The same change is on `locatealong-segment-gap`, cut from upstream's `main`, and the text that asks the maintainer which of two fixes to use is in `drafts.md`, not sent. Checking what each calling package needs, before writing that text, found a case the planned rule missed: a measure up to 1 cm below the start of a line that starts above 0. What is known about the gaps is in `research/fwa_position_codes.md`, "Segments do not quite meet".

## Measurement

- Two-decimal measures beside a boundary: 242 of 10,227 sampled returned nothing, now 0. The smaller fix, a closed top, leaves 223, which is why it was not chosen.
- Stored barrier positions: 100 of 150,000 returned nothing, now 0 (87 with the smaller fix). The planned rule left 2, both just below a line's start, and the rule was changed because of them.
- Whole-number measures, whole province: 18,901 gain a point, none is lost.
- 63,642 sampled measures that already returned a point return the same one, byte for byte.
- Time per call: 0.06 ms before and after.
- The review found nothing in the function or tests in four rounds. Its 12 findings were all statements in these files, mostly a caller's measure described from the line that reads it and not the line that makes it.

## Evidence

`findings.md`, "Built and measured": temporary functions and rolled-back transactions on the loaded provincial database. No run logs were kept.

## Owed

- Once the text is approved: put it in #45's body in place of the first draft, then send the upstream issue and pull request
- Mark #45 done by hand once the upstream text is sent, update the rows in #71, and in #41 tick off that `newgraph` has 204 and change "cherry-picked onto `newgraph` after he merges it" to match #71
- Tell the `link` package's repo: its workaround keeps working, and takes this function's point where it used its own. Its test "a measure in FWA's segment gap still gets a point" will skip once a database has the fix, so the workaround's own arm goes untested
- Apply the pending migrations to the local loaded database, only when the owner says so: `202611191911` and `202612291625` are left

Closed by: the pull request for branch 45-fwa-locatealong-returns-no-point-for-a-m
