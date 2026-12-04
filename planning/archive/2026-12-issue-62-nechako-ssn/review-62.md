# Plan review for #62 (Plan agent, 2026-12-03, returned 2026-12-04)

Spawned at 23:56Z after the baseline, against `task_plan.md`, the issue, `extras/mainflow_tree/`, the reference
clone, wet and cd. Its findings and what was done with each, each probed before acting.

| finding | class | verdict |
|---|---|---|
| Paths plus sibling stubs give the whole tree's additive function values: SSNbler groups siblings by shared downstream node (`get_segment_pi`), `afv_sites` copies the edge value | Q1 | Confirmed; the build holds every edge to it (relative difference 3.9e-15) |
| "Flows into" must be a 1 cm node; a site path crossing a dead end would stop short | Gap | Already so (`ssn_subset.sql` walks 1 cm nodes); "one outlet" is a test, and passes on the Nechako's 22 sites |
| The walk must stop at the last edge under `100.567134` | Gap | Already so (`in_basin`) |
| Whole-tree shares must take every tree segment at the node, not the subset | Acceptance | Already so (`ssn_tree_nodes`); the stub-deleted mutation turns the sum-to-1 test false |
| Use a relative tolerance on afv | Acceptance | Taken: `ssn_build.R` now checks relative difference |
| `sites_to_lsn` snaps to the nearest edge, not by id | Gap | Already handled: each site is put on its placed segment, off both ends, in SQL, and the build fails if a site lands elsewhere |
| "A few thousand lines" not measured; count before Phase 2 | Assumption | Measured in Phase 1: 5,455 lines; the build refuses above 20,000 |
| 22 sites, not 23 (CSC unplaced) | Acceptance | Confirmed; the plan says 22 |
| SFL in the earlier record is at the Endako's position; the reference will put SFL and ESR together | Assumption | Confirmed by the rerun (both on 701115554); in the reference README and the write-up |
| Placement checks: `tree_rows` equals the current count, measure within the segment | Gap | Declined: `ssn_sites.sql` checks the segment is in the tree, in the basin and within 150 m, which catches a moved segment directly |
| SQL cannot read wet's CSVs | Gap | Already so: `ssn_build.sh` loads them with `\copy` |
| wet 0.7.3 already installed | Assumption | True after this session's install; the plan's note was written before it |
| `hydroshed` is HydroBASINS, not FWA; empty here | Blocker | Confirmed (`db/schema.sql` `postgisftw.hydroshed`; `hydrosheds.hybas_lev12_v1c` has 0 rows). Resolved without an owner fork: the reference model never uses W (next row), so area is not rerun |
| The reference model has no W and no tail-up | Scope | Confirmed (`ssn-air2stream.stan` data block: D, I, H, flow_con_mat; covariance exp(-3H/alpha) on every pair). Plan corrected: no reference SSN object; the like-for-like fit is that covariance on each network's H; SSN2 tail-up/tail-down fits are the tree's additions |
| The script needs poispkgs helpers and its sites store | Gap | Only `if_else2` was needed for lines 6-606; sites parsed from the cached ReadMe with the MTL fix |
| First query probably truncated by the API's 10,000 limit | Assumption | Confirmed for two groups (UNRS 10,089, FRAN 12,641); recorded, not emulated |
| Chilako connector picked by measure, not distance | Gap/defect | Confirmed: two 1450 segments 37-38 km from the point. Recorded; the matrices do not depend on it |
| Segment-11 special case, merged segment direction, Z/M | Gap | Moot: area and the reference SSN object are not built |
| Reference W against its own W will fail by construction | Acceptance | Moot: dropped with the reference SSN object |
| 22 sites against 5 covariance parameters: weak identifiability; LOOCV may keep parameters fixed | Assumption | Taken: the like-for-like fit has 3 covariance parameters, LOOCV refits per fold, and the verdict leans on the matrices |
| Try Phase 3 before Phase 2 | Ordering | Declined: Phase 2 had landed when the review returned; Phase 3 ran next and changed no Phase 2 code |
