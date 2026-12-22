## A spatial stream network model from the main-flow tree: the Nechako

An SSN object built end to end from the main-flow tree and its upstream area, for the Nechako, at the sites of
a hand-built stream-temperature model, and compared with that model's network (NewGraphEnvironment/fwapg#62).

    ./ssn_build.sh                                              # DATABASE_URL; about 2 min
    Rscript ssn_data.R data/sites.csv results                   # water and air temperature at the sites
    ./reference/reference_rebuild.sh                            # the reference's network, rerun (reference/README.md)
    Rscript ssn_compare.R data/nechako.ssn reference results    # the comparison, into results/

`ssn_build.sh` runs only when neither it nor `../ssnbler_check.sh` is already building a network on the machine
(`../ssnbler_lock.sh`, which needs `perl`). It needs a database with the tree and its upstream area built (`../mainflow_tree.sh`), wet 0.7.3 or later and the SSNbler fork `../README.md` names. `ssn_data.R` needs wet and cd 0.6.13. The comparison was run on
2026-12-04 with SSNbler 1.1.2.9000 (the fork at 37ca338), SSN2 0.4.0, wet 0.7.3 and cd 0.6.13.

### The sites

The reference is `SSN-distances-temp.R` in NewGraphEnvironment/fish-passage-22b, the network behind an air2stream
stream-temperature model of the Nechako. Its sites are UNBC's Northern Hydrometeorology Group loggers (Zenodo
6426024, CC BY 4.0), 24 less SLS, which is on a spillway. wet maps them to the later record (Zenodo 15053907) and
places them on the main-flow tree (`nhg_15053907_placement.csv`). It places 22. CSC (Cheslatta Lake) has no
candidate on its named stream and none within 100 m, and the reference's own rerun drops it too (no stream within
250 m). Both networks are compared on the same 22 sites.

The tree's positions are wet's, from the later record's coordinates. They agree with the reference's indexed
points to within 6 m at 21 sites. SFL is the exception: the earlier record puts it at the Endako's position, 6 km
from the Stellako, so the reference puts SFL and ESR on one segment of the Endako (701115554). The tree puts SFL
on the Stellako (701123578).

### The build

`sql/ssn_subset.sql` takes every site's path down the tree to the Nechako's mouth, plus the **sibling stubs**:
every tree segment that flows into a path edge and is not one. With every sibling present, each edge's share of
its confluence, and so its additive function value, is the same as in the whole tree. The network stays small
enough for SSNbler's serial path: 3,169 path edges and 2,286 stubs, 5,455 lines (the basin holds 209,531).
`sql/ssn_subset_qa.sql` holds the subset to that: no tree segment outside it flows into a path edge, by the
geometry and by the area build's own routing; the shares at every node sum to 1; one outlet; no splits.

`ssn_build.R` then runs SSNbler on it (`lines_to_lsn`, `sites_to_lsn`, `updist_*`, `afv_edges`/`afv_sites` from
`upstream_area_ha`, `ssn_assemble`, `ssn_check`) and writes the distance matrices. Each site is first put on the
segment wet placed it on, and the build fails if one lands elsewhere. On the Nechako: 0 node errors, 1 outlet,
22 sites on their own segments, additive function values 5.8e-08 to 1, within 3.9e-15 (relative) of the same
values worked out over the whole tree. Peak memory 2.9 GB.

### The reference

The reference model is Bayesian, written in Stan (`ssn-air2stream.stan`). The network reaches it only through
total and downstream hydrologic distance and flow connection between the sites. Its covariance is
`var_td * exp(-3 H / alpha_td)` plus a nugget on every pair, and it takes no weights. Its script also computes
area and a weight matrix. The area comes from HydroBASINS, not the FWA, and the model does not read the result.
So only the network and the distances are rerun (`reference/`), and the Stan model itself is not refitted. Its
fit outputs are not in its repository.

### Where the two differ

The two networks agree on flow connection for 229 of the 231 pairs of sites (54 connected on each); the two that
differ are SFL's. Total hydrologic distance (H) correlates at 0.997, with a median difference of 0.7%. The
differences come from three places. `results/pairs.csv` gives each pair its row of this table (`group`) and a
`class`: `sites` where either site is on a different segment on the two networks, `network: connection`,
`within 1%`, or `network: distance`.

| pairs (`group`) | count | median difference | `class` | what |
|---|---|---|---|---|
| a Chilako site (CNE, CTL, OFL) with a site off the Chilako (`Chilako`) | 54 | 35.4 km | all `network: distance` | where the Chilako joins the Nechako |
| SFL with any site (`SFL`) | 21 | 11.4 km | all `sites` | SFL is on the Endako in the reference, on the Stellako on the tree |
| a site above the reservoir (CNR, LTL, RSC, WHC, WTL) with one below (`reservoir`) | 65 | 3.1 km, the tree shorter | 58 `within 1%`, 7 `network: distance` | the route through the reservoir, not traced here |
| every other pair (`other`) | 91 | 0.36 km | 79 `within 1%`, 12 `network: distance` | route measures against geometry, segment by segment |

**The Chilako.** On the tree the Chilako drains through a side channel (blue line 355993638, reattached) and
reaches the Nechako at 35.4 km (the top of segment 701452631). The reference works its distances out from watershed codes and route measures,
not from the geometry, and gives the Chilako sites distances that do not fit any one junction. The pair CNE and
NMI shows it: CNE is 25.2 km up the Chilako, and NMI is 21.3 km up the Nechako, below the Chilako. On the tree
they are 39.5 km apart. The reference gives 4.3 km, shorter than CNE's own distance to the Chilako's mouth. For
pairs that are not flow-connected, the reference gives the Chilako sites 33.4 to 39.6 km more than the tree.

**Weights.** The reference model has no weights to compare. The tree supplies them: additive function values from
its own area, additive at every confluence, which a tail-up model needs.

### The fits

One row per site: mean July-August water temperature, from the years with at least 50 of the 62 days, against
cd's air temperature on the same days (`results/site_data.csv`, 61 site-years). `results/fits.csv`:

| network | model | AIC | LOOCV RMSE, refitted (°C) | LOOCV RMSE, parameters kept (°C) |
|---|---|---|---|---|
| reference | the reference's covariance (exponential on H + nugget), ML | 82.6 | 0.98 | 0.96 |
| tree | the same, ML | 81.1 | 0.93 | 0.91 |
| tree | SSN2 tail-down exponential + nugget, REML | 73.3 | | 0.89 |
| tree | SSN2 tail-up exponential (afvArea) + nugget, REML | 90.0 | | 1.88 |
| tree | SSN2 tail-up + tail-down + nugget, REML | 76.6 | | 0.90 |

- With the reference's own covariance, the tree's distances fit slightly better than the reference's (AIC 1.5
  lower, LOOCV RMSE 0.05 °C lower). The air temperature effect is 0.45 on the reference and 0.49 on the tree.
- On the tree, SSN2's tail-down model predicts best, compared with the parameters kept at the full fit, as
  SSN2's `loocv` keeps them. Tail-up on the tree's weights, alone, predicts worst. Adding it to tail-down changes
  little.
- **Read the covariance parameters with care.** With 22 sites the fitted ranges are thousands of km, far beyond
  the basin, so each spatial term acts close to a smooth trend in distance. The matrices above are the firmer
  comparison. AIC compares rows fitted the same way only: ML and REML likelihoods are not on one scale. The
  refitted LOOCV fits the covariance again without each site; the other keeps the parameters fitted on all 22
  and re-estimates only the fixed effects, so it reads lower.

### Files

| file | holds |
|---|---|
| `ssn_build.sh`, `ssn_build.R`, `ssn_sites.R` | the one-command build |
| `sql/ssn_sites.sql`, `sql/ssn_subset.sql`, `sql/ssn_subset_qa.sql` | the sites' checks, the subset and its tests |
| `ssn_data.R`, `ssn_compare.R` | the site data and the comparison |
| `reference/` | the reference's network, rerun, and what the rerun found |
| `results/` | `site_data.csv`, `site_years.csv`, `sites.csv`, `pairs.csv`, `fits.csv` |

`data/` (local, not tracked) holds the build: `sites.csv`, `edges.gpkg`, `sites.gpkg`, `lsn/`, `nechako.ssn`,
`build.log` and `runs.log`. The build writes `fwapg.mainflow_tree_ssn_sites` and `fwapg.mainflow_tree_ssn_edges`.
