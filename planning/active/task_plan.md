# Task: Build a spatial stream network model for one basin from the main-flow tree (#62)


The pieces a spatial stream network model (SSN2, built with SSNbler) needs from fwapg are done and checked:

- a network with no splits: the main-flow tree (#2), 0 splits province-wide, built by SSNbler with no node errors on the fixed fork (#16, #19);
- additive weights: the tree's upstream area (#4), additive at every confluence, SSNbler's additive function values equal to plain arithmetic, and side channels no longer weighted as their river (#55's chart: a median share of 0.5% instead of 50%).

No model has been built from them yet. The two hand-built stream-temperature SSN models (Skeena and Nechako) are the reference: each made its own tree by hand, keyed on blue line keys and measures.


## Context

The tree (#2) and its upstream area (#4) are built and checked, but no model has used them yet. #62 builds an
SSN object for one basin from the tree, with one command, and compares it with the hand-built reference model.
The gate answers (2026-12-03, owner):

- **Basin: the Nechako.** The reference repo, fish-passage-22b, is public and can be named.
- **Comparison: site matrices plus an SSN2 fit, on both networks. No Stan refit.**
- **Code home: `extras/mainflow_tree/ssn/`, on the `newgraph` branch.**
- Owner's note: take inputs from our own tools and the local database, not the way the reference fetched them
  (fwapgr API calls, ERA5 from a shared drive), and treat the reference code with care.

What the exploration found, and what it changed:

- **Both references are Bayesian air2stream models in Stan** (`ssn-air2stream.stan`). Neither is an SSN2 model.
  The network enters only through site matrices (H, D, flow connection, W). Their fit outputs sit in
  `output/`, which is gitignored and lives on shared drives this machine cannot read. So the fit comparison is
  SSN2 on both networks, as the gate chose.
- **The Nechako reference** (`SSN-distances-temp.R`, fish-passage-22b@e141e05; the repo has no licence file):
  - sites: UNBC NHG loggers, Zenodo 6426024, 24 sites less SLS (on a spillway), indexed with
    `fwa_index_point(tolerance = 250)`;
  - network: wscode prefixes of the sites in 12 watershed groups, keeping stream orders max and max-1, dropping
    edge types 1100, 1150, 1300 and 1350, re-adding the Chilako-Nechako connector, merged into segments between
    site confluences;
  - weights: area from `hydroshed()` at a point 10% up each segment (one segment special-cased), with the
    additive function and W computed by hand over the pruned segments, and the distances by nested loops.
  - Its committed `nc.ssn` is an unrelated 2023 DEM-derived openSTARS network (42,384 edges) that no script
    reads. It is not the reference.
- **Our own tools already cover the inputs:**
  - `wet` reads the newer NHG record (Zenodo 15053907, 32 sites, 2019-24, CC BY 4.0) through
    `wet_temp_daily("NHG_<code>")`, with screening. Its registry `nhg_15053907_sites.csv` maps each site to its
    6426024 code (`prior_code`, 24 sites), and `nhg_15053907_placement.csv` already places 28 sites on the
    main-flow tree (`tree_linear_feature_id`, median 19 m).
  - `cd::cd_extract_daily()` gives daily ERA5-Land air temperature at points, with no account needed.
  - Installed: `wet` 0.7.0 against v0.7.3 (PKGSTALE), `cd` 0.6.13 (current), the SSNbler fork at 37ca338,
    SSN2 0.4.0.
- **Size:** the Nechako (`100.567134`) is 209,531 tree lines. SSNbler's `afv_edges` time grows with the square
  of the edge count (README, "SSNbler check"), so a whole-basin LSN takes hours. `whse_basemapping.fwa_stream_networks_mainflow_tree.upstream_area_ha`
  is fully populated on this machine's database (4,510,368 of 4,510,368).

## Decided at the gate

- Basin: Nechako. Comparison: matrices plus SSN2 fit on both networks, no Stan refit. Code in
  `extras/mainflow_tree/ssn/`. (Owner, 2026-12-03.)
- Inputs come from our own tools and the local database: water temperature from `wet`, air temperature from
  `cd`, sites from `wet`'s tree placement, area from the tree. No fwapgr API calls, no ERA5 from a shared
  drive. (Owner's note, 2026-12-03.)
- Mechanism, decided in the plan:
  - **Subset = site paths plus sibling stubs.** Edges on any site's path down the tree to the Nechako mouth,
    plus the first tree segment of every tributary that flows into a path edge. With every sibling present,
    SSNbler's segment shares, and so the additive function values, equal the whole tree's, while the LSN stays
    a few thousand lines on the serial path. Each value is checked against the same value worked out over the
    whole basin tree.
  - **Sites = the reference's 23** (6426024 codes less SLS), at `wet`'s tree placement, checked in SQL against
    the tree. A site `wet` leaves unplaced is listed in the write-up, not placed by hand.
  - **Reference network = the reference script's own logic, with only its I/O pointed at the local database**
    (`fwa_query_collection` to SQL on `fwa_stream_networks_sp`, `fwa_index_point` to `FWA_IndexPoint`,
    `hydroshed` to `FWA_WatershedAtMeasure`). It runs once, from a pinned scratch clone. Only its outputs are
    committed (segments with area, site matrices), with provenance; its code is not copied into fwapg. Any
    change beyond I/O goes in `findings.md` as a defect found, not silently fixed.
  - **SSN2 model:** one row per site, the mean July-August daily water temperature over the years with at least
    50 of 62 days. Covariate: `cd`'s mean air temperature on the same days. Covariance: tail-up exponential
    (weighted by `afvArea`), tail-down exponential and nugget. Phase 4 may revise the response definition if
    the data force it, with the reason written in `findings.md`.

## Phase 1: Inputs

- [x] Install `wet` v0.7.3 (`pak::pak("NewGraphEnvironment/wet@v0.7.3")`), and record `cd`, `wet`, SSNbler and
      SSN2 versions in `findings.md`
- [x] Write `ssn/sql/ssn_sites.sql`: the 23 reference sites from `wet`'s registry, each joined to the tree
      segment `wet` placed it on, with distance and `blue_line_key`, failing on a placement off the tree
- [x] Write `ssn/sql/ssn_subset.sql`: path edges from each site's segment to the Nechako mouth, plus sibling
      stubs, over the tree's own nodes (1 cm, as `sql/qa_topology.sql` joins them), with `upstream_area_ha`
- [x] Checks first, in `ssn/sql/ssn_subset_qa.sql`: every edge that flows into a path edge is in the subset;
      one outlet; additive function values over the whole basin tree (plain arithmetic in SQL) for the subset
      edges, which Phase 2 compares with SSNbler's

## Phase 2: Build the SSN object (one command)

- [x] `ssn/ssn_build.sh` (`DATABASE_URL`, `ssnbler_check.sh`'s lock and memory cap): exports sites and subset
      to `data/ssn/`, runs `ssn_build.R`, and appends a line per run to `data/ssn/runs.log`
- [x] `ssn/ssn_build.R`: reverse lines; `lines_to_lsn` (`snap_tolerance = 0.001`, as `ssnbler_check.R`);
      `sites_to_lsn`; `updist_edges`/`updist_sites`; `afv_edges`/`afv_sites` from `upstream_area_ha`;
      `ssn_assemble`; `SSN2::ssn_create_distmat`. Fails on any node error, more than one outlet, a site not
      snapped, or an additive function value off the whole-tree value by more than 1e-9
- [x] Run it on the Nechako, and record lines, minutes, peak memory and checks in `findings.md`

## Phase 3: Reference network

Corrected after the plan review (planning/active/review-62.md), 2026-12-04: the reference's area comes from
HydroBASINS (`postgisftw.hydroshed`), not the FWA, and its model (`ssn-air2stream.stan`) never uses the weight
matrix: its covariance is `var_td * exp(-3 H / alpha_td)` plus a nugget on every pair. So area and W are not
rerun, no reference SSN object is built, and the like-for-like fit is that covariance on each network's H.

- [x] Rerun `SSN-distances-temp.R`'s network and distance lines (6-606, 712-719) unchanged, with only data access
      pointed at the local database, on the 6426024 sites: `ssn/reference/reference_rebuild.sh` clones e141e05,
      cuts the lines and sources them under `reference_rebuild.R`'s stand-ins
- [x] Commit its outputs to `ssn/reference/` (sites; H, D, flow-connection and euclidean matrices; segments
      without geometry; the Chilako connector), with a README giving the source commit, what was replaced, what
      was not rerun and why, and the defects the rerun met

## Phase 4: Compare

- [x] `ssn/ssn_data.R`: daily water temperature (`wet_temp_daily`) and air temperature (`cd_extract_daily`) at
      the 22 sites both networks hold, reduced to the per-site response and covariate, to
      `ssn/results/site_data.csv`
- [x] `ssn/ssn_compare.R`, writing CSVs under `ssn/results/`:
  - sites placed: the tree's segment against the reference's index point (SFL and ESR share one in the
    reference);
  - each matrix pair (H, D, flow connection), tree against reference, every difference classed as network
    (connection or distance with both sites on the same stream) or sites (placement);
  - the reference model's covariance (exponential on H, plus nugget), fitted by ML on the reference's H and on
    the tree's: parameters, fixed effects, LOOCV RMSE with a refit per fold;
  - SSN2 on the tree's SSN object, the tree's additions: tail-down + nugget, tail-up (afvArea) + nugget and
    both, compared by AIC and `SSN2::loocv`
- [x] Write-up: `ssn/README.md`, saying where the two differ and why (network, weights or sites), with the
      verdict in `research/fwa_mainflow_tree.md` and a pointer from `extras/mainflow_tree/README.md`

## Phase 5: Close

- [ ] `/code-check branch`
- [ ] `/planning-archive`, then `/gh-pr-push` with `--base newgraph`

## Owed at the end (reported, done after merge)

- [ ] Mark #62 done by hand once the PR into `newgraph` merges, with a comment naming the PR (a merge into
      `newgraph` closes nothing on its own)

## Validation

- [ ] Tests pass: `ssn_subset_qa.sql` checks clean, and `ssn_build.sh` exits 0 on the Nechako
- [ ] `/code-check` clean (once over the branch with `/code-check branch`)
- [ ] PWF checkboxes match landed work
- [ ] `/planning-archive` on completion

How each change is proved:

- **Subset completeness:** a SQL check that no tree edge flowing into a path edge is missing.
- **Weights:** SSNbler's `afvArea` on every subset edge equals the whole-tree arithmetic within 1e-9, relative.
- **Topology:** 0 node errors and 1 outlet. Relationships number one fewer than the edges, none flowing into two.
- **Reference rebuild:** `reference_rebuild.sh` from a fresh clone reproduces the outputs byte for byte, and each
  cut line range is checked against its first and last line before it runs.
- **Fit:** the tree's and the reference's fits are reported side by side, with LOOCV RMSE on the same 22 sites.

