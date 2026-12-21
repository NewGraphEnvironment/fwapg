# Review round 7: b90312c..HEAD, excluding planning/ (fixes in c6f859b first, then 1300b58)

## Checklist read

- code-check-infra.md: in full.
- code-check-python.md: in full.
- code-check.md: the prose of all 14 H3s under `## Mechanisms`, with table rows and evidence blocks skipped. I also opened "Documentation Staleness". The other stand-alone, Security and Spreadsheet headings I read from the index only (39 H3s in the file).
- code-check-r.md: headings only, from the index (136 in the file). None opened. The R in the delta is comments and reprex case C.
- code-check-shell.md: headings only, from the index (77 in the file). None opened. The shell change is the pin and one comment.
- code-check-spatial.md: headings only, from the index (101 in the file). The five FWA headings were checked against the claims. None opened.

index, diff and changed files read from file

## The mechanism

Earlier rounds found seven overreaching claims, and they share one cause. Each sentence was first written over the measurements that existed at the time: the 37ca338 sweep, the #16 archive, or early findings notes. Later fixes did not recompute the claim over the population the sentence now names, which is the 1c49549 CSV plus the earlier builds under their own labels. Instead they moved the claim's boundary or its build label to the edge of that old set. So a summary across builds or sets keeps whatever boundary its first source had. Examples: "up to the Skeena" (the last point measured in #16), "past that" (the same point), and "on 1.1.2 and on 37ca338" (attached to the sweep, when 1.1.2 rests only on the reprex). The three findings below are the places where this still holds. Each was checked against the CSV, findings.md, the code, and the fork on GitHub.

## Findings

- **[severity: fragile]** extras/mainflow_tree/README.md:357-362, research/fwa_mainflow_tree.md:36, extras/mainflow_tree/ssnbler_sweep.sh:66-67. The fix in c6f859b puts the break in parallel memory growth at the Skeena ("about linearly up to the Skeena, more slowly past it"). It also scopes the estimator's overestimate to "past that" (261,764 lines). The CSV does not show either boundary.
  - Take a straight line through the fork's two #16 points (3.8 GB at 52k, 10.9 GB at 262k). The two sweep basins just past the Skeena sit on that line: Stikine is 12.8 GB measured against 11.5 predicted (279,479 lines), and the Columbia is 13.6 against 14.6 (372,476 lines).
  - That scatter is no larger than the scatter below the Skeena: TOAD is 2.8 against 3.9, and basin 700 is 3.8 against 5.5.
  - Growth is slower than linear only at the Fraser and the Mackenzie, which come in 2.1x and 2.4x below the line. No run falls between 372,476 and 1,008,717 lines. So the data puts the break somewhere past the Columbia, not past the Skeena.
  - The estimator in `estimates()`, `2 + 0.042 * k`, overestimates every one of the 11 parallel runs in the CSV, by 1.05x to 2.92x. Below 261,764 lines that includes all four groups (1.22x to 1.55x) and basin 700 (1.67x). The overestimate is smallest just past the Skeena: Stikine 1.07x, Yukon 1.05x (below the Skeena). So "an overestimate past that" names the one region where the estimator is closest.
  - The error points the safe way for sizing, but the sentences state a boundary that was carried over from #16's last point, not measured.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies" (where a claim compresses a measurement set, execute it against each source)

- **[severity: fragile]** extras/mainflow_tree/README.md:379-384 says "A third defect showed in the province-wide sweep below, on 1.1.2 and on 37ca338 alike ... It gave false errors in CARR, LRAN, TOAD and SAHT and in two basins". The sweep never ran a subset on 1.1.2.
  - `run_list` dies unless the installed `RemoteSha` equals `fork_sha` (ssnbler_sweep.sh:181-184).
  - The sweep ran on 37ca338 (findings, "The Mac list" and "The basin list"), then on 1c49549. The results "below" are the 1c49549 ones, where the defect does not appear.
  - The only 1.1.2 evidence is reprex case C: CARR's two lines (findings, "The same two CARR lines report 'Dangling Node' on CRAN's 1.1.2 and on the fork").
  - The six false errors in "It gave false errors in ..." were all measured on 37ca338, but the sentence carries no build label. Read straight after "on 1.1.2 and on 37ca338 alike", it widens an attribution from one build to two.
  - research/fwa_mainflow_tree.md:39 labels the defect itself "(1.1.2 and 37ca338)". That label is supported, by the code path and by the reprex. Its instance list is not tied to a build there either, but that line does not say the sweep ran 1.1.2.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies" (compression can add a claim: "an attribution widened to a second instance")

- **[severity: fragile]** extras/mainflow_tree/README.md:374 still introduces the pinned fork as "The fork (`NewGraphEnvironment/SSNbler`, branch `fix-pdist-precision-parallel-unsnapped`)", and the next sentence says "The fork stays pinned here". On GitHub that branch is at 37ca338 and is 5 commits behind 1c49549 (`compare/1c49549...fix-pdist-precision-parallel-unsnapped`: behind_by 5, ahead_by 0). The pin moved to 1c49549, which sits on the fork's `newgraph` branch (README:386, and `branches` shows `newgraph 1c49549`). This line was not updated, so a reader who follows the named branch installs a build without the interpolated-ends fix. The paragraph that follows does name `newgraph` and 1c49549. Still, this is the "stale after the pin moved" class: the line that names the fork's branch never changed.
  - **Rule:** code-check.md "Documentation Staleness"

## The fixes in c6f859b: checked

- README:493-494 and research:40 say the Columbia's 183 and 297 min ran on "the same R code". I checked this on GitHub. The 1c49549 commit is the merge of 37ca338 and 5e9dd57. In PR #2's commits (3f608a6, 3aeb20f, a613ba8, 5e9dd57, all dated 2026-12-17), the only change after 3f608a6 is to `tests/testthat/test-node_ends.R`. From 37ca338 to 1c49549, `R/` changes only in `R/lines_to_lsn.R`. So the 2026-12-18 library holding the fix merged onto 37ca338 had the same R code as 1c49549, whichever PR commit it was built from. Both runs were topology only: the manifest sets area=0 for basins whose afv estimate is over 120 min (ssnbler_sweep.sh:150-151), and the CSV reads `not run` for 300. Supported.
- README:487-488 "Each error reproduces from its three lines alone". KUMR is 93002030 plus its two inflows (findings: "the same three lines give no error" at 0.5). TUTR: findings says "Those three lines alone". COWN is a three-line confluence, covered by findings:160. Supported.
- ssnbler_reprex.R:23-24 "measured with sf 1.1.2 and GEOS 3.13.0 on macOS arm64 only". On this machine sf is 1.1.2, GEOS 3.13.0 and the platform aarch64-apple-darwin20, which matches findings:260. The fork's commits have no CI check runs, so no other platform has been measured. Supported.
- I re-ran ssnbler_reprex.R on the installed 1c49549 (RemoteSha 1c495499...). A and B are clean, pdist returns 0, the sampled y values are ...936 and ...948, and C gives "errors: none". This matches line 23 ("none at 1c49549"). The second LINESTRING has 49 vertices, which matches line 59.
- README:360-361 and research:40 give 17.0 GB and 847 min (14.1 h) for the Fraser and 20.0 GB and 1,466 min (24.4 h) for the Mackenzie. These match the CSV.

## The fixes in 1300b58: checked

- ssnbler_check.R:70-73: the rule "a mouth segment shorter than it [topo_tolerance] ... reads as a Dangling Node" fits all four measured cases in findings. KUMR (0.95 m) errors at 1 and not at 0.5. TUTR (0.368 m) errors at 1 and at 0.5, and not at 0.3.
- README:493 "2,977 of them the basins": the seven basin rows sum to 2,977, and the 253 rows to 3,986.

## Also recomputed from ssnbler_sweep.csv and found supported

- All 246 area-ok rows read "equal to plain arithmetic". They are 243 groups plus basins 500, 700 and 800, and every row that is not ok reads `not run`.
- Serial peaks: the highest below 10k lines is 4.2 GB, below 20k it is 20 GB (SEYM), and below 30k it is 40 GB (TUTR). MORK is 72 GB in 13 min, the longest serial run. Over 213 serial groups, a log-log fit of memory on lines gives an exponent of 2.04, so README:353 and research:36 ("with the square") hold.
- The four parallel groups (LIAR, OWIK, SETN, TOAD) peak between 2.8 and 3.4 GB. The x1.4 and x2.7 ratios match findings (x1.38/x1.42 and x2.6/x2.9).
- No host names, ports, credentials or private-repo links were added. `data/` is untracked.
