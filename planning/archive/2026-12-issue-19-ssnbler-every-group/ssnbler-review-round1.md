# SSNbler review, round 1: fix-vertex-node-ends (3f608a6)

## Checklist read

- code-check-r.md: read 5 ("Tests that silently do not run"; "A `skip_if_not()` skips only its own `test_that()` block"; "Under `R CMD check`, tests run from a temp dir against the INSTALLED package"; "`tempfile()` lives in the session tempdir, so a path printed in an error names a file R is about to delete"; "A `pkg::` call in a test passes `devtools::test()` and fails `R CMD check` if `pkg` is undeclared"). 131 not read.
- code-check-spatial.md: read 4 ("`pdist::pdist()` loses centimetres at projected coordinates"; "A point on a polygon edge can test outside on arm64 and inside on amd64"; "FWA `upstream_route_measure` misses the next segment's start"; "Canonicalize geometry before hashing it"). 97 not read.
- code-check-shell.md: read 0 (the diff has no shell). 77 not read.
- code-check.md: read the prose of all 14 H3s under `## Mechanisms` (table rows skipped). 25 other H3s not read.

## What was run (worktrees under the scratchpad, detached at 3f608a6 and at its parent 65eaf20)

- New test file against the new code: 2 blocks, 5 expectations, 0 failed, 0 skipped.
- Same test file copied into the parent commit's tree (old `st_line_sample()` code), `load_all()` there: block 1 fails 1 of 2, block 2 fails 2 of 3. The test can fail against the old code on this machine (sf 1.1.2, GEOS 3.13.0, arm64 macOS).
- `lines_to_lsn()` old vs new on `inst/streamsdata/MF_streams.gpkg` (163 edges), check_topology = TRUE: serial, `use_parallel = TRUE, no_cores = 2`, an XYZ copy, an XYZM copy with `remove_ZM = TRUE`, and a 2-row subset. `nodexy.csv`, `noderelationships.csv` and `relationships.csv` are byte-identical (`cmp`) old vs new in every case; neither writes `node_errors.gpkg`.
- Intermediate objects on the same data, plain and XYZ: `to_from_coords`, `from_xy`, `to_xy` and `all_nodes_as_single` coordinates are bitwise equal old vs new (0 of 326 rows differ); `from_xy`/`to_xy` have NULL dimnames in both; `all_nodes_as_single` is `sfc_POINT` with an equal CRS and length 326 in both. Only differences: old `to_from_coords` carried an `L1` (and for XYZ a `Z`) column that no consumer reads (all use `[, 1:2]` or `[, c("X", "Y")]`), and for XYZ input old `all_nodes_as_single` was XYZ, new is XY; its one consumer, `st_intersects(points_only, all_nodes_as_single)`, is a 2D GEOS predicate, and the XYZ run's outputs matched.
- Single-row input fails in both old and new with the same `left_join` error (`to_from_coords[first_indices, c("X", "Y")]` drops to a vector at line 621); pre-existing, not introduced.
- A GEOMETRY-typed column (all LINESTRING or mixed with MULTILINESTRING) errors in both old (`st_line_sample`) and new (`st_coordinates`: "not implemented for objects of class sfc_GEOMETRY"); not a regression.
- `from_point`/`to_point` are not used anywhere else in `lines_to_lsn.R`; the names in `R/get_node_info.R` and `R/get_rid_confl.R` are those functions' own formals. `all_nodes` has no other consumer.
- Ordering: `st_coordinates()` rows are contiguous per `L1` in feature order, and empty geometries are refused up front, so `!duplicated(L1)` gives exactly one row per edge in `in_edges` row order (confirmed equal to the old per-edge order above).

## Findings

- **[severity: fragile]** tests/testthat/test-node_ends.R:39-40 — the premise check compares the wrong rows, so the skip can never fire. In `chain_wkt` the shared node is line 1's **start** and line 2's **end**, i.e. rows 1 and 4 of `st_coordinates(st_line_sample(lines, sample = c(0, 1)))`. The skip compares row 2 (line 1's end, the outlet, about 440 m away) with row 4, which are never identical. Measured: rows 2 vs 4 differ by hundreds of metres; rows 1 vs 4 differ by 1.16e-10 in Y, which is the case the skip is meant to detect. On a platform whose interpolation returns the vertex exactly, the block would therefore run and pass against the old code too, without saying it cannot fail, which is the opposite of what its message promises. Fix: `identical(ends[1, 1:2], ends[4, 1:2])`. (The second block has no premise check at all, so on such a platform it too would pass vacuously; it does fail against the old code here.)
  - **Rule:** code-check.md "A fixture that cannot reach the failure mode"

No other issues. The R change itself is behaviour-preserving on every path checked (serial, parallel, XY, XYZ, XYZM with remove_ZM, two rows) apart from the intended bit-level change at interpolated ends.

index, diff and changed files read from file
