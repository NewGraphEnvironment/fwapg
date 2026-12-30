# Code check, round 1 (#45)

## Checklist read

- code-check-infra.md: in full
- code-check-python.md: in full
- code-check.md: the prose of all 14 headings under "Mechanisms", table rows skipped; the headings outside "Mechanisms" were read from the index only
- code-check-spatial.md: "FWA `upstream_route_measure` misses the next segment's start"; the other headings from the index only
- code-check-r.md: "Verify a float-formatting fix in its consumer, not through `as.numeric()`", "Postgres row order is never fixed unless the query fixes it, so a pick, a float sum and a presence check can each depend on it" (its first part), "A value compared as `::text` in SQL has PostgreSQL's spelling, not R's"; the others from the index only
- code-check-shell.md: "psql does not interpolate `:'var'` inside a dollar-quoted string, and `\quit N` exits 0"; the others from the index only
- index: headings used from the copy in the repo's `CLAUDE.md`; diff read from file in full; changed files read as the diff plus the tree, not from the combined file

## Findings

No defect found in what the function returns, in the tests, or in the migration's order. The findings are about text.

- **[severity: bug]** planning/active/findings.md:129 — "868 are in a gap" is wrong. Classed over the whole province with the migration's rule, the 18,901 whole-number measures that gain a point are 18,020 past a head, **622 in a gap, 246 inside a segment's own m range** (just below its end, where the 4-decimal rounding dropped them) and 13 below a line's start. 868 is 622 + 246. The same line contradicts itself: the interval functions join on `start <= m < end`, so the 246 they gain cannot be in a gap. "246 rows between them" is also off: 246 is a count of whole-number measures (`prov.sql`, `INTERVAL`), not of rows returned by the two functions; each function gains a row at each of these when its interval lands on it.
  - **Rule:** code-check.md "One fact derived twice"

- **[severity: bug]** planning/active/drafts.md:25 — The issue text describes fix 2 as "the highest segment that starts at or below the measure" and says all 100 positions return a point. Under that description two of the 100 return nothing: 359263914 at 58.27 and 356457664 at 1399.23 have no segment starting at or below the measure (checked: 0 segments, 1 point from the built rule). They get a point only from the extra rule, 1 cm below a line's first segment, which the issue text never mentions. The diff below it has that rule (`<= v_measure + 0.01` and the two-part `ORDER BY`), so the maintainer meets it unexplained. The pull request text does state it.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies"

- **[severity: fragile]** db/migrations/202612291625__locatealong_segment_gap.sql:8 — The comment limits the 1 cm allowance below the start to a stream that "starts above 0". The code applies it to every stream: 360611439, which starts at 0, returns its start point for -0.005 and -0.01 (nothing for -0.011, and nothing today for -0.005). The result is harmless, but the comment, and the matching sentence in the pull request text (planning/active/drafts.md:76), are narrower than the code.
  - **Rule:** code-check.md "A guard that fails toward pass"

- **[severity: fragile]** planning/active/findings.md:144 — "these are segment starts, ends and heads" is not true of `fwa_indexpoint()`'s measures. It returns the nearest position anywhere along a segment, computed as fraction * `length_metre` + start (migration 202610240132). The "yes" still holds, for the reason given for `nr-water-notations`: such a measure passes its line's end by at most 6.4 mm, bar the two lines named there.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies"

- **[severity: fragile]** planning/active/findings.md:127 — "can sit up to 7e-12 above the geometry's last m" has the wrong size for that direction. At heads the most it sits above is 1.8e-12 (`p_*.txt`, `HEAD`), and over all segments 3.6e-12. 7.3e-12 is the largest difference either way, and there the column is below the geometry. The "to 7e-12" statements elsewhere, about the match in general, are right.
  - **Rule:** code-check.md "One fact derived twice"

## Checked and right

**Function**
- Measure 0 is unchanged. NULL, NaN and both infinities return nothing. Just below the top side of the one real break (595.15) returns nothing, as today.
- No two segments of a line share a start, and none is nested in an earlier one, province-wide, so the pick is unambiguous and the clamp cannot move a point another segment holds.
- `downstream_route_measure` is never below the geometry's first m, so the lower clamp cannot fall outside the line. The column is a single LINESTRING type, so the end m is never NULL.
- Signature and IMMUTABLE, STRICT and PARALLEL SAFE match `schema.sql`. Both bodies in the migration are identical. `CREATE OR REPLACE` keeps the comments and grants.

**Tests**
- 12 lines, 7 red on today's function, and each of the six reverts turns at least one red, as recorded. The five equality-to-1 cases and the three point comparisons print `f` on an empty result. The three "no row" cases pass on an empty table, where the others go red.
- The first line of the file (upstream's, only its `;` is new) calls the function in a SELECT list, so an empty result prints no line at all rather than `f`. Read the count of lines, 12, as well as the letters.

**Migration**
- It sorts after 202611191911 and carries one `BEGIN;` and one `COMMIT;`.

**Numbers**
- The sampled-measure table and its 63,642, the stored-position table, the 255,011 and 12,102 heads, the 18,901 and 165 totals, and the 1,099-line figures match the saved outputs.
- Re-run here and matching: the boundary counts, the 7.7 mm and 9.3 mm limits, the 1,099 lines, the 23 `bcfishobs` lines, and the 73 / 12 / 2 split of the 87.
- The draft's diff matches `schema.sql` and its line numbers. Both example queries return 0 today and 1 with either fix.
- Not checked: the time per call (no saved output, and the machine was loaded), and the first "Measured" section's sampled tables, whose outputs were not among the inputs.

**Private text**
- The diff's added lines were searched for home paths, local addresses and tailnet names, and the five of our repos looked up from the caller table are public. Nothing found.
