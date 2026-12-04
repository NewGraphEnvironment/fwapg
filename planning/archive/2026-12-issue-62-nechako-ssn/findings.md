# Findings — Build a spatial stream network model for one basin from the main-flow tree (#62)

## Issue context

**If we do it:** we have a spatial stream network model built end to end from the main-flow tree, for one basin, and know whether it reproduces the hand-built stream-temperature models it is meant to replace. **If we never do:** the tree (#2) and its upstream area (#4) stay checked pieces that no model has used, and every project keeps building its network by hand.

## Problem

The pieces a spatial stream network model (SSN2, built with SSNbler) needs from fwapg are done and checked:

- a network with no splits: the main-flow tree (#2), 0 splits province-wide, built by SSNbler with no node errors on the fixed fork (#16, #19);
- additive weights: the tree's upstream area (#4), additive at every confluence, SSNbler's additive function values equal to plain arithmetic, and side channels no longer weighted as their river (#55's chart: a median share of 0.5% instead of 50%).

No model has been built from them yet. The two hand-built stream-temperature SSN models (Skeena and Nechako) are the reference: each made its own tree by hand, keyed on blue line keys and measures.

## What to build

For one basin (the Nechako or a Skeena sub-basin, whichever the reference model's sites cover best):

1. Export the tree subset with `upstream_area_ha` (as `ssnbler_check.sh` does).
2. Snap the reference model's temperature sites to the tree.
3. SSNbler: `lines_to_lsn`, `sites_to_lsn`, `afv_edges`/`afv_sites` from the tree's area, `ssn_assemble`.
4. Fit the reference model's SSN2 specification on it.
5. Compare with the reference fit: sites placed, covariance parameters, fixed effects, prediction error.

## Done when

- One command builds the SSN object for the basin from a database with the tree built.
- The fit is compared with the reference model's in a short write-up, saying where they differ and why (network, weights or sites).

## Questions for the plan gate

- Which basin, and which reference model's data can this repo use.
- Where the model code lives: `extras/mainflow_tree/` or a separate repo.

Follows #2 and #4. Related: #19 (every watershed group on the fixed SSNbler fork), #53 (side-channel land, which could shift some weights).

## Versions (2026-12-03)

wet 0.7.3 (github 66bb567, installed this session from 0.7.0), cd 0.6.13 (1e44183), SSNbler 1.1.2.9000 (the
fork at 37ca338), SSN2 0.4.0, sf 1.1-2. Database: the local fwapg with the 2026-11-20 tree and area build.

## Sites (Phase 1)

The reference's 23 sites (Zenodo 6426024 codes, less SLS) map through wet's registry (`prior_code`). wet places
22 of them on the tree (`nhg_15053907_placement.csv`, `tree_linear_feature_id`, 1.2 to 102.6 m from their
segment). CSC (`NHG_01FW003`) is not placed: "no candidate on the named stream and none within 100 m". The
reference placed it with `fwa_index_point(tolerance = 250)`; the unrelated 2023 `nc.ssn` puts it 899 m from its
edge. It is left out of the tree's SSN object and reported, not placed by hand.

`sql/ssn_sites.sql`: all 22 placed sites on a tree segment, in `100.567134`, within 150 m of the segment.

## Subset (Phase 1)

`sql/ssn_subset.sql` on the Nechako, 22 sites: 3,169 path edges and 2,286 stubs (5,455 lines), 19 s. All 9
tests in `sql/ssn_subset_qa.sql` true; tree additive function values 5.8e-08 to 1.

Guard check: with one stub deleted after the build, three tests go false (no tree segment outside the subset
flows into a path edge; no segment the area build routes into a path edge by node is outside the subset; the
shares at every node sum to 1), the other six stay true.

## Build (Phase 2)

`ssn/ssn_build.sh` on the Nechako, 2026-12-04T00:03Z: exit 0, 1-2 min, 5,455 lines, 0 node errors, 1 outlet,
5,454 relationships, 22 sites each snapped onto its own segment, afvArea 5.84e-08 to 1 and at most 1.1e-15 from
the whole tree's value, `ssn_check` TRUE, one network. Peak resident memory 2.9 GB (`/usr/bin/time -l`).

Two changes from the plan, both mechanism:

- No memory watchdog. The script takes `ssnbler_check.sh`'s lock (one SSNbler run at a time) and refuses a
  subset above 20,000 lines rather than sampling memory: 5,455 lines peak at 2.9 GB.
- `ssn_assemble(check = TRUE)` skips its check unless `verbose = TRUE` (a warning says so), so the build
  calls `SSNbler::ssn_check()` itself and fails on anything but TRUE.

Guard check: the same build fed the edges less one stub fails with "1766 edges differ from the whole tree's
additive function value" (largest difference 0.0074), exit 1.

## Reference rerun (Phase 3)

`ssn/reference/reference_rebuild.sh`, 2026-12-04: 2 min 9 s from a fresh clone of fish-passage-22b at e141e05,
outputs byte-identical to the scratch run. Only `if_else2` of poispkgs was needed for lines 6-606. Stand-ins had
to match the API in three ways the first runs hit: an empty result in EPSG:4326 (two points have no stream within
250 m: SLS, which the script drops, and CSC), the geometry column named `geometry`, and XYZ geometry.

- 22 sites, the same 22 as the tree's (CSC drops in both). SFL and ESR on one segment (701115554).
- 233 merged segments. Chilako connector: 700629200 and 700629554, edge type 1450, 37-38 km from the point the
  script measures from (it sorts by measure, then keeps two). The matrices are built from watershed codes and
  measures, so they do not depend on it.
- First query: UNRS 10,089 and FRAN 12,641 rows, over the API's default limit of 10,000.
- 54 flow-connected pairs of 231.

The plan review (`review-62.md`) showed the reference model uses no weight matrix and its area comes from
HydroBASINS (0 rows here). The plan was corrected: area and W not rerun, no reference SSN object; the
like-for-like fit is the Stan model's covariance on each network's H.

## Comparison (Phase 4), 2026-12-04

- Site data: 22 sites, 61 site-years with 50+ of 62 July-August days (51 to 62). Four sites above the reservoir
  (LTL, RSC, WHC, WTL) read about 9 °C against 17-19 °C elsewhere.
- `cd_extract_daily()` returns the identifier as column `id`, not the input's name.
- Pairs (231): flow connection agrees on 229 (54 connected on each; the two that differ are SFL's). H correlates
  0.997, median relative difference 0.0074. By cause: Chilako sites with others, 54 pairs, median 35.4 km; SFL,
  21 pairs, 11.4 km; reservoir sites with sites below, 65 pairs, 3.1 km (tree shorter); the other 91, 0.36 km
  (87% within 1%). Flow-connected pairs that share a route agree to about 2e-6 relative.
- The Chilako: on the tree it drains through side channel blue line 355993638 (reattached) and joins the Nechako
  at the top of 701452631 (35.4 km). Reference H for CNE-NMI is 4.3 km, while CNE is 25.2 km up the Chilako; the
  tree gives 39.5 km. Unconnected Chilako pairs read 33.4-39.6 km longer in the reference.
- A first hypothesis, that the reference counts each site's own merged segment twice in unconnected pairs, was
  tested against its segment table and rejected (residuals of hundreds of km: the merged segments are long).
- Fits (`results/fits.csv`): the reference's covariance by ML, AIC 82.58 / LOOCV 0.985 on its H, 81.13 / 0.932 on
  the tree's; SSN2 REML on the tree: tail-down 73.25 / 0.895, tail-up 89.97 / 1.880, both 76.57 / 0.899. Ranges
  of 1,900 to 69,000 km: weakly identified, as the review expected.

## Errors Encountered

| Error | Resolution |
|-------|------------|
| `ssn_compare.R`: `'coef' is not an exported object from 'namespace:SSN2'` | `stats::coef()`, the S3 generic |
| `ssn_data.R`: column `station_number` missing from cd's result | cd names the identifier `id` |
| reference rerun: `arguments have different crs` in `rbind` | a site with no stream within 250 m returned an sf with no CRS; the stand-in sets EPSG:4326 on an empty result, as the API did |
| reference rerun: `Column geometry is not found` | the API names the geometry column `geometry`; the stand-in renames `geom` |
