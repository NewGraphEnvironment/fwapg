# Code check, round 3 (#45)

## Checklist read

- code-check-infra.md: in full
- code-check-python.md: in full
- code-check.md: the prose of all 14 headings under "Mechanisms", table rows skipped and the longest paragraphs cut at about 1,000 characters; "Documentation Staleness" and the start of "An assertion that matches an interpolated value cannot see the claim around it"; the others from the index only
- code-check-spatial.md: "FWA `upstream_route_measure` misses the next segment's start"; the others from the index only
- code-check-r.md: "Verify a float-formatting fix in its consumer, not through `as.numeric()`", "A value compared as `::text` in SQL has PostgreSQL's spelling, not R's", "Postgres row order is never fixed unless the query fixes it, so a pick, a float sum and a presence check can each depend on it"; the others from the index only
- code-check-shell.md: "psql does not interpolate `:'var'` inside a dollar-quoted string, and `\quit N` exits 0"; the others from the index only
- index: headings used from the copy in the repo's `CLAUDE.md`; diff read from file in full; changed files read as the diff plus the tree, not from the combined file

## Findings

Nothing wrong in what the function returns, the tests, the migration, the research section or the upstream drafts. Three findings, all statements in the planning files.

- **[severity: bug]** planning/active/findings.md:88, repeated in planning/active/task_plan.md:42 and :74. "The local loaded database has no version table: no migration has been applied to it" is no longer true. `fwapg.db_version` exists there and holds `0`, `202610131654`, `202610240132` and `202611131236`, applied 2026-12-29 between 19:41:06 and 19:41:24 UTC. That is after the plan was committed (18:53 UTC) and before the build began. So the build's ticked line 42 ("The local database has run none of them, so without the first three `test_FWA_IndexPoint.sql` prints two `f` ...") was wrong when it was ticked, and the owed step at line 74 ("it has run none of them yet") misstates what is left. Only `202611191911` and this branch's `202612291625` are pending, and the one that rebuilds a table has already run. The trials still hold: they re-applied two migrations the database already had, and neither touches `FWA_LocateAlong`, whose md5 is still the recorded one.
  - **Rule:** code-check.md "Written data outlives the fix"

- **[severity: bug]** planning/active/findings.md:143 and :146. The `fresh` and `fissr_explore` rows say "yes" with no exception, but both have the exception given to `bcfishobs`. `fresh`'s own snap (`R/frs_point_snap.R`, about line 451) and `fissr_explore` (`scripts/sql/02_fiss_density_events.sql`) make the measure with the same `CEIL(GREATEST(start, FLOOR(LEAST(end, measure))))`. Of the 23 lines, 6 pass the filters both use (local code present, not `999`): 356273819, 356492179, 359383588, 360529415, 360675118 and 360786256. On each, the top segment's start rounded up returns no point with the built rule (run here). So "for any caller's measure" and "no dropped rows" are not met there. It is rare and the fix is not at fault; the table is the owner's condition on decision 1, so it should say so.
  - **Rule:** code-check.md "A fix lands in one of two callers that share a harness"

- **[severity: fragile]** planning/active/findings.md:144 and :147. `wet` needs "a point at every candidate", and the cell answers "yes: a measure anywhere on a segment gets a point". `fwa_indexpoint()` can return a measure that is not on its segment: it is the start plus a fraction of `length_metre`, and on the two lines named at :157 that column is far too long. Run here at a point 90 % up the top segment of 380887761, it returns 647.06 on a line that ends at 513.53, and the built rule returns nothing (so does today's). The candidates in `extras/pcic_crosswalk` are made by the same formula (`sql/pcic_crosswalk02_candidates.sql`:44), though no row of the loaded crosswalk is on either line. `nr-water-notations` has "see below" for this; these two rows do not. The `wet` cell is text round 1's fix wrote, from a suggestion that named the two lines; the fix dropped them.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies"

**The mechanism behind all three, and behind rounds 1 and 2.** A sentence was written from the nearest thing read (the call line, the query's own label, a state read earlier) without following the value to the line that makes it now. The 868 came from a query's count, not its classes; `wet`, `bcfishobs`, PSCIS, `fresh` and `fissr_explore` from the call and not the line that computes the measure; the fish observations' 0 from the table and not what fills it; the database's state from a reading taken before it changed. So an exception found for one caller was never carried to the others that share its formula. There are two formulas (whole metre, and start plus fraction of length), and the rows that use each are now all named: whole metre in `bcfishobs`, `bcfishpass` PSCIS, `fresh`, `fissr_explore`; fraction of length in `nr-water-notations`, `wet`, `extras/pcic_crosswalk`.

## Claims walked

83 claims: 77 hold, 6 are in the findings above.

**findings.md, "Built and measured" (28)**
1. Both functions' md5 is the recorded one after every trial: holds (`trial/all.log`, `rev.log`, re-read here).
2. (b) was run, not worked out: holds (`bfn.sql`, `b_*.txt`).
3. 5,967 lines and 16,194 segments: holds (sum of the four `LINES`).
4. Sampled table, nine rows of four counts: holds (summed from `m_*.txt` and `b_*.txt`).
5. 63,642 return a point today, none lost or moved: holds (table sum; lost and moved 0 in all eight files).
6. No call returned two rows: holds (the count of rows above 1 is 0 for both rules).
7. Largest difference in m 2.4 mm: holds (0.002437).
8. "Up to 150,000 distinct" per table: holds (`real.sql`).
9. Barriers, first sample 100 / 0 / 87: holds.
10. Barriers, second sample 101 / 0: holds (the other end of the same sort, so no overlap).
11. Crossings 15 / 0 / 6: holds.
12. Modelled crossings 4 / 0: holds.
13. Fish observations 81,264, 0, 0: holds as counted.
14. The observations could not show a miss: holds (`process.sql`:539).
15. 375,965 matches, 375,959 and 375,963 stored: holds (`fresh` `research/bcfishobs_observations.md`, line 7).
16. PSCIS has the same limit, the barriers do not: holds (`04_pscis.sql`:225 and :300; `.lnk_sql_locate()`).
17. 73 / 12 / 2 of the 87: holds by its sum and round 1's re-run; not re-run.
18. The two barriers the planned rule missed, and their starts: holds (58.27087, 1399.23154).
19. The planned rule allowed 0.05 mm below a start: holds (4-decimal rounding).
20. 1,099 lines start above 0: holds (216 + 221 + 226 + 239 + 197, re-run).
21. 535 / 0, 1,099 / 0 and 1,099 / 1,099: holds (`below.txt`).
22. At most 1.8e-12 above at a head: holds (`p_*.txt`).
23. 255,011 heads: none today, all built, 12,102 missed by (b): holds (summed).
24. 18,901 gain, none lost: holds (summed).
25. 18,020 + 622 + 246 + 13: holds (round 1's `GAIN` output, summed; the total agrees).
26. (b) gains 165; the 246 are what the interval functions can gain: holds (summed; both join on `start <= m < end`).
27. Same time per call, 0.060 to 0.063 ms: "the same" holds (re-run on a loaded machine: 0.065 to 0.068 ms, no order between them).
28. Six reverts, each red: holds (each `rev_*.mig` compared with the migration; each log line has an `f`).

**findings.md, "What each caller needs" (18)**
29. `ST_LocateAlong` is most of `bcfishpass`, and `extras/channel_width`: holds (grep).
30. `link` barriers: holds.
31. `link` habitat script, capped at the top, (b) misses 1 head in 20: holds (`least(m + 100, max)`; 4.7 %).
32. `fresh`: what it passes holds; the unqualified "yes" does not (finding 2).
33. `wet`: does not hold on two lines (finding 3).
34. `knowledge`, three decimals: holds (`%.3f`).
35. `fissr_explore`: the unqualified "yes" does not hold (finding 2).
36. `extras/pcic_crosswalk`: same formula, exception not stated (finding 3).
37. `bcfishobs`, the rounding: holds (`process.sql`:535).
38. 23 lines: holds (7 + 4 + 5 + 3 + 4, listed line by line here; none gets a point).
39. `bcfishpass`: holds (`02_pscis_streams_150m.sql`:65, `barriers_user_definite.sql`:27).
40. `nr-water-notations`: holds (`notations.sql`:58).
41. `fwapgr`, `fwatlasbc`: holds (their sources).
42. Analysis scripts are covered the same way: holds.
43. No open issue that names the function asks for more: holds (search of our repos: four issues, all this work or the tie order).
44. 6.4 mm, and two lines at 175 m and 261 km: holds (`s_*.txt`; both lines read here).
45. Nothing relies on an empty result inside a stream: holds (the tests in `fresh`, `link` and `wet` that name the function read; they want a point, or skip).
46. No caller reads the point's m back: holds.

**findings.md, "Where to ask upstream" (3)**
47. 81 closed, two rows for one measure: holds (read).
48. 79 open, and the columns match to 7e-12: holds (read; 7.3e-12 in round 1's output).
49. 61 open, about rounding: holds (read).

**drafts.md (12)**
50. The two queries return 0 today: holds.
51. The two segment measures in the comment: holds (1153.6400063, 1153.6404458).
52. About 100 in 150,000, dropped in a SELECT list: holds.
53. Fix 1 is one character, both queries return a point, 87 stay: holds.
54. Most of the 87 are in a gap, up to 7.7 mm: holds (73).
55. Fix 2 as described, the first-segment rule included: holds.
56. All 100 return a point; m up to 1 cm off; further off returns nothing: holds.
57. About 64,000, neither moved one: holds.
58. The columns match the m values, so generating them leaves the gaps: holds.
59. The diff: applies to upstream's `schema.sql` at the stated lines (dry run), and its body is the migration's.
60. Pull request text, both paragraphs: holds.
61. "First and fourth test cases", and the source list: holds (reported measure, head; each number is where it says).

**research/fwa_position_codes.md (9)**
62. The #41 rework gave `FWA_LocateAlong` a closed top and was not merged: holds (`a8d00b9`).
63. Of the rework's rule changes only the slice clamp is merged, as 204: holds (upstream's log, migration `202611191911`).
64. 3,124,152 boundaries, 1,560,423 gaps and 1,563,719 overlaps: holds (sums; 10 are equal).
65. One break, 7.7 mm and 9.3 mm: holds.
66. Match to 7e-12: holds.
67. A third of rounded starts, every head: holds (5,118 of 16,194).
68. A closed top leaves 9 in 10: holds (69,287 of 76,600; 223 of 242 run).
69. The rule, the first-segment case and the 1,099 lines: holds.
70. None lost or moved; m up to 1 cm off: holds.

**Migration header (4)**
71. Two cases it adds, gap under 1 cm: holds (7.7 mm).
72. Highest start at or below, held within the m values: holds.
73. 1 cm below the start, first segment: holds (no two starts on a line are closer than 1 cm).
74. More than 1 cm away returns nothing: holds.

**task_plan.md, the owner's decision and the ticked boxes (9)**
75. The answer and its two conditions: holds (#45's body).
76. "Lists each package ... Done": the list is there, with the gaps in findings 2 and 3.
77. Phase 1, three files and nothing else: holds (`d7a50fa`).
78. Tests first, red on today's function as listed: holds (7 of 12).
79. The trial's setup: the method holds; the reason given does not (finding 1).
80. No other test file's output changed: holds (old and new outputs identical for the other eight).
81. Three reverts, then six: holds.
82. Phase 3's boxes, 18,901 included: holds.
83. Phases 4 and 5: holds; the drafts name no repo of ours but the branch.

Counted as in the findings: 32, 33, 35, 36, 76 and 79.

**Noted, not a finding:** `research/fwa_position_codes.md`:5, a status line dated 2026-11-19 that this branch did not change, still says only the tie-break is in fwapg. With 204 merged in here, the paragraph at :70 and that line now read differently.

**Not checked:** the first "Measured" section's sampled tables and the 6,370,020 count (no saved output among the inputs).

**Private text:** the added lines of the drafts, findings, plan, progress, migration and test files were searched for home paths, local addresses and machine names. Nothing found.
