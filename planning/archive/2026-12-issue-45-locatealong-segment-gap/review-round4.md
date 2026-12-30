# Code check, round 4: the enumeration (#45)

## Checklist read

- code-check-infra.md: in full
- code-check-python.md: in full
- code-check.md: the prose of all 14 headings under "Mechanisms", table rows skipped and paragraphs cut at 700 to 900 characters ("One fact derived twice" not to its last lines); the others from the index only
- code-check-spatial.md: "FWA `upstream_route_measure` misses the next segment's start"; the others from the index only
- code-check-r.md, code-check-shell.md: from the index only (the diff has no R or shell)
- index, diff and changed files read from file: the index's first 200 lines, the rest from the copy in the repo's `CLAUDE.md`; the diff through `git diff origin/newgraph...HEAD` and the files in the tree, not from the combined file

## Findings

Nothing wrong in the function, the tests, the migration, the research note or the upstream drafts. One finding, in the caller table.

- **[severity: fragile]** planning/active/findings.md:147 and :149, with the sentence at :139. Round 3's fix wrote all three. Two rows still name the place a measure is read from, not the line that makes it, so the A/B labels are not complete. No row's "yes" changes on the data loaded here.
  - **:147, `knowledge`,** "a stored measure at three decimals". It is A. `scripts/0230-fdis-load.R`:709 places each visit with `fresh::frs_point_snap()`, whose measure is the whole-metre formula (`fresh` `R/frs_point_snap.R`:451); `data-raw/cut_points_stage.R` reads that column and only prints it with `%.3f`. All 45,529 measures in the local `visits_link.csv` are whole metres. So :139's "The rest are given by the user or stored" puts this row outside A, and A's exception is not carried to it, though `fissr_explore` ("A, stored") has the same chain. None of those visits is on the 6 lines of the 23 that this snap can reach.
  - **:149, `extras/pcic_crosswalk` review layers,** "B, stored". True of the candidates layer (`sql/pcic_crosswalk02_candidates.sql`:43 and :92). The placed layer (`review_build.sh`:134) reads the crosswalk, where two later steps replace B: `sql/pcic_crosswalk06_subbasins.sql`:58 writes `least(measure, segment end, next start) - 0.001`, and `sql/pcic_crosswalk03_diversions.sql`:42 writes a segment's own start. In the loaded crosswalk that is 7 of 38,146 placed rows (6 and 1). All 38,146 get a point with the built rule (12 do not today), so "yes" holds. None of the 7 is in the committed review sample.
  - The same omission, with no effect: :144, the `link` habitat script's stored measure is `bcfishobs`' A (`process.sql`:535; all 375,962 stored values are whole). A's exception cannot reach it, because a row with no point was never stored.
  - **Rule:** code-check.md "A fix lands in one of two callers that share a harness"

## Enumeration

### Set 1: the caller table and the section around it (11 rows, 12 passages)

Each row: the line that makes the measure, then the verdict on its cells.

1. `link`, `lnk_barriers_unify()`: holds. Gradient, falls, user and subsurface positions are read from stored tables (`R/lnk_barriers_unify.R`:232, :267, :305, :329); the fallback is at :415; 0 of 300,000 from `real_fresh_default*.txt`.
2. `link`, habitat threshold script: holds, label incomplete (finding). `least(o.m + 100, x.blk_max)`, and `m` from `bcfishobs.observations`; (b) misses 12,102 of 255,011 heads, 4.7 %.
3. `fresh`, `frs_point_locate()`: holds. The caller's value at 17 digits; its own snap is A (`R/frs_point_snap.R`:451). The five measures its note names: 0 points today, 1 each with the built rule (run here).
4. `wet`: holds. `scripts/station_snap_sweep.R`:112 to :124 sends `fwa_indexpoint()`'s measure at 17 digits, and that function computes B (migration `202610240132`).
5. `knowledge`: "yes" holds; what it passes is A (finding).
6. `fissr_explore`: holds. A in `scripts/sql/02_fiss_density_events.sql`, stored, read by `03_fiss_density_pts.sql`:101.
7. `extras/pcic_crosswalk`: "yes" holds; B is not what makes 7 placed rows (finding).
8. `bcfishobs`: holds. A at `sql/process.sql`:539; the measure inside it comes from the snap or, for one match type, from `ST_InterpolatePoint` (:175), and A bounds both.
9. `bcfishpass`: holds. A in `02_pscis_streams_150m.sql`, read by `04_pscis.sql`:225 and :300; the barriers' measure is the file's (`barriers_user_definite.sql`:27).
10. `nr-water-notations`: holds. B at `notations.sql`:60 to :63.
11. `fwapgr`, `fwatlasbc`: holds. Unchanged text; `fwa_locate_along()` takes any number of 0 or more, `fwa_locate_along_interval()` whole numbers.

Passages:

12. :137, how the callers were found, and `ST_LocateAlong` left out: holds. The code search was repeated for our repos, the maintainer's, bcgov and Poisson: it found no caller in a public repo that the table lacks.
13. :139, A or B where the code calculates from a point: holds for the calculations themselves.
14. :139, "The rest are given by the user or stored": does not hold for rows 5 and 7 (finding).
15. :139, what "Yes" means, and that A and B can be off the line: holds.
16. :155, "the only places", and (a) and today's function both return nothing there: holds. Checked on every segment of the province: A passes a head by more than 1 cm on 23 lines, B on 2, and no segment below a line's top passes it. The one real break (359011510) has a single segment on each side, and neither A nor B lands in it.
17. :157, A's formula and its description: holds against the four copies (`bcfishobs`, `bcfishpass`, `fresh`, `fissr_explore`).
18. :157, 23 lines: holds (4, 2, 3, 0, 1, 3, 2, 2, 3 and 3 over ten residue classes). The 6 lines `fresh` and `fissr_explore` can reach return nothing with the built rule.
19. :158, B: 6.4 mm, two of 1,783,289 lines, 175 m and 261 km: holds (6.37 mm; 175.2 m; 260,845 m).
20. :160, analysis scripts: holds.
21. :162, no open issue asks for more: text unchanged since round 3's walk; stands.
22. :164, nothing relies on an empty result: stands.
23. :165, m up to 1 cm off, no caller reads it back: holds; `link`'s script reads Z only.

### Set 2: what the round 3 commit changed (18)

24. findings.md:88, no version table when planned: holds; the plan was committed at 18:53 UTC, the table's first row is 19:41:06.
25. :88, the three migrations and 19:41 UTC: holds (`fwapg.db_version`, read here; it also has a `0` row).
26. :88, `202611191911` and this issue's pending: holds.
27. :88, none of the three touches `FWA_LocateAlong`: holds. `202610131654` calls PostGIS's `ST_LocateAlong`, not this function.
28. :88, the trials re-applied the first two with no effect on it: holds (md5 in `trial/*.log`, and read here: `a1e4e47e...` in both schemas).
29. :139, the new paragraph: as 13 to 15.
30. :144, `link` script row: as 2.
31. :145, `fresh` row: as 3.
32. :146, `wet` row: as 4. "yes" now carries B's exception through :139 and :158.
33. :147, `knowledge` row: finding.
34. :148, `fissr_explore` row: as 6.
35. :149, `extras/pcic_crosswalk` row: finding.
36. :150 and :151, `bcfishobs` and `bcfishpass` rows: as 8 and 9.
37. :152, `nr-water-notations` row: as 10.
38. :155 to :158, the two calculations: as 16 to 19.
39. The bullet removed at old :157: its facts are all in :158; nothing lost.
40. task_plan.md:42: holds. "The first two" are the first two of the migrations that line lists.
41. task_plan.md:74, what is left: holds; `origin/newgraph` has no other migration.
42. research/fwa_position_codes.md:5, the slice clamp merged as 204 on 2026-11-30: holds (merged 22:03 UTC that day; migration `202611191911`).

### Set 3: copies elsewhere of a changed fact (9 facts)

43. 1 cm above a segment's or line's end: findings.md:46, :65, :82, :125, :133, :165; task_plan.md:40, :44; drafts.md:25, :76; research:76; migration header lines 4 and 9: all agree with `v_measure <= seg.m_end + 0.01`.
44. 1 cm below a line's start: findings.md:65, :125, :133; task_plan.md:40; drafts.md:25, :76; research:76; migration header line 8: all agree with `<= v_measure + 0.01`. findings.md:46 has only the upper limit and is the planned rule, which :65 says.
45. 18,901: findings.md:129, task_plan.md:54: holds (3,710 + 3,822 + 3,729 + 3,835 + 3,805).
46. 18,020, 622, 246 and 13: findings.md:129 only: holds, summed over the five files of round 1's output; they add to 18,901, and 246 is also the sum in `p_*.txt`.
47. The 23 lines: findings.md:157 only.
48. The two lines with a long `length_metre`: findings.md:158 only. research:31 names 359572098 for its two main lines, another fact.
49. The local database's state: findings.md:88, task_plan.md:42 and :74 only: all agree.
50. 100 of 150,000: findings.md:117, drafts.md:20, :24, :25, :88: agree with `real_fresh_default.barriers.txt`.
51. 87 and 73: findings.md:117 and :123, drafts.md:24 and :88: agree with `breal_fresh_default.barriers.txt` for 87; 73 is round 1's run, not repeated.

progress.md restates none of these nine.

### A fresh look at the migration and the tests

52. The two bodies are the same, and volatility, strictness and parallel safety are as before.
53. A segment's column start equals its geometry's first m on all 4,907,441 segments, so the lower clamp never asks for a measure below the geometry.
54. Infinity, NaN, null, an unknown line and 2 cm below 0 each return nothing, with no error.
55. The tests: each count or point compared is in a scalar subquery, so an empty result cannot pass; 7 of 12 red on today's function in `trial/all.log`.

**Noted, not a finding:** `bcfishpass`' user barriers, and `link`'s falls and user barriers, join the file's measure to a segment by its range before they call the function. A file measure at a head, or in most gaps, is dropped by that join and never reaches `FWA_LocateAlong`, with or without the fix. The table is about the function, so its "yes" stands.
