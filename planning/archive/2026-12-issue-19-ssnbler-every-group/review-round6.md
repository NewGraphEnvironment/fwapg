# Review round 6: b90312c..HEAD, excluding planning/ (fixes in 1300b58 first)

## Checklist read

- code-check-infra.md: in full.
- code-check-python.md: in full.
- code-check.md: the prose of all 14 H3s under `## Mechanisms`, with table rows and evidence blocks skipped. "Documentation Staleness" opened and read. The other stand-alone, Security and Spreadsheet headings read from the index only.
- code-check-r.md: by heading only, from the index (136 headings in the file; the index leaves out 51). None opened. The R in the delta is comments and a reprex case that no heading's pattern matches.
- code-check-shell.md: by heading only, from the index (77 in the file; the index leaves out 27). None opened. The one shell change is a pin.
- code-check-spatial.md: by heading only, from the index (101). The FWA headings were checked against the claims. None opened.

index, diff and changed files read from file

## Fixes in 1300b58: checked

- README:493 "2,977 of them the basins": the seven basin rows of the CSV sum to 2,977, and the 253 rows to 3,986.
- README:494-496 and research:33, "two lines flowing into its top". I measured every outlet segment under 1 m in the sweep's GeoPackages for KOTL, SEYM, KUMR and the whole Columbia (300). The Columbia's short outlets are KOTL's 707133649 (0.017 m) and 707134955 (0.173 m), one line in each. SEYM's 179061911 is 0.648 m with one line in, and KUMR's 93002030 is 0.955 m with two. Every mouth segment under 1 m falls inside the five `near_1m` subsets, so the sentence holds over the whole population.
- research:33 "the seven top-level river basins not checked before ... the coastal 9xx codes were not": findings lists 23 top-level codes, 8 non-9xx and 15 9xx. Correct.
- ssnbler_check.R:70-73: "below" refers to the pdist paragraph that follows. KUMR 0.95 m and TUTR 0.37 m match findings.
- ssnbler_reprex.R:2, 10, 12, 22-23: consistent with the pin at 1c49549. Round 5 ran C clean on that build.
- research:39 "Straight two-point lines sample exactly and never show it": probed with sf on GEOS 3.13.0. 20,000 random two-point lines at BC Albers magnitudes gave 0 end mismatches. Three-point lines gave 6.
- research:39 "a plain chain node (... the Yukon)": in sw_basin_800.gpkg exactly two lines meet at (720886.98, 1610346.555), 225019602 and 225019559.

## Findings

- **[severity: fragile]** extras/mainflow_tree/README.md:486-487. "Each error reproduces from its two or three lines alone." By now the bullet covers only KUMR, TUTR and COWN, and each of them takes three lines:
  - KUMR: 93002030 plus the two lines flowing into its top. findings says "the same three lines give no error".
  - TUTR: findings says "Those three lines alone".
  - COWN: the confluence of 710277111, 868144274 and 868144275.

  The phrase was copied from findings.md:160. There it covered the first set of errors, which included CARR, LRAN and TOAD, the two-line chain nodes. When the set narrowed to three, "two or three" became a range that none of its members fits at the low end.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies" (the section that says compression can add a claim)

- **[severity: fragile]** extras/mainflow_tree/README.md:357 ("memory grows about linearly ... on the fork, 3.8 GB at 52,000 and 10.9 GB for the Skeena"), research/fwa_mainflow_tree.md:36 (the same claim), and ssnbler_sweep.sh:66 (the estimator's comment). These lines are unchanged, but the delta's own numbers now contradict them.
  - A straight line through the fork's two points (3.8 GB at 52k lines, 10.9 GB at 262k) predicts about 36 GB for the Fraser and 48 GB for the Mackenzie. The sweep measured 17.0 and 20.0 GB (CSV; research:40).
  - From 103k lines (700: 3.8 GB) to 1,345k (Mackenzie: 20 GB) the lines grow 13x and memory 5.3x.
  - The delta's README:491 already reports that the linear estimator (`2 + 0.042 * k` in `estimates()`) was "high on memory (about x2.7)".

  research:40 now says the parallel path's memory is "modest" while research:36 says it grows "about linearly". A reader who sizes a machine from README:357 would ask for twice the memory the sweep needed.
  - **Rule:** code-check.md "Documentation Staleness"

- **[severity: fragile]** extras/mainflow_tree/README.md:492-493 and research/fwa_mainflow_tree.md:40. README:456 introduces the bullet as "Results, the fork at 1c49549". It then gives "the Columbia: 174, 183 and 297 min on three runs", and research:40 states "a basin's time varied by up to 1.7x between runs of the same input". Per findings, these were three different builds:
  - 174 min on 37ca338, a run that ended with 2 false node errors;
  - 183 min on the fix merged onto 37ca338, in a separate library;
  - 297 min on 1c49549.

  So only one of the three runs falls under the heading's scope. The 1.7x (297/174) mixes builds. The pair that is plausibly the same code (183 and 297) gives 1.6x. The 700 basin, at 114 min on 37ca338 and 68 on 1c49549, is also a cross-build pair. The conclusion that run time varies a lot survives. But the ratio and "same input" imply variation at fixed software, and that is not what was measured.
  - **Rule:** code-check.md "A proxy is not the property" (name the event that wrote each field before comparing two)

- **[severity: fragile]** extras/mainflow_tree/ssnbler_reprex.R:19-23 (C). The comment states without condition that C "errors 'Dangling Node' on 1.1.2 and on the fork at 37ca338". The result depends on GEOS's interpolated end differing from the vertex in its last bits. findings.md:260 records that the fork's own test of this "depend[s] on the platform interpolating inexactly (sf 1.1.2, GEOS 3.13.0, arm64)". No other platform was measured. Elsewhere the reprex prints the sampled y values, which helps. Still, a reader on another platform (for example an x86_64 build with no FMA contraction) who gets "errors: none" on 1.1.2 would read the reprex as broken. The comment should name the platform the result was measured on.
  - **Rule:** code-check.md "A fixture that cannot reach the failure mode" (a fixture's result describes that fixture until it is reproduced elsewhere)

## Also checked and supported (recomputed from ssnbler_sweep.csv)

- 253 rows: 246 groups and 7 basins.
- 250 rows with exit 0/0 and 3 with exit 1/1. The 1s are COWN, KUMR and TUTR, with 1 node error each.
- SSNbler's outlets equal the SQL's in all 253, and relationships = lines - outlets in all 253.
- Group outlets: 27,447 = 26,690 edge + 473 dead_end + 8 cut_off + 23 no_parent + 253 onward.
- All seven rows of the basin table match.
- The area step is ok on 243 groups and on basins 500, 700 and 800.
- `near_1m` is nonzero in exactly KOTL, KUMR, SEYM, TUTR and basin 300.
- Serial peaks: 4.2 GB below 10k lines (COWN), 20 GB below 20k (SEYM), 40 GB below 30k (TUTR). MORK: 72 GB, 40,525 lines, 13 min, the longest serial run.
- Parallel groups: 2.8 to 3.4 GB.
- Fraser 847 min = 14.1 h at 17.0 GB. Mackenzie 1,466 min = 24.4 h at 20.0 GB.
- The six interpolated-ends subsets (CARR, LRAN, TOAD, SAHT, 300, 800) all exit 0 on 1c49549.
- The `ssnbler` column is all 1c49549, `machine` is all `mac`, and the dates run from 2026-12-19 to 2026-12-21.
- No host names, ports, tailnet, credentials or private-repo links were added. `data/` is untracked.
