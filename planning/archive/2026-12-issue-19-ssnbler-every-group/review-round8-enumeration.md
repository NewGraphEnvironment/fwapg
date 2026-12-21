# Round 8: enumeration of the claims the delta makes (#19)

Mechanism named by round 7: a sentence written over the measurements that existed then (the 37ca338 sweep,
the #16 archive), whose scope or build label later fixes moved to the edge of the old set instead of
recomputing the claim over what it now names. The candidate set, by construction: every line added by
`git diff b90312c -- README.md research/fwa_mainflow_tree.md ssnbler_reprex.R ssnbler_check.R ssnbler_sweep.sh`
(the extras files under `extras/mainflow_tree/`) that carries a figure or a quantifier (all, every, none, only,
any, each, never, no): 92 lines, from `grep -nE '[0-9]|\b(all|every|none|only|any|each|never|no )\b'`.
Code and data literals (the pin, the reprex's coordinates and calls, the table rows) are checked against their
artifact. Each claim below carries its build label and its source.

| claim (where) | verdict | source |
|---|---|---|
| pin `@1c49549` (README install line; `fork_sha`) | holds | fork `newgraph` tip, `runs.log` lines |
| parallel path takes far less memory for its size; 1.1.2 and fork points; Fraser 17 GB, Mackenzie 20 GB at 1c49549 (README, research) | holds; the shape claim (linear / break at the Skeena) cut after two findings | #16 archive; CSV |
| the two fixes on branch `fix-pdist-...` at 37ca338, now in `newgraph` with the third (README) | holds | fork branches, round 7 |
| third defect shown in the sweep at 37ca338, case C on 1.1.2 (README, research, reprex comment) | holds, labelled by build | findings 2026-12-17; reprex run on 1.1.2 and 37ca338 |
| false errors at 37ca338 in CARR, LRAN, TOAD, SAHT and two basins; relationships and outlets right (README, research) | holds | findings error table, `runs.log` 37ca338 lines |
| merged into fork `newgraph` as 1c49549 on 2026-12-19; SSNbler#1 has the reprex | holds | fork PR #2 merge, issue #1 |
| results at 1c49549, 2026-12-19 to 21, two Macs, one export (2026-10 tree, 2026-11-20 area) | holds | `runs.log` dates, manifest header |
| 253 ran, none killed; 250 clean; 3 groups 1 error each; outlets equal in 253; 27,447 = 26,690 + 473 + 8 + 23 + 253 | holds | CSV (computed), manifest |
| basin table: lines, outlets, minutes, peak, area; one relationship per non-outlet edge | holds | CSV rows `sw_basin_*` |
| area ok on 243 clean groups and 3 basins, every value equal to arithmetic; runs only after a clean check | holds | CSV `area` column; `ssnbler_check.R` |
| KUMR 0.95 m (gone at 0.5), TUTR 0.37 m (still at 0.5, gone at 0.3), COWN 0.125 mm; each from three lines | holds | findings (KUMR, COWN 2026-12-17; TUTR 2026-12-21 rerun) |
| `near_1m` flagged 5 (KUMR, TUTR, KOTL, SEYM, the Columbia); its definition | holds | manifest; `sql/ssnbler_outlets.sql` |
| serial memory bands, MORK 72 GB / 40,525 / 13 min, no serial group over 13 min; parallel groups 2.8-3.4 GB | holds | CSV (computed) |
| 3,986 run-minutes, 2,977 the basins | holds | CSV (computed) |
| estimates low on time x1.4 (1.38, 1.42), high on memory about x2.7 (2.61, 2.92) for the two largest basins | holds | manifest vs CSV |
| estimator above every parallel peak, 1.05x to 2.9x (`ssnbler_sweep.sh` comment) | holds | manifest vs CSV, 11 rows |
| Columbia 183 min (fix, separate library) and 297 min (1c49549), same R code; 174 at 37ca338 | holds | findings; fork diff 37ca338..1c49549 touches only `R/lines_to_lsn.R` before the tests (round 7) |
| `topo_tolerance = 1` reads a sub-1 m mouth segment with two lines into its top as a Dangling Node; KOTL and SEYM shorter with one line, clean | holds | round 6 measured every sub-1 m outlet segment |
| changing the pin reruns every name | holds | `last_exit()` in `ssnbler_sweep.sh` |
| reprex comments: fixes all three; C clean at 1c49549; platform measured | holds | round 5 and 7 reran the reprex on 1c49549 |
| research: 246 groups and 7 basins not checked before, 9xx not; 250/253; outlets in 253; area on clean groups and 3 basins | holds | CSV |
| research: Fraser 17 GB / 14 h, Mackenzie 20 GB / 24 h, MORK 72 GB; Columbia 183 vs 297 min | holds | CSV; findings |
| research: two-point lines do not show it | holds ("never" softened) | round 6: 20,000 random two-point lines, 0 mismatches |

Fixed in this round: research's interpolated-ends bullet listed the 37ca338 sweep's six subsets under a
"1.1.2 and 37ca338" heading with no build label (now labelled); "never" softened; a punctuation slip that read
"the coastal 9xx codes were not: 250 of 253". Nothing in the set sits above its source.
