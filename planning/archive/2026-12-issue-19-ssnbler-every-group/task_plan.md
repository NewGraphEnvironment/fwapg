# Task: Check every watershed group with the fixed SSNbler fork (#19)

The SSNbler fork from #16 (`NewGraphEnvironment/SSNbler@37ca338`) has been checked on only a handful of subsets of the main-flow tree: the USKE and MSKE groups and the Skeena and Bulkley basins. Fewer than ten of BC's 246 watershed groups have been run through `lines_to_lsn()` on either version, and a defect that does not show up in the Skeena would surface only once SSN2 work depends on the network.

## Context

The SSNbler fork (`NewGraphEnvironment/SSNbler@37ca338`, #16) has run on fewer than ten of BC's 246 watershed
groups. The stream-temperature work hands this network to a model, so a defect has to surface now, not once
that work depends on it. The owner wants the sweep to run on 2026-12-15, on the Macs and on cloud machines,
so that every group runs in about a day (the issue's `## Decisions`, 2026-12-14). The outcome: every group,
plus seven whole basins, has a line in `runs.log` on the fork. Every run that does not exit 0 is explained.
The result is in the README, the research file and a committed per-group table the model work can read.

What exploration found, all measured 2026-12-14 on the local fwapg (tree of 2026-10, area of 2026-11-20):

- **246 groups, 4,510,368 tree segments.** The smallest is VICT (1,796), the largest SETN (65,311). 4 groups are on
  SSNbler's parallel path (≥ 46,340 lines: SETN, TOAD, LIAR, OWIK). 22 are serial at 30,000–40,525 lines
  (MORK the largest). The fork's serial memory (17–18 GB at 21.7k, 24–28 GB at 24.7k, growing with the square)
  puts those at about 40–75 GB. That is over what a 64 GB Mac can give R.
- **46 groups hold 2 or 3 top-level watershed codes** (coastal groups). `ssnbler_check.sh` requires one
  `wscode`, so "each group's wscode" does not cover them.
- **`ssnbler_check.sh` samples memory with macOS only** (`top -l 1 -stats pid,mem`, `sysctl
  kern.memorystatus_level`, `ps -axo`). On a Linux cloud machine every run would exit 4.
- **Every run exports from the database.** A cloud machine would then need a full FWA database.
- **Basins** (top-level codes, tree lines): 200 Mackenzie 1,345,022 · 100 Fraser 1,008,717 · 300 Columbia
  372,476 · 600 Stikine 279,479 · 400 Skeena 261,764 (already clean on the fork) · 800 Yukon 137,733 · 500 Nass
  127,219 · 700 103,452.
- `ssnbler_check.R` already passes `use_parallel = nrow(streams) >= 46340`, so the path is a knob.
- The temperature-station list (306 ECCC stations) lives in wet, not in fwapg's database.

## Decided at the gate

- Owner, 2026-12-14 (AskUserQuestion): **basins = the seven top-level river basins not yet checked** (100, 200, 300, 500, 600, 700, 800),
  topology on all of them, with the area step only where `afv_edges` fits in about 2 h (500, 700, 800). The 400
  Skeena is cited from #16, not re-run. Coastal 9xx rivers are left to the stream-temperature work's region decision (its issue on what a network model needs).
- Owner, 2026-12-14 (issue body): runs may go on cloud machines as well as local ones.
- Mechanism, decided here:
  - **Export once, run anywhere.** The database machine exports every group and basin to a GeoPackage, with
    `upstream_area_ha`, and writes a manifest. Other machines get the files and need no database.
    Why: the database is the only part tied to one machine.
  - **`ssnbler_check.sh` takes `-` for wscode** (the whole group), so a group is one run whatever codes it holds.
  - **Expected outlets come from SQL**, from the geometry, as `qa_topology.sql` counts nodes (1 cm cells). The
    count goes in as the run's expected-outlets argument, so SSNbler and SQL check each other. The manifest also
    sorts each outlet into a class: flows on into the tree outside the subset, BC's edge, dead end, cut-off, or
    `no_parent`.
  - **The serial path stays the default.** A group whose estimated peak is over a machine's cap goes to a larger
    machine. Where no machine has the memory, it reruns with `SSNBLER_PARALLEL=1`, and `runs.log` records the
    path.
  - **One run per machine at a time** (the existing lock). The groups are split across machines by list.
  - **The driver refuses to start unless SSNbler is the pinned fork build**, so a day of runs cannot go to 1.1.2.
  - **A committed per-group results table**, `extras/mainflow_tree/ssnbler_sweep.csv`, is the handover record.
    `runs.log` is gitignored.
- Context from the launching session (a coordinator session), not the owner's instruction:
  > The owner, 2026-12-14: get this planned now so the sweep runs tomorrow over many watershed groups, and the runs may also go on the cloud machines [name and builder removed: this repo is public] as well as the Macs. Work branches from origin/newgraph, where extras/mainflow_tree lives. This repo is public: name no host, tunnel or private repo in its issues, PRs, commits or planning files; say 'a cloud machine' there.

  Quoted with the machine name and the private repo that builds them removed, as the context itself asks.

  Every step it implies is already in the issue body (cloud machines, `## Decisions`) or is how this repo
  works (`newgraph`, public), so it leaves no open decision. The planning files name no host or private repo.

## Phase 1: `ssnbler_check.sh` runs anywhere

(The plan review's findings are in `review-plan.md`; what each changed is marked "review #n".)

- [x] Accept `-` as wscode (group required then): the export filters on the group alone. Update the usage text, header and README.
- [x] `SSNBLER_EXPORT=0`: use the existing `data/ssnbler/<name>.gpkg` and require no `DATABASE_URL`. Refuse if the file is missing, or if it lacks `upstream_area_ha` when `SSNBLER_AREA=1`. Test that refusal on a GeoPackage without the column (review #16). `SSNBLER_EXPORT=only`: export and count, then stop, so the sweep's export uses this script's SQL (review #9).
- [x] `SSNBLER_PARALLEL=1`: force SSNbler's parallel path below 46,340 lines (`ssnbler_check.R` reads it). `SSNBLER_CORES` (default 4, at most the machine's cores, which `lines_to_lsn` refuses to exceed; review #2, #13). `runs.log` gains `path=serial|parallel` and `expected=<n|->` fields (review #7).
- [x] Linux memory sampling. On Linux, read RSS + swap per process from `/proc/<pid>/status` (`VmRSS`, `VmSwap`) and take the system floor from `MemAvailable/MemTotal` in `/proc/meminfo`. Use `ps -A` instead of `ps -ax`, which works on both. macOS stays as is. The process tree and worker-tag logic are shared.
- [x] Test the Linux sampler in a Linux container with procps and mawk, with a stand-in for R that forks children holding known memory. Check: a cap above the use exits 0 with peak about right; a child under the cap plus an orphaned tagged worker over it exits 3; the old sampler exits 4. Mutation (review #20): drop the worker-tag test and the exit 3 must become 0.
- [x] Test on this Mac with tributary 360884603's basin (`400.107640`, 3,190 lines; known: 0 errors, 1 outlet). Run it once as an export, then with `SSNBLER_EXPORT=0` (identical result line), then with `SSNBLER_PARALLEL=1` (same counts, `path=parallel`). Run LTRE with `-`, and VICT with `-` (coastal, many one-segment creeks; review #12).

## Phase 2: the sweep driver

`extras/mainflow_tree/ssnbler_sweep.sh`, three subcommands. Sweep names are `sw_<group>` and `sw_basin_<code>`, so no earlier run in `runs.log` matches (review #8).

- [x] Outlet SQL first, held to known counts with the filters they were measured with (review #10): Nechako (`100.567134`) 8, Skeena (`400`) 1, LTRE (`100.567134`, group LTRE) 3, KLUM (`400`, group KLUM) 1. The counts must match exactly. Then predict, per subset, the dead ends whose junction gap is under 1 m: SSNbler's 1 m `topo_tolerance` may read them as Unsnapped node errors rather than outlets (review #11).
- [x] `export` (database machine): writes `data/ssnbler/sweep_manifest.csv`, with one row per group and per basin. Columns: name, wscode, group, lines, md5 of the GeoPackage, expected outlets, outlets by class, predicted short-gap dead ends, estimated serial peak GB, estimated parallel minutes, estimated area-step minutes, area on/off, priority. Each GeoPackage is written by `ssnbler_check.sh` with `SSNBLER_EXPORT=only SSNBLER_AREA=1`. The manifest header records the tree's build (row count and the md5 of `upstream_area_ha`).
- [x] `run <list> <cap_gb>`: runs each name in the list through `ssnbler_check.sh` with `SSNBLER_EXPORT=0`, `SSNBLER_AREA` per row and the expected outlets. It skips a name whose last `runs.log` line on the fork is exit 0, 1 or 6, and reruns a memory or failed result (review #1). It skips a name whose estimate is over the cap, logging `needs a larger machine`. It refuses to start unless `packageDescription("SSNbler")` is the pinned build (37ca338, then 1c49549 from 2026-12-19), and refuses a GeoPackage whose md5 or line count differs from the manifest (review #5). One process loops over the list.
- [x] The area step runs on every group. On basins it runs only where the estimated `afv_edges` time is ≤ 120 min (quadratic from KLUM: 3.5 min at 24,732 edges).
- [x] `report`: merges the `runs.log` lines brought back from each machine with the manifest into `extras/mainflow_tree/ssnbler_sweep.csv`, one row per name, taking each name's last fork line (review #1). Columns: exit, r_exit, node errors, relationships, outlets (SSNbler and SQL, with the SQL classes), peak GB, minutes, path, area result, SSNbler build, machine kind (`mac` or `cloud`, from which machine's log the line came; no host names). An r_exit of 137 is classed as a likely memory kill (review #3). It refuses a name with no fork line.
- [x] Priority: the groups holding wet's temperature stations go first. Take the station list once from wet and intersect it with `fwa_watershed_groups_poly`. Keep the list in `data/ssnbler/priority.txt` (gitignored), and record in `findings.md` how it was made. The CSV gets a `stations` count column. If the list cannot be had before the sweep, run largest-first and say so.
- [x] Split the list across machines (review #18, #19): the Mackenzie and the Fraser start first, each on its own cloud machine, as soon as the export is copied. The Columbia goes next as the parallel calibration point (review #2, #14). Then groups estimated over the local cap and the other basins go to cloud machines, the rest to the Macs, balanced by estimated minutes, station groups first.
- [x] Right after Phase 1 (review #17): write what a cloud machine needs in an issue in the repo that builds the machines: R, sf, GDAL with the GPKG driver, procps, the pinned fork, cores, memory for the largest serial group and for the Mackenzie on the parallel path, disk for the GeoPackages (review #4). It names no host here.

## Phase 3: run the sweep

- [x] Export on the database machine; record the manifest's tree build, file sizes and md5s.
- [x] On each machine, canaries first: the 3,190-line tributary basin (its result line must equal this Mac's: lines, errors, outlets, relationships, afv range); on each Linux machine also MSKE serial (known 24-28 GB footprint on macOS) and the tributary basin with `SSNBLER_PARALLEL=1`, to calibrate Linux memory and the worker tagging (review #15). Done 2026-12-19: both machines were Macs; the canary gave the same line on each (no Linux machine ran, so the Linux calibration did not apply).
- [x] Run the lists. Requeue each exit 3 on a larger machine, or as `SSNBLER_PARALLEL=1` where none has the memory. Rerun each exit 4 or 5 once after reading its log. Done: no exit 3, 4 or 5 in the rerun on 1c49549.
- [x] Bring every machine's `runs.log` lines back, and each failed run's log and `lsn_<name>/` (review #6). Run `report`. Done 2026-12-21: `ssnbler_sweep.csv`, 253 rows.

## Phase 4: explain every run that is not clean

- [x] For each node error: map it, and compare it with `fwapg.mainflow_tree_qa` and the network geometry. Decide whether it is real FWA topology or an SSNbler defect.
- [x] For an outlet mismatch (SSNbler ≠ SQL): find the nodes that differ, and decide whether the cause is the SQL or SSNbler.
- [x] For a defect: a minimal reprex (extend `ssnbler_reprex.R`) and an `upstream-draft` stub on the SSNbler fork, drafted and shown. Nothing is posted to the upstream SSNbler repository without approval.
- [x] The owner, 2026-12-17: fix the interpolated-ends defect on the SSNbler fork first (PR #2 into its `newgraph` branch), merge on the owner's word, pin `ssnbler_sweep.sh` and the docs to the merged commit, install it on every machine, rerun the six affected subsets (the Yukon with its area step) and run the remaining lists on it. Only then draft the upstream issue: the bug, a reprex, the fix inline, where it works, a pull request on offer; shown to the owner, not posted without approval. Done: merged 2026-12-19 (1c49549), every name rerun by 2026-12-21; the upstream draft is in the SSNbler fork stub issue (#1), shown to the owner 2026-12-21, not posted.
- [x] Exit 3 at the end, after requeues, is reported as a memory result, separately. The README and CSV say which groups ran on the forced parallel path, so their serial path stays unchecked (review #21). Done: no exit 3, and no group took the forced parallel path.

## Phase 5: write it down

- [x] `extras/mainflow_tree/README.md`, "SSNbler check": a "Every watershed group and the big basins" subsection. It gives how many ran clean, each one that did not and why, the seven basins' results, memory and time by path, how to run the sweep, and the outlet classes for the handover. Also the `-` wscode, `SSNBLER_EXPORT`, `SSNBLER_PARALLEL` and Linux.
- [x] `research/fwa_mainflow_tree.md`: revise "Flow direction" in place with the province-wide result. Add the serial and parallel memory and time measured across 246 groups, and any new SSNbler fact. Update the header's `**Verified:**`.
- [x] Edit the issue #19 body: tick the "Done when" items, and record under `## Decisions` the basin choice, `-` for a whole group, and export-once (review #22).

## Owed at the end (reported, done after merge)

- [ ] Close #19 by hand after the merge into `newgraph`, with a comment naming the PR.
- [ ] Tick item 1 ("The network checked on every watershed group") in the stream-temperature roadmap issue (the wet repository), with a pointer to the merged PR.

## Validation

- [x] Tests pass (the Phase 1 container and Mac runs, the Phase 2 outlet fixtures)
- [x] `/code-check` clean (`/code-check branch` once over the branch before the PR)
- [x] PWF checkboxes match landed work
- [x] `/planning-archive` on completion

Verification, end to end:
- `ssnbler_check.sh` changes: the known-answer subsets in Phase 1, with export and reuse giving identical result lines. The Linux sampler is proved by a cap kill that the old sampler would miss.
- Outlet SQL: four known counts reproduced exactly before the sweep.
- Cross-machine agreement: the canary's line is identical on every machine.
- Completeness: `report` refuses unless all 246 groups and seven basins have exactly one fork result.
  `ssnbler_sweep.csv` has 253 rows.
- Every non-zero exit in the CSV has a row in the README or research file saying why.

Critical files: `extras/mainflow_tree/ssnbler_check.sh`, `extras/mainflow_tree/ssnbler_check.R`,
new `extras/mainflow_tree/ssnbler_sweep.sh`, new `extras/mainflow_tree/ssnbler_sweep.csv`,
`extras/mainflow_tree/README.md`, `research/fwa_mainflow_tree.md`. Reused: `sql/qa_topology.sql`'s 1 cm node
cells, `fwapg.mainflow_tree_qa`, the lock and worker-tag logic in `ssnbler_check.sh`.

