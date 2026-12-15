# Plan review for #19 (Plan agent, 2026-12-15 01:14Z spawn; returned during Phase 1)

Findings as the reviewer gave them, each with its verdict after a probe. The full text of the reply was
condensed; file:line references are to the working tree at the time.

| # | kind | finding | verdict |
|---|---|---|---|
| 1 | Blocker | `run` skips a name with any fork line and `report` refuses two different results, so a rerun of an exit 3/4/5 is skipped or refused | **folded**: the last line for a name wins; `run` skips only a name whose last line is exit 0, 1 or 6 |
| 2 | Blocker | the parallel path at 1.0-1.35M lines may not finish in a day (fork: 52k in 3 min, 262k in 54 min, about lines^1.8); `no_cores = 4` is hard-coded | **folded**: `SSNBLER_CORES`; the Mackenzie and Fraser start first; the Columbia is the calibration point; parallel time estimate in the manifest |
| 3 | Gap | an OOM kill on Linux is SIGKILL (R exits 137), read as exit 5; /proc/meminfo shows the host inside a cgroup | **folded in part**: `report` classes r_exit 137 as a likely memory kill; the cloud machines are VMs, not containers (no cgroup reading) |
| 4 | Gap | slim images have no `ps` (procps): every sample would fail | **folded**: procps and GDAL with GPKG in the machine needs |
| 5 | Gap | copied GeoPackages are not checked | **folded**: md5 and line count per file in the manifest; `run` compares the count |
| 6 | Gap | failed runs need their `lsn_<name>/` back, not only logs | **folded** |
| 7 | Gap | runs.log lacks the expected outlet count and machine kind | **folded**: `expected=` in the line; machine kind from which machine's runs.log it came |
| 8 | Gap | old runs.log names (`klum_area`, ...) could collide | **folded**: sweep names are `sw_<group>` / `sw_basin_<code>` |
| 9 | Gap | export SQL duplicated in the driver | **folded**: `SSNBLER_EXPORT=only` in `ssnbler_check.sh`; the driver calls it |
| 10 | Assumption | LTRE 3 and KLUM 1 were measured with a wscode filter | **folded**: fixtures use the same filters as measured |
| 11 | Assumption | a dead end with a junction gap under 1 m reads as an Unsnapped node error (topo_tolerance 1 m), not an outlet; PostgreSQL and R round half differently | **folded**: manifest predicts these from `mainflow_tree_qa.junction_gap_m < 1`; Phase 4 reads them first |
| 12 | Assumption | 1-segment components untested; coastal groups hold many | **folded**: VICT in the Phase 1 tests |
| 13 | Assumption | 46,340 may count nodes | **disproved**: the fork's `lines_to_lsn` tests `n_edges >= max.edges` (46340). The probe also found it stops when `no_cores` exceeds the available cores, which makes #2's knob necessary |
| 14 | Assumption | parallel memory at 1.35M lines only inferred | **folded**: the cap guards it; the Columbia calibrates before sizing |
| 15 | Assumption | Linux RSS+swap vs macOS footprint; the small canary cannot calibrate | **folded**: second canary, MSKE serial plus a parallel canary, on each Linux machine |
| 16 | Assumption | ogrinfo may exit 0 on an SQL error, so the area-column check may never fail | **to test** in Phase 1 on a GeoPackage without the column |
| 17 | Ordering | the cloud machine issue is on the critical path | **folded**: filed right after Phase 1 |
| 18 | Ordering | start the two longest basins first | **folded** |
| 19 | Ordering | fixtures, export, station list, split | **folded** |
| 20 | Acceptance | the old sampler exits 4 at any cap, so it proves nothing about the cap | **folded**: mutation run, the worker-tag test removed, must turn the exit 3 into 0 |
| 21 | Acceptance | say which groups ran forced parallel | **folded**: `path` column, listed in the README |
| 22 | Scope | `-` for wscode and export-once depart from the issue's "What to do" | **folded**: recorded under the issue's `## Decisions` |
