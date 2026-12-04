# Code-check round 1: #62 branch (git diff dacd7b7...HEAD)

## Checklist read

- code-check-infra.md: in full.
- code-check-python.md: in full (no Python in the diff).
- code-check.md: the prose of every H3 under `## Mechanisms` (table rows and evidence blocks skipped); no other headings.
- code-check-r.md: "Postgres row order is never fixed unless the query fixes it...", "`sort()` and `order()` collate by `LC_COLLATE`...", "A database driver's value is not a base R type — and it fails twice"; the rest by index line only (about 150 not read).
- code-check-shell.md: "psql does not interpolate `:'var'` inside a dollar-quoted string, and `\quit N` exits 0"; the rest by index line only (about 115 not read).
- code-check-spatial.md: "An ogr2ogr load's column order depends on whether it was the database's first", "FWA `upstream_route_measure` misses the next segment's start"; the rest by index line only (about 120 not read).
- Index, diff and changed files read from file.

## What was checked against data (all hold)

Checked against the committed CSVs under `extras/mainflow_tree/ssn/results/` and `reference/`, and read-only against the local database:

- 229 of 231 pairs agree on flow connection, 54 connected on each side, and the two that differ are SFL's (ESR-SFL, NFL-SFL).
- H correlates at 0.9969 and the median relative difference is 0.74%.
- The four pair groups have 54, 21, 65 and 91 pairs, with medians of 35.4, 11.4, 3.09 and 0.357 km. In the reservoir group the tree is shorter in all 65 pairs. 86.8% of the other pairs are within 1%.
- For the Chilako pairs that are not flow-connected, the reference is 33.4 to 39.6 km longer.
- CNE-NMI is 39.5 km on the tree and 4.3 km in the reference.
- Sites other than SFL are at most 5.6 m apart, and SFL is 6,729 m.
- fits.csv matches every AIC and RMSE, the air-temperature coefficients 0.45 and 0.49, and the differences of 1.5 in AIC and 0.05 °C in RMSE. The ranges run from 1,904 to 182,400 km.
- There are 61 site-years with 51 to 62 days each.
- The subset has 3,169 path edges and 2,286 stubs, and the basin has 209,531 tree segments.
- 701452631 has an upstream measure of 35,446 m, and 355993638 is reattached.
- UNRS has 10,089 segments and FRAN 12,641.
- build.log gives an afv range of 5.84e-08 to 1, at most 3.9e-15 relative, 1 outlet and 5,454 relationships.
- chilako_connector.csv holds 1450 connectors at 37,010 m and 38,088 m, and segments.csv has 233 rows.
- NewGraphEnvironment/fish-passage-22b is public, so the links to it are fine.

A side check on the claim that "SSN2's tail-down model predicts best": it compares SSN2's fixed-parameter LOOCV with a refit LOOCV. I ran the ML covariance with its parameters held fixed (in a scratch script; nothing in the repo was changed). It gives 0.960 on the reference and 0.911 on the tree, against tail-down's 0.895. So the ranking holds, with a smaller margin. Not a finding.

## Findings

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_compare.R:1256-1258 (with extras/mainflow_tree/ssn/README.md:472-480) — The `class` column that `ssn_compare.R` writes to `results/pairs.csv` does not separate the groups the README attributes to `results/pairs.csv`.
  - The README says "The differences come from three places, all in `results/pairs.csv`" and labels SFL's 21 pairs **sites**.
  - In the committed `pairs.csv`, 19 of those 21 pairs are classed `network: distance` and the other 2 `network: connection`. Only one pair in the whole file is `sites`: CNE-CTL, which differs by 1.9 m.
  - Across the file the column reads 225 `network: distance`, 3 `same`, 1 `sites` and 2 `network: connection`. So it also does not separate the Chilako, reservoir and route-measure groups.
  - The cause is that the classifier tests `|diff| <= apart_a + apart_b + 1`, where `apart` is the straight-line distance between the two networks' placements. That bounds the change in H only when both placements are on the same stream. SFL is on a different river (the Endako against the Stellako): its 6.7 km offset changes H by 11 to 14 km, so its pairs fall through to "network".
  - Anyone filtering `pairs.csv` by `class` to reproduce the README table gets a different answer than the README gives.
  - Fix: either class pairs by the README's groups (SFL involved, a Chilako site against a non-Chilako site, across the reservoir) or decide "sites" by `same_segment` / same blue line rather than by straight-line distance. Or reword the README so that it does not say the table is in `pairs.csv`.
  - **Rule:** code-check.md "A proxy is not the property"
