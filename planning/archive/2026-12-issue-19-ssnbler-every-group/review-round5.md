# Review round 5: b90312c..HEAD, excluding planning/

## Checklist read

- code-check-infra.md: in full (evidence blocks skimmed).
- code-check-python.md: in full (evidence blocks skimmed).
- code-check.md: the prose of every H3 under `## Mechanisms` read as far as "A fixture that cannot reach the failure mode" in full, the rest by heading; table rows skipped. Rules-that-stand-alone headings read from the index ("Documentation Staleness" applied). The other H3 prose not read.
- code-check-r.md: by heading only (index); no section opened, as the R in the delta is a reprex case with no pattern any heading names. About 160 headings not opened.
- code-check-shell.md: by heading only (index); the one-line shell change (a pin) matches no heading. About 130 headings not opened.
- code-check-spatial.md: by heading only (index); the FWA headings checked against the claims. About 150 headings not opened.

## Findings

- **[severity: bug]** extras/mainflow_tree/ssnbler_reprex.R:12 and :22 (also :2 and :10). The comment says case C is one "which the fork does not fix" and that it "errors 'Dangling Node' on 1.1.2 and on the fork". But the fork the header points to (README.md) is now pinned at 1c49549, and that build does fix C. I ran case C (the `carr` lines plus `check()`, copied from the file) against the installed `NewGraphEnvironment/SSNbler@1c49549` (RemoteSha 1c495499...). It printed `C: 2 lines of a chain (CARR) errors: none`. The README (line ~383) and findings.md both say 1c49549 fixes it. The comment was true of 37ca338 only. So a reader who runs the reprex on the pinned build gets output its own comment calls a failure. Related: line 2 still says "Synthetic lines only", and case C is two real FWA lines. Line 10 still says the fork "fixes both", which is now all three.
  - **Rule:** code-check.md "Documentation Staleness"

- **[severity: bug]** extras/mainflow_tree/README.md:493 says "3,986 run-minutes in all, 3,061 of them the basins". From `ssnbler_sweep.csv`, the seven basin rows sum to 2,977 minutes (847+1466+297+111+117+68+71). 3,061 is the total for the parallel path: 2,977 plus the four parallel groups LIAR 18, OWIK 14, SETN 30 and TOAD 22, which add 84. The 3,986 total is correct.
  - **Rule:** none

- **[severity: fragile]** extras/mainflow_tree/ssnbler_check.R:70 (an existing line, not in the delta) says "topo_tolerance changed nothing here (1 m and 1 cm gave the same errors)". The new README text (lines ~481-496) and research/fwa_mainflow_tree.md:33 now say the opposite. They state that `topo_tolerance` decides KUMR's error (gone at 0.5 m) and TUTR's (gone at 0.3 m), and findings.md measures both. The script that sets the tolerance now carries a statement that contradicts the docs explaining its only two remaining errors.
  - **Rule:** code-check.md "Documentation Staleness"

- **[severity: fragile]** extras/mainflow_tree/README.md:494-495 says "`topo_tolerance = 1` ... reads any mouth segment under 1 m with tributaries at its top as a Dangling Node". I measured this from the sweep's own GeoPackages (`data/ssnbler/sw_*.gpkg`): outlet segments, with ends keyed at 1 cm, and outlet counts matching the CSV. KOTL has mouth segments 707133649 (0.017 m) and 707134955 (0.173 m), and SEYM has 179061911 (0.648 m). Each has one line flowing into its top, and KOTL and SEYM both have 0 node errors. KUMR (93002030, 0.955 m) and TUTR (212033570, 0.368 m) are the cases with two lines flowing into the top. So "any" holds only if "tributaries" means two or more lines (a confluence at the top). A reader can take it as any inflow, and for that reading the sentence is false. "with two lines flowing into its top" would match the evidence, which is findings.md's "the two lines flowing into its top".
  - **Rule:** none

- **[severity: fragile]** research/fwa_mainflow_tree.md:33 says "all 246 watershed groups and the seven other top-level basins (the Fraser, Mackenzie, Columbia, Nass, Stikine, Yukon and 700), each checked whole". The tree has 23 top-level watershed codes (findings.md, Exploration: 910 alone has 296,563 lines, more than the Stikine, plus 900, 915, 930, 920 and others). So these are not *the* other top-level basins: the 9xx codes were never checked whole. The README (line ~423) words it accurately as "the seven top-level river basins not checked before". Every group was checked, so no line goes unchecked, but the quantifier says more than the sweep did.
  - **Rule:** none

## Claims checked and supported (from ssnbler_sweep.csv unless named)

253 rows: 246 groups and 7 basins. Exits: 250 zero and 3 one (none 3 or 5, so none killed for memory). The 3 with node errors are COWN, KUMR and TUTR, with 1 each. SSNbler's outlets equal the SQL's in all 253. The group outlets sum to 27,447 = 26,690 edge + 473 dead_end + 8 cut_off + 23 no_parent + 253 onward. Relationships equal lines minus outlets in all 253. All seven basin table rows (lines, outlets, minutes, peak GB, area) match. The area step is ok on 243 groups and 3 basins (500, 700, 800), and "not run" on the 3 error groups and on basins 100, 200, 300 and 600: the basin flag needs at most 2 h of estimated area time (ssnbler_sweep.sh:150, README:448). near_1m is nonzero in exactly KOTL, KUMR, SEYM, TUTR and basin 300. Serial peaks: max 4.2 GB below 10k lines, 20 GB below 20k (SEYM), 40 GB below 30k (TUTR), and MORK at 72 GB, 40,525 lines and 13 min. No serial run took over 13 min. The four parallel groups peaked at 2.8 to 3.4 GB and the Mackenzie at 20 GB. Fraser 847 min = 14 h and Mackenzie 1,466 min = 24 h. 297/174 = 1.7x. Estimate ratios x1.38/x1.42 and x2.6/x2.9 (findings). The `machine` column is all `mac`, `ssnbler` is all 1c49549, and dates run from 2026-12-19 to 2026-12-21. Default 4 workers (ssnbler_check.sh:66). `run` skips only on a line carrying the fork string (last_exit, `index($0, fork)`). NewGraphEnvironment/SSNbler#1 is the open interpolated-ends issue. 1c49549 is the merge of PR #2 into `newgraph`, dated 2026-12-19. Reprex C: 49 vertices, ends rows 1 and 4, printed y ...936 and ...948, matching findings. No host names, ports, tailnet, credentials or private-repo links were added.

index, diff and changed files read from file
