## Outcome

Every watershed group (246) and the seven top-level river basins not checked before (the Fraser, Mackenzie,
Columbia, Nass, Stikine, Yukon and 700) ran through SSNbler's `lines_to_lsn(check_topology = TRUE)` on the main-flow
tree, from one export, across two machines (`ssnbler_sweep.sh`: `export`, `run`, `report`). The first pass, on the
fork at 37ca338, found a third SSNbler defect: `lines_to_lsn` interpolates line ends with `st_line_sample()`, so a
node shared by two many-vertex lines can differ in its last bits and read as a false Dangling Node or two unsnapped
nodes (8 errors in 6 subsets). It was reproduced (`ssnbler_reprex.R` case C), fixed on the SSNbler fork (ends from
the first and last vertex, PR 2 into its `newgraph`, merged as 1c49549 on the owner's word), and every subset was
rerun on the fixed build. Result: 250 of 253 subsets have 0 node errors, SSNbler's outlets equal the SQL's in all
253, none was killed for memory. The three single errors are FWA geometry read at the check's tolerances: mouth
segments of 0.95 m (KUMR) and 0.37 m (TUTR), each with two lines into its top and shorter than `topo_tolerance`
1 m, and a segment end 0.125 mm off its node (COWN). Written into the README ("Every watershed group and the big
basins") and `research/fwa_mainflow_tree.md` ("Flow direction"). The upstream issue for the defect is drafted in
the SSNbler fork's stub issue 1 and has not been posted.

## Measurement

- 253 subsets on 1c49549, 2026-12-19 to 2026-12-21: 250 exit 0, 3 exit 1, no exit 3, 4 or 5. 3,986 run-minutes,
  2,977 of them the basins. Serial peaks up to 72 GB (MORK, 40,525 lines, 13 min); parallel 2.8-3.4 GB for the
  four groups over 46,340 lines, 17 GB / 847 min for the Fraser, 20 GB / 1,466 min for the Mackenzie.
- The manifest's estimates, used only to route work: on the two largest basins low on time (x1.38, x1.42) and high
  on memory (x2.61, x2.92); its memory estimate is above every parallel peak (1.05x to 2.9x). The `afv_edges`
  estimate was also high (the Yukon's whole run with the area step took 65-71 min, against 109 min estimated
  for the area step alone).
- A basin's run time varies between runs of the same input and R code: the Columbia 183 and 297 min (174 at 37ca338).
- `near_1m` (an outlet with another segment end within 1 m) flagged 5 subsets; 2 errored (KUMR, TUTR), 3 ran clean
  (KOTL, SEYM, the Columbia), the difference being one line into the short mouth segment's top or two.
- Wrong turns kept: the interpolated-ends defect was first drafted as a short note on the open upstream precision
  issue; the owner made it its own issue, fixed and tested on the fork first. Round-5 to 7 reviews cut three
  overreaching claims (a "linear" parallel memory curve, a run-time comparison across builds, a scope that left out
  the 9xx basins).
- Research: `research/fwa_mainflow_tree.md`, "Flow direction" (province-wide result, the third defect, memory).

## Evidence

`extras/mainflow_tree/ssnbler_sweep.csv` (one row per subset, from `report`). The `runs.log` lines and per-run
logs it was built from are under the gitignored `extras/mainflow_tree/data/ssnbler/` on the machines that ran them.

## Owed

- Close #19 by hand after the merge into `newgraph`, with a comment naming the PR.
- Tick item 1 ("The network checked on every watershed group") in the stream-temperature roadmap issue (the wet repository), with a pointer to the merged PR.
- Post the upstream issue for the interpolated-ends defect to `pet221/SSNbler` only on the owner's word (draft in the SSNbler fork's issue 1).

Closed by: the pull request for branch 19-check-every-watershed-group-with-the-fix
