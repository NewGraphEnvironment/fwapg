# Findings — Check every watershed group with the fixed SSNbler fork (#19)

## Issue context

Issue body as read 2026-12-14 (no comments). References to another repository's issues are written in words here.

## Problem

The SSNbler fork from #16 (`NewGraphEnvironment/SSNbler@37ca338`) has been checked on only a handful of subsets of the main-flow tree: the USKE and MSKE groups and the Skeena and Bulkley basins. Fewer than ten of BC's 246 watershed groups have been run through `lines_to_lsn()` on either version, and a defect that does not show up in the Skeena would surface only once SSN2 work depends on the network.

## What to do

- Install the fork at the pinned commit: `pak::pak("NewGraphEnvironment/SSNbler@37ca338")`.
- Run `extras/mainflow_tree/ssnbler_check.sh` on every watershed group the tree covers, one at a time under the memory cap, with each group's `wscode`. Results append to `data/ssnbler/runs.log`.
- Report every run that does not exit 0, with its node errors, relationship counts and outlet count. Exit 3 (killed at the cap) is a memory result, not a topology one, and is reported separately.
- For any node error, decide whether it is real FWA topology or another SSNbler defect. A defect gets a minimal reprex and its own upstream issue, drafted for approval and not posted without it.

## What it needs

- A database with the FWA and the main-flow tree loaded.
- Memory: serial runs on 20,000 to 30,000 lines peaked at 17 to 28 GB on the fork. LSKE peaked at 52 GB on 1.1.2 and has not been re-run on the fork.
- Time: USKE and MSKE took about 2 minutes each, so the sweep should take hours, not days.

## Done when

- Every group has a line in `runs.log` with `ssnbler: ... NewGraphEnvironment/SSNbler@37ca338`.
- `extras/mainflow_tree/README.md` and `research/fwa_mainflow_tree.md` state the result: how many groups ran clean, and each one that did not.

Follows #16.

## Since #4 (PR #54)

`ssnbler_check.sh` has an optional area step (`SSNBLER_AREA=1`): after a clean topology check it computes additive function values from the tree's `upstream_area_ha` and requires them to equal plain arithmetic on every edge. A run over every group can turn it on. Run with it so far: KLUM, the Bulkley, LTRE and one small tributary basin. LSKE (about 29,000 lines on the serial path) is still to run where there is memory. SSNbler's `afv_edges` takes time that grows with the square of the edge count (the Bulkley's 52,293 lines took 21 minutes for the whole run), so a group of that size or more is long; the plain arithmetic in `ssnbler_check.R` gives the same values in one pass, which is an option if the SSNbler step is only wanted as a check.

## What a handover needs from this

The stream temperature work (the stream-temperature roadmap issue (wet)) hands this network to a model, so three things matter beyond a clean sweep:

- **Groups holding temperature stations go first.** The baseline's kriging (the baseline issue (wet)) and any network model start there.
- **Whole basins as well as groups.** A model is fitted on a basin, which runs on SSNbler's parallel path; run the basins that hold stations with the area step on (`SSNBLER_AREA=1`) where there is time and memory for it.
- **Record each run's outlet count.** A region with more than one outlet (a dead end, an outlet with no parent inside BC) has to be handed over as such.

This issue checks the network. Keeping an SSN object for a region is a question for the network-model issue (wet).


## Decisions

- 2026-12-14: the sweep may run on cloud machines as well as on local ones, so that every watershed group can run in about a day.

## Exploration, 2026-12-14 (local fwapg: tree of 2026-10, upstream area of 2026-11-20)

- Tree: 4,510,368 segments in 246 watershed groups. Smallest VICT 1,796, then LKEL 2,218, NBNK 3,832.
- Parallel path (>= 46,340 lines): SETN 65,311, TOAD 55,650, LIAR 51,359, OWIK 46,908.
- Serial at >= 30,000 lines (22): MORK 40,525, MMUS 37,058, TOOD 37,029, PINE 36,746, PARS 35,304, INKR 35,265,
  ULRD 34,639, COAL 34,410, FINL 34,088, KLIN 33,618, HOMA 33,347, USIK 32,153, TOBA 32,024, GRAI 31,590,
  MSTR 31,289, PCEA 31,264, KNIG 31,155, TATR 30,685, UFRA 30,559, FRAN 30,134, TURN 30,109, BULK 30,046.
- Size buckets (lines up to: groups): 10k: 49, 20k: 99, 30k: 72, 40k: 21, 50k: 2, 60k: 2, 70k: 1.
- 46 groups hold 2 or 3 distinct top-level watershed codes (first ltree label), so one wscode per group does
  not cover them.
- Tree lines per top-level code: 200 1,345,022 (65 groups) · 100 1,008,717 (69) · 300 372,476 · 910 296,563 ·
  600 279,479 · 400 261,764 · 900 186,616 · 800 137,733 · 500 127,219 · 915 112,453 · 700 103,452 · 930 84,145 ·
  920 66,092 · 940 31,261 · 960 30,371 · 990 28,948 · 950 15,495 · 905 8,384 · 970 7,071 · 955 3,505 · 935 2,872 ·
  925 401 · 945 329.
- `ssnbler_check.sh` samples memory with `top -l 1 -stats pid,mem` and `sysctl -n kern.memorystatus_level`
  (macOS only) and lists processes with `ps -axo`; on Linux the samples fail and the run exits 4.
- `ssnbler_check.R` passes `use_parallel = nrow(streams) >= 46340`.
- Installed SSNbler here: 1.1.2.9000, RemoteSha 37ca338a68552f34340f35b8394f0207650732f6.
- The temperature stations (306 ECCC hydrometric stations) are listed in the wet package, not in fwapg's
  database (no hydrometric table there).
- Estimates used for routing (to be replaced by the sweep's measurements): serial peak about
  0.045 GB x (thousand lines)^2 on the fork (17-18 GB at 21.7k, 24-28 GB at 24.7k); `afv_edges` about
  3.5 min x (edges / 24,732)^2.

## Phase 1 measurements, 2026-12-14 / 15 (this Mac, the fork at 37ca338)

| run | lines | path | peak GB | node errors | outlets | area |
|---|---|---|---|---|---|---|
| tributary 360884603 basin (`400.107640`), exported | 3,190 | serial | 0.7 | 0 | 1 | ok, afv 2.43e-05 to 1 |
| same, `SSNBLER_EXPORT=0`, no `DATABASE_URL` | 3,190 | serial | 0.8 | 0 | 1 | identical |
| same, `SSNBLER_PARALLEL=1` | 3,190 | parallel | 1.7 | 0 | 1 | identical |
| LTRE, `-` (whole group) | 8,484 | serial | 2.8 | 0 | 3 | ok, afv 5.35e-07 to 1 |
| VICT, `-` (coastal) | 1,796 | serial | 0.4 | 0 | 201 | ok, afv 0.000236 to 1 |

- LTRE as a whole group is the same 8,484 lines and 3 outlets as the README's `100.567134` + LTRE run: LTRE lies
  wholly in the Nechako.
- `SSNBLER_EXPORT=0 SSNBLER_AREA=1` on a GeoPackage without `upstream_area_ha` exits 5 with the reason (review #16:
  ogrinfo's exit status does catch the missing column on this GDAL).
- Linux container (python:3.12-bookworm, amd64 under emulation; procps, mawk): child 300 MB + orphaned tagged
  worker 200 MB, cap 2 GB, exit 0, peak 0.6; child 700 + worker 450, cap 1 GB, exit 3, peak 1.2, worker killed;
  child 700 alone, cap 1 GB, exit 0, peak 0.8; the old script exits 4 ("memory could not be sampled"). Mutation:
  with `|| q in w` removed from the sum, the 700 + 450 run exits 0 at peak 0.7, so the worker term is what
  catches it.
- SSNbler's 46,340 threshold is `n_edges >= max.edges` in the fork's `lines_to_lsn` (lines, not nodes), and it
  stops when `no_cores` exceeds the available cores.

## Phase 2, outlet SQL and the driver, 2026-12-15

`sql/ssnbler_outlets.sql` against known counts (lines, outlets, then onward / edge / dead_end / cut_off / no_parent):

| subset | lines | outlets | classes | known |
|---|---|---|---|---|
| Nechako `100.567134` | 209,531 | 8 | 1 / 0 / 6 / 0 / 1 | 8 (README: mouth, 6 dead ends, UEUT no_parent) |
| Skeena `400` | 261,764 | 1 | 0 / 1 / 0 / 0 / 0 | 1 |
| LTRE `100.567134` + LTRE | 8,484 | 3 | 1 / 0 / 2 / 0 / 0 | 3 |
| KLUM `400` + KLUM | 24,732 | 1 | 1 / 0 / 0 / 0 / 0 | 1 |
| tributary `400.107640` | 3,190 | 1 | 1 / 0 / 0 / 0 / 0 | 1 |
| LTRE `-` | 8,484 | 3 | as above | 3 (SSNbler, Phase 1) |
| VICT `-` | 1,796 | 201 | 0 / 201 / 0 / 0 / 0 | 201 (SSNbler, Phase 1) |

- The node table takes 45 s to build; each subset then takes under a second (the Skeena 0.3 s).
- No dead end has a junction gap under 1 m (`fwapg.mainflow_tree_qa`: 473 dead ends, the smallest gap 1.15 m;
  4 of the 8 cut-offs have one), so review #11's case predicts none. `near_1m` (an outlet node with another
  subset end within 1 m) is 0 in every fixture; widened to 200 m on LTRE it finds 3, so the check can fire.
- Rehearsal of `ssnbler_sweep.sh` in a scratch copy on LKEL, LTRE and VICT: export (1 min, the manifest's tree
  line `4510368 0e553e9e...`, the build of 2026-11-20), run (all exit 0, expected outlets passed and matched),
  a second run skips all three as done, a GeoPackage changed by one byte is refused by md5, a cap below the
  estimate skips with `needs a larger machine`, and `report` keeps a name's last fork line across a mac and a
  cloud log (an earlier exit 3 superseded by a later exit 0), refusing while a name is missing unless
  `REPORT_PARTIAL=1`.

## Station priority, 2026-12-15

The stream-temperature baseline's frame in the wet package (`data/temp_baseline/frame_edfbc29809.rds`, wet at
b19c9bb6): 209 stations fitted, with coordinates, and 48 dropped, located from `tidyhydat::allstations`, 257 in
all. Intersected with `fwa_watershed_groups_poly`: 104 watershed groups hold at least one (OKAN 20, COWN 9,
BULK 8, SQAM 8, LARL 7, ...); 1 station lies outside BC. The list is `data/ssnbler/priority.txt` and the counts
`data/ssnbler/station_groups.csv` (both gitignored). The other 49 of the 306 ECCC temperature stations are not
in the baseline frame and were not placed.

## The export and the split, 2026-12-15

- `ssnbler_sweep.sh export`: 01:31:11Z to 01:38:50Z (7.7 min) on the database machine. 253 subsets (246 groups,
  7 basins), 9.8 GB of GeoPackages (the Mackenzie 1.6 GB, the Fraser 1.3 GB). Tree line `4510368
  0e553e9e069aa758e76b5421ca3b5023`. The groups' lines sum to the tree's 4,510,368.
- The groups' SQL outlets sum to the tree's own QA totals: 26,690 at BC's edge, 473 dead ends, 8 cut-offs,
  23 `no_parent`, plus 253 `onward` (where a river leaves one group for the next). No subset has two segments
  ending at one outlet node (no convergence predicted). `near_1m` > 0 in 5 subsets, where SSNbler may report an
  unsnapped node: KOTL 2, KUMR 1, SEYM 1, TUTR 1, basin 300 2.
- Groups: median 2 outlets, 99 with 1, the most 2,732 (coastal).
- Estimates (manifest): 178 groups at 24 GB or less, about 10 h serial on one machine; 68 serial groups over
  24 GB (12 over 48, the largest MORK at 76), about 10 h; basins 300/500/600/700/800 about 8 h; the Fraser about
  10 h and the Mackenzie about 17 h on the parallel path at 4 cores. The area step is on for basins 500, 700 and
  800 only.
- Lists (`data/ssnbler/list_*.txt`, gitignored): `list_mac.txt` (178 groups), `list_cloud_groups.txt` (68),
  `list_cloud_basins.txt` (300 first, then 600, 800, 500, 700), `list_cloud_mackenzie.txt`,
  `list_cloud_fraser.txt`; station groups first within a list, then largest first. 253 names, none twice.
- Canary on every machine: `data/ssnbler/canary_trib.gpkg` (the 3,190-line tributary basin with area):
  `SSNBLER_EXPORT=0 SSNBLER_AREA=1 ./ssnbler_check.sh 20 canary_trib 400.107640 - 1` must give 3,190 lines, 0 node
  errors, 1 outlet, 3,189 relationships, afv 2.43e-05 to 1.

## The Mac list, 2026-12-15 01:51Z to 08:49Z (6 h 58 min, one at a time, cap 24 GB)

178 groups, every one with a matching `runs.log` line, none skipped. 172 exit 0 (169 serial, 3 parallel) with the
area step ok; 6 exit 1 with 1 or 2 node errors each and the area step not run. SSNbler's outlet count equals the
SQL's in all 178. Peak 23 GB (BEAV); longest 28 min (SETN, 65,311 lines, parallel); 499 run-minutes in all.
SEYM, flagged by `near_1m`, ran clean; KUMR, also flagged, is one of the six.

### The six node errors

Each error reproduces from its two or three lines alone (`lines_to_lsn` on those lines, as `ssnbler_check.R`
calls it). Read against the fork's own code (`lines_to_lsn`, the topology check):

| group | error | where | cause |
|---|---|---|---|
| CARR | Dangling Node (pointid NA) | chain node 700581831 / 700582127 | SSNbler: interpolated node coordinates |
| LRAN | Dangling Node (pointid NA) | chain node 119050467 / 119050136 | SSNbler: interpolated node coordinates |
| TOAD | Dangling Node (pointid NA) | chain node 205058895 / 205057501 (parallel path) | SSNbler: interpolated node coordinates |
| SAHT | Unsnapped Node x2 | confluence 173017514 / 173017513 / 173017533 | SSNbler: interpolated node coordinates, split by rounding |
| COWN | Intersection Without Node | confluence 710277111 / 868144274 / 868144275 | FWA: 868144274's downstream end is 0.125 mm from the other two |
| KUMR | Dangling Node at an Outlet | the 0.95 m mouth segment 93002030 | the 1 m `topo_tolerance` is longer than the segment |

- **Interpolated node coordinates (SSNbler, 4 groups).** `lines_to_lsn` takes every edge end from
  `st_line_sample(in_edges, sample = c(0, 1))`, which interpolates along the line. On a line with many vertices the
  sampled end differs in the last bits from the vertex: CARR's shared end, bitwise identical in the database
  (y 917505.7119999994 on both lines), samples as 917505.71199999936 from one line and 917505.71199999948 from the
  other. The intersection test (`st_intersection(in_edges, in_edges)`, then `st_intersects` of each point against
  those sampled ends, exact) then matches one end only, and a match count of 1 is reported as "Dangling Node"
  (with pointid NA and nodecat "Confluence", though the node in `nodes.gpkg` is a Pseudonode with one edge in and
  one out). At SAHT the node lies on a half cent (y 1572565.2850000001): two lines sample it as ...2850000001
  and one as ...2849999999, which round (to the 2 decimals `snap_tolerance = 0.001` gives) to .29 and .28, so two
  nodes survive at one place and both read as unsnapped. Straight two-point lines sample their ends exactly and
  do not show it. The same two CARR lines report "Dangling Node" on CRAN's 1.1.2 and on the fork
  (`ssnbler_reprex.R`, case C). The edge relationships and outlets are right in all four.
- **COWN** is the FWA's own geometry: the downstream end of 868144274 (edge type 1450) lies 0.000125 m from the
  node the other two lines share, so it crosses 710277111 at a point that is no line's end. Inside the 1 mm snap
  tolerance; the relationships are right.
- **KUMR**: with `topo_tolerance = 1` the 1 m buffer around the outlet of the 0.95 m segment is crossed by the two
  lines flowing into its top, the "Dangling Node" test; with 0.5 the same three lines give no error and the same
  node classes.
- No outlet mismatch: SSNbler's count equals the SQL's in all 178.
- Drafted for upstream, not posted: the interpolated-ends defect, filed on the SSNbler fork as an
  `upstream-draft` issue with a standalone reprex (two FWA lines; the same result on CRAN 1.1.2 and the fork).
  The upstream issue on the earlier precision defects is open and with its maintainer, so the likely home is a
  short note there, on the owner's word.

## The basin list, 2026-12-15 08:56Z to 17:39Z (this Mac, cap 24 GB, all on the parallel path at 4 cores)

| basin | lines | outlets (SSNbler = SQL) | exit | node errors | peak GB | minutes | area |
|---|---|---|---|---|---|---|---|
| 300 Columbia | 372,476 | 167 | 1 | 2 Unsnapped Node | 14.3 | 174 | not run (over 2 h) |
| 600 Stikine | 279,479 | 54 | 0 | 0 | 12.6 | 100 | not run (over 2 h) |
| 800 Yukon | 137,733 | 200 | 1 | 1 Dangling Node | 7.4 | 25 | not run: stops on node errors |
| 500 Nass | 127,219 | 2 | 0 | 0 | 5.1 | 112 | ok, afv 4.29e-09 to 1 |
| 700 | 103,452 | 36 | 0 | 0 | 4.3 | 114 | ok, afv 1.27e-08 to 1 |

Relationships equal the expected count in all five. Both errors are the interpolated-ends defect (reprex case C),
each reproduced from its own lines with `lines_to_lsn` alone, the lines reversed into flow direction as
`ssnbler_check.R` does:

- 300: 706606098 (1450), 706606099 and 706606202 (1475) meet at (1572618.865, 785265.871), bitwise equal in the
  database. Sampled at its end, 706606202 gives x 1572618.8650000000 where the other two give ...0002, so rounding
  to 2 decimals gives .86 and .87: two "Unsnapped Node" at a half-cent x.
- 800: 225019559 (12 vertices) and 225019602 (17) meet at (720886.98, 1610346.555); sampled, 225019602's end x is
  ...0006 against ...0004: "Dangling Node", pointid NA, Confluence.

So the defect gives 8 false errors in 6 of the 183 subsets run so far (CARR, LRAN, TOAD, SAHT, basins 300 and 800).
800's area step is unmeasured because the check stops before it on any node error.

## The interpolated-ends fix on the SSNbler fork, 2026-12-17

- A separate defect from the upstream issue the fork's 37ca338 fixes (distance precision), so it gets its own upstream issue later, not a comment there (owner, 2026-12-17).
- Fix: `lines_to_lsn()` takes each edge's ends from its first and last vertex with `sf::st_coordinates()` (already imported; `st_startpoint()` is lwgeom's, not sf's, so no new dependency). Branch `fix-vertex-node-ends` on the fork, cut from upstream `main`; draft PR #2 into the fork's `newgraph` (reset to 37ca338). Test `tests/testthat/test-node_ends.R`: CARR's two-line chain and the Columbia's three-line half-centimetre confluence; both fail on 37ca338 (1 and 2 failures) and pass with the fix. Whole suite: 26/0 on the branch, 32/0 merged onto 37ca338.
- Review: 3 rounds (files `ssnbler-review-round1..3.md`), each one finding fixed (a skip comparing the wrong rows; a fixed output directory that could read a stale error file; a vertex count in a comment); no finding inside an earlier fix. Round 1 found old and new outputs byte-identical on SSNbler's MF_streams sample (serial, parallel, XYZ, XYZM).
- Reruns with the fix merged onto 37ca338, in a separate R library: CARR, LRAN, SAHT, TOAD and the Yukon basin (800) all give 0 node errors; relationships and outlets equal the SQL counts (2, 49, 1, 1, 200). The Yukon's area step was first cut off by a 2 h timeout set for the test.
- Rerun 2026-12-18, same build and library: the Columbia (300) gives 0 node errors, 167 outlets = SQL, relationships 372,309 = expected, in 183 min on the parallel path (topology only). The Yukon (800) with the area step: 0 node errors, 200 outlets, relationships 137,533, area ok (afv 5.39e-08 to 1, equal to plain arithmetic on 137,733 edges), 65 min for the whole run, well under the 109 min area estimate. All six subsets that gave false node errors on 37ca338 are clean on the fix. Logs: scratch only (`fixrun2/`), not committed; the numbers are recorded in SSNbler PR #2's body.
- The larger Mac had its disk freed for the 68 large groups and the two big basins (2026-12-17).

## The sweep on the merged fix (1c49549), 2026-12-19 to 2026-12-21

Every group and basin reran on `NewGraphEnvironment/SSNbler@1c49549` (the owner, 2026-12-19). Changing
`fork_sha` in `ssnbler_sweep.sh` made `last_exit()` rerun every name, since it matches `runs.log` lines on
the fork string. The canary (3,190 lines) gave the same line on both Macs: 0 node errors, 1 outlet,
3,189 relationships.

- The 64 GB Mac (cap 24 GB for groups, 40 GB for basins), 2026-12-19T17:38Z to 2026-12-20T13:52Z:
  183 names, 181 exit 0; KUMR and COWN exit 1 with 1 node error each (real FWA geometry, below).
  Outlets equal SQL's in all 183. 1,303 run-minutes.
  - Basins on the parallel path at 4 cores: 300 297 min, 13.6 GB (174 min on 37ca338: run time varies);
    600 117 min, 12.8 GB; 800 71 min with the area step ok, 7.4 GB; 500 111 min with area ok, 5.1 GB;
    700 68 min with area ok, 3.8 GB.
  - The six subsets with false errors on 37ca338 are clean.
- The 128 GB Mac (cap 88 GB for groups, 100 GB for basins): the 68 larger groups, then the Fraser and the
  Mackenzie; 70 names, 69 exit 0.
  - MORK: exit 0, serial, peak 72.0 GB, 13 min.
  - TUTR: exit 1, serial, 29,154 lines, 1 Dangling Node, outlets 50 = SQL's 50, peak 40 GB, 3 min.
    The manifest flagged it `near_1m` = 1 (a segment near the 1 m tolerance), as it did KUMR. Explained
    2026-12-21: its mouth segment 212033570 is 0.368 m long, with 212033569 and 212033586 flowing into its top.
    Those three lines alone, reversed as the check reverses them, give the Dangling Node at `topo_tolerance` 1
    and 0.5 and none at 0.3, with the same node classes (1 confluence, 1 outlet, 2 sources). The KUMR class.
  - The Fraser (basin_100): 1,008,717 lines, exit 0, 0 node errors, 72 outlets = SQL, 1,008,645
    relationships, peak 17.0 GB, 847 min (manifest estimate 613 min and 44.4 GB).
  - The Mackenzie (basin_200): 1,345,022 lines, exit 0, 0 node errors, 398 outlets = SQL, 1,344,624
    relationships, peak 20.0 GB, 1,466 min, finished 2026-12-21T14:25Z (estimate 1,029 min, 58.5 GB).
  - So on the parallel path the manifest underestimates time (x1.38 and x1.42) and overestimates memory
    (x2.6 and x2.9).
- 253 of 253 names have a 1c49549 line: 250 exit 0, 3 exit 1 (KUMR, COWN, TUTR), no exit 3.
- Known causes, carried: `ssnbler_check.R` passes `topo_tolerance` 1. KUMR's 0.95 m mouth segment gives a
  Dangling Node at 1 and none at 0.5. COWN segment 868144274's end is 0.000125 m off its node.
- near_1m: KUMR and TUTR errors; KOTL, SEYM and basin 300 clean (5 flagged subsets).
- The fix test's skip conditions depend on the platform interpolating inexactly (sf 1.1.2, GEOS 3.13.0,
  arm64); say so in the upstream issue draft.

## Errors Encountered

| Error | Resolution |
|-------|------------|
| The Linux stand-in's worker went uncounted (peak 0.3 GB, not 0.5) | The stand-in read the lsn path from `$2`; `Rscript ssnbler_check.R <gpkg> <lsn>` puts it in `$3`. Fixed the stand-in, not the script |
| The first mutation (`w[$1] = 0`) still exited 3 | `q in w` tests membership, so a 0 still counted every process; the mutation that tests the guard removes `|| q in w` |
| Docker mounts from the scratchpad under /tmp | Staged the harness under `$HOME` (Docker on this machine shares no /tmp) |
| `report` died with `tmp: unbound variable` after writing | The EXIT trap named a `local`; made the temp path global |
| `report` refused `<(...)` inputs (`no /dev/fd/63`) | Tested inputs with `-r`, not `-f` |
