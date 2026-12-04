# Code-check round 3 (#62)

## Checklist read

- code-check-infra.md: in full.
- code-check-python.md: in full (there is no Python in the diff).
- code-check.md: the prose of all 14 H3s under `## Mechanisms`, without the table rows or the evidence blocks; "Credentials" under Security. The other 37 headings were not read.
- code-check-shell.md: "`a && b || c` runs `c` when any step before the `||` fails". The other headings were read by their index line only (about 120).
- code-check-r.md: "`as.integer("NaN")` is `0`, and `as.integer(NaN)` is `NA`", "`sprintf("%g", x)` writes `Inf` and `NA` into SQL as bare words". The other headings were read by their index line only (about 190).
- code-check-spatial.md: "A Freshwater Atlas main stem's downstream end lies on the receiving river's centreline", "A relation between FWA watershed codes is not a place", "A coordinate stored as an attribute can disagree with the geometry it describes", "FWA lookup area follows watershed codes", and the sections between them in the file ("FWA `upstream_route_measure` misses the next segment's start", "FWA main flow is not edge type 1000 alone", the `pdist` rule). The other headings were read by their index line only (about 115).

## The mechanism behind rounds 1 and 2

Every earlier finding is a correspondence between two separately produced things. The code relied on it, and nothing checked it, because today's data or today's happy path made the two agree:

- Round 1: the README's grouping of pairs and `ssn_compare.R`'s `class`. The class used a proxy, the straight-line offset, for "placed differently".
- Round 2a: the `runs.log` summary assumed that `build.log` held lines which only an R run that got far enough writes.
- Round 2b: the CSV's column order, which comes from `merge()`, and the table's DDL order.

The general form is a contract that one artifact states (a header, a README, a column order) and another produces, joined by position or by "this path always runs" rather than by a key or a check.

## Where that mechanism reaches in this diff

Each place is checked below.

| place | the two sides | verdict |
|---|---|---|
| `ssn_compare.R` `read_matrix()` labels the columns from the `site` column and ignores the header | the reference CSVs' header against their row order | holds by construction: the reference script sets `rownames` and `colnames` from the same `points$site` (lines 429-430, 440-441, 476-477 and 718-719 at e141e05), and all four committed CSVs agree |
| `ssn_compare.R` labels `dm`'s columns with the row codes | SSN2's `rownames(dm)` against its `colnames(dm)` | holds: they are `identical()` on `data/nechako.ssn` (pids 1-22) |
| `ssn_data.R` `days = table(key)[unique(sort(key))]` beside the `tapply()` columns | the order of `table()`'s groups against `tapply()`'s | holds: indexed by name, and both use `factor(key)`'s levels |
| `ssn_compare.R` matrices, `y_all`, `x_all` and `site_tab` | the order of each against `sites` | keyed: `[sites, sites]` and `match(sites, …)` throughout |
| README table (`group` × `class`) | `results/pairs.csv` | holds: the crosstab is Chilako 54 `network: distance`, SFL 21 `sites`, reservoir 58/7, other 79/12, and `network: connection` 0, as the README says |
| the literal site sets `chilako` and `reservoir` | the sites' watershed codes in the database | holds: CNE, CTL and OFL are under 100.567134.069486; LTL, RSC, WHC and WTL are under .865081, and CNR is Chedakuz (.610692), "above Nechako Reservoir" |
| the subset's 1 cm SQL nodes against SSNbler's own topology | `afv_tree` against `afvArea` | a real cross-check, per edge, at 1e-9 relative |
| `ssn_subset_qa.sql` "the area build's own routing" | its `node` routing against `ssn_subset.sql`'s nodes | not independent: `mainflow_tree_area.sql` (lines 70-73 and 90) uses the identical 1 cm rule, so the two agree by construction except when the tree was rebuilt after the area. The comment "which this file's nodes did not make" overstates this. It causes no failure, so it is not a finding |
| `ssn_build.sh` header: one `runs.log` line per run, exits 0/1/2 | the paths that actually exit | **finding 1** |
| one `DATABASE_URL` read by libpq (psql, ogr2ogr) and by a regex in `reference_rebuild.R` | the two parsers | **finding 2** |
| `HEADER MATCH`, the round-2 fix | the server version | **finding 3** |
| `reference_rebuild.sh` line cuts | the cut lines against the pinned file | holds: the first and last line of each range are asserted, and the SHA is pinned |
| the `ogr2ogr` exports and the `\copy` | column order | keyed by name in both cases (`HEADER MATCH` on the copy) |

## What was checked and held

- `wet`'s placement distances: the maximum is 102.6 m, which supports the comment "within 103 m". CSC's reason is "no candidate on the named stream and none within 100 m", as both READMEs say.
- "`afv_edges` would take hours" on 209,531 lines: `../README.md` measured 3.5 min at 24,732 edges, with time quadratic in edges. That gives about 4 h.
- The last `build.log` and `runs.log` (3.9e-15, 5,455 lines, 5,454 relationships, 1 outlet) match the README.
- The `&&` list on line 800 does not stop the script under `set -e` when `r_rc` is not 0. Probed: the script runs on with `final=1`.

## Findings

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:721-726 (header) against lines 756-777 — The header says a run "appends one line to runs.log" and exits "2 when another SSNbler run holds the lock or DATABASE_URL is unset". The round-2 fix made that true only on the path that reaches R (line 797). Every earlier exit leaves no line in `runs.log`:
  - `qa()`'s `exit 1` on a failed check (lines 761-762), which is the run most worth recording;
  - the `max_lines` refusal (line 777);
  - `ssn_sites.R` failing (line 767), for example when wet is too old or the site count is not 23;
  - any psql or ogr2ogr error under `set -e`.

  Reproduced with the same `qa()` and `set -euo pipefail` in a scratch shell: a `|f` row exits 1, and `runs.log` gets 0 lines.

  The exit codes have the same gap. psql exits 2 when it cannot connect (probed: `conn=2`), so a database that is down leaves the script with the status the header reserves for "another run holds the lock". psql's ON_ERROR_STOP failure under `-f` exits 3, which the header does not list. It is the round-2 defect on its sibling paths.

  Fix: write the summary from an EXIT handler that also removes the lock, with `final` defaulting to 1, and map a psql exit of 2 to 1. Or narrow the header to what it does.
  - **Rule:** code-check.md "A fix lands in one of two callers that share a harness" ; code-check.md "A wrapper's exit is not the work"

- **[severity: fragile]** extras/mainflow_tree/ssn/reference/reference_rebuild.R:226-228 — The comment says it takes `DATABASE_URL` "as every script here takes it". The other scripts hand the URL to libpq (`psql $DATABASE_URL`, `PG:"$DATABASE_URL"`), which decodes it. This regex passes the fields on raw. Probed:
  - `postgresql://u:p%40ss@h:5432/db?sslmode=require` gives the password `p%40ss`, still encoded, and the `sslmode` is dropped;
  - a socket URL (`postgresql:///db?host=/tmp`) and an IPv6 host do not match at all.

  So a percent-encoded password, the form a URL needs for `@`, `/` or `:`, works for `ssn_build.sh` and fails authentication here with an error that names no cause. RPostgres does not expand a URI given as `dbname` (probed: it looks for a database named after the whole URL), so the regex is needed. Decoding the user and password with `utils::URLdecode()` closes the common case.
  - **Rule:** none

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:768-771 — The round-2 fix moved the sites load to `HEADER MATCH`, which needs PostgreSQL 15+. On an older server the option fails only when the `\copy` runs. By then the `DROP TABLE` / `CREATE TABLE` on line 768 has already emptied `fwapg.mainflow_tree_ssn_sites`, and the previous run's `fwapg.mainflow_tree_ssn_edges` is left beside an empty sites table. The cost is limited to these two build tables, which the next run on a 15+ server rebuilds. The rule's remedy is to check `server_version_num` before the first write, which `load.sh` on this branch already does up front.
  - **Rule:** code-check-infra.md "`COPY ... HEADER` skips the first line unread, so a reordered CSV loads into the wrong columns"

Index, diff and changed files read from file.
