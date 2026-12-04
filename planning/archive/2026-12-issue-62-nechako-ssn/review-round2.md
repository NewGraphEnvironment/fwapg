# Code-check round 2 (#62)

## Checklist read

- code-check-infra.md: in full.
- code-check-python.md: in full.
- code-check.md: the prose of all 14 H3s under `## Mechanisms`. None of the other 25 headings read.
- code-check-shell.md: "`mktemp` template needs enough X's", "A second `trap … EXIT` replaces the first", "Put cleanup on the EXIT trap, not RETURN", "`pipefail` fails `cmd | head -N | grep -q` on SIGPIPE", "A fetch can fail and still deliver the commit", "psql does not interpolate `:'var'`", "`grep -c` prints the count AND exits 1 when it is zero". 70 not read.
- code-check-r.md: "`sort()` and `order()` collate by `LC_COLLATE`", "`match()` treats NA as a matchable VALUE", "A database driver's value is not a base R type", "Postgres row order is never fixed unless the query fixes it", "`ifelse()` with an all-NA test returns a logical vector", "CSV whitespace". 130 not read.
- code-check-spatial.md: "An ogr2ogr load's column order depends on whether it was the database's first". 100 not read.

Index, diff and changed files read from file.

## What was checked, and held

- **The round-1 fix (06e9745).** `class` and `group` in `results/pairs.csv` were recomputed from
  `results/sites.csv` (`same_segment`) and the pairs' own columns using the fix's logic: they match on all 231
  rows. `ref_H_m` and `ref_flow_connected` match `reference/total_hydrologic_distance.csv` and
  `reference/flow_connected.csv` (both matrices are symmetric). `ssn_compare.R` was rerun on the local
  `data/nechako.ssn` into a scratch directory: `pairs.csv`, `fits.csv` and `sites.csv` come out byte-identical
  to the committed files. The refit and fixed-parameter LOOCV on the reference's H were also reproduced alone
  from the committed CSVs (AIC 82.58, 0.9846, 0.9599).
- **README and research numbers, checked against the committed CSVs:**
  - the table's group counts (54 / 21 / 65 / 91) and class splits, and its medians (35.4 / 11.4 / 3.1, with
    the tree shorter / 0.36 km);
  - flow connection: 229 of 231 pairs agree, 54 connected on each, and the two that differ are SFL's;
  - H correlation 0.997 and median relative difference 0.7% (0.74%);
  - CNE–NMI: 4.3 km against 39.5 km, CNE at 25.2 km and NMI at 21.3 km;
  - the Chilako's non-connected pairs: 33.4 to 39.6 km;
  - 21 sites within 6 m, and SFL on 701115554 against 701123578;
  - every value in the fits table, the 0.45 and 0.49 air effects, "AIC 1.5 lower" and "0.05 °C";
  - 61 site-years over 22 sites;
  - the connector's two edge-type-1450 features at measure 0, 37 and 38 km away;
  - 233 segments.
- **Checked against the local database (read-only):**
  - 3,169 path edges and 2,286 stubs;
  - 209,531 tree segments in the basin;
  - afv_tree from 5.84e-08 to 1;
  - segment 701452631 is on the Nechako with its top at 35,446 m;
  - blue line 355993638 is a side channel (edge types 1450 and 1350);
  - UNRS has 10,089 segments and FRAN 12,641.
- **Shell traps checked and not present:**
  - bash 3.2's armed EXIT trap does not turn an expansion error into exit 0 in either script, because every
    variable is set and `${DATABASE_URL:-}` is guarded;
  - the `mktemp` template has six X's;
  - the reference clone is checked out at its SHA.

## Findings

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:800 — The `summary=` assignment ends with
  `$(grep -o '^ssnbler: .*' "$dir/build.log" | head -1)`. Under `set -euo pipefail`, an assignment's status is
  that of its last command substitution, so when `build.log` holds no `ssnbler:` line the script exits there.
  That happens when R dies before `ssn_build.R` line 611, for example when SSNbler or SSN2 is not installed
  (`packageDescription()` returns NA and `d$RemoteType` errors). The script then appends no line to `runs.log`
  and prints no summary, though its header says each run appends one. Reproduced in a scratch shell: with a
  log lacking that line, the same assignment exits 1 before the next command, and with the line present it
  passes. The exit status is still 1, so nothing passes that should fail, but the failed run leaves no trace
  in `runs.log`. Taking the three values with `|| true`, or reading them into variables beforehand, keeps the
  record.
  - **Rule:** none

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:770 — `\copy fwapg.mainflow_tree_ssn_sites FROM
  '$dir/sites.csv' WITH (FORMAT csv, HEADER)` skips the header line unread. The CSV's column order comes from
  `merge()` in `ssn_sites.R` (lines 107-109): the key first, then x's columns, then y's. It matches the table
  today, but nothing checks that it does. `prior_code`/`name` (both text) and `lon`/`lat` (both double) are
  same-typed neighbours, so a reorder there would load without error. A lon/lat swap would then fail the 150 m
  test in `ssn_sites.sql`. A prior_code/name swap passes every SQL test and surfaces only later, when
  `sites.gpkg` carries names where `ssn_compare.R` matches by `prior_code`. `HEADER MATCH` refuses the
  mismatch at load, and the `newgraph` branch already requires PostgreSQL 15+ for it (`load.sh`).
  - **Rule:** code-check-infra.md "`COPY ... HEADER` skips the first line unread, so a reordered CSV loads into the wrong columns"
