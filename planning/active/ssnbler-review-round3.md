# SSNbler node ends fix: review round 3

Subject: branch `fix-vertex-node-ends` at a613ba8 against base 65eaf20 (`R/lines_to_lsn.R`, `tests/testthat/test-node_ends.R`).
Measured 2026-12-17 on sf 1.1.2, GEOS 3.13.0, GDAL 3.8.5, pdist 1.2.1, testthat 3.3.2, in detached worktrees at a613ba8 and 65eaf20. Both worktrees have since been removed.

## Checklist read

- code-check.md: I read the prose of all 14 H3s under `## Mechanisms` and skipped their table rows. Those are: A guard that fails toward pass; A fixture that cannot reach the failure mode; A proxy is not the property; Verification that reads its own output; A guard's scope, escape hatches, and remedies; A fix lands in one of two callers that share a harness; Restore the bug and prove the guard fires; A shared working tree, and what generators leave in it; A wrapper's exit is not the work; Zero-length, empty, and unset are three different things; The probe is broken before the world is; Written data outlives the fix; Serialization loses meaning silently; One fact derived twice. I did not read the other H3s in the file (about 30), as no index line names a tool or shape this diff uses.
- code-check-r.md: I read 9 sections: Tests that silently do not run; testthat counts an uncaught error under `error`, not `failed`; A `skip_if_not()` skips only its own `test_that()` block; Under `R CMD check`, tests run from a temp dir against the INSTALLED package; A `pkg::` call in a test passes `devtools::test()` and fails `R CMD check` if `pkg` is undeclared; `tempfile()` lives in the session tempdir...; `identical()` on two reader results tests the reader, not the file; `identical(-0, 0)` is TRUE in R...; A library call that dispatches on a global option is not a pure function. I did not read the other sections (about 150).
- code-check-spatial.md: I read 8 sections: `sf::st_as_binary()` returns a LIST...; A point on a polygon edge can test outside on arm64...; sf: name validation must account for the geometry column; `sf::st_read()` promotes a mixed POLYGON/MULTIPOLYGON layer...; `st_union()` fails after `st_transform()`...; FWA `upstream_route_measure` misses the next segment's start; `pdist::pdist()` loses centimetres at projected coordinates; A GDAL failure partway through `sf::st_read()`.... I did not read the other sections (about 110).
- code-check-shell.md: I read none of it (about 95 sections). The diff contains no shell.

## The mechanism behind rounds 1 and 2

Both earlier findings came from one assumption: that the evidence the test reads was produced by this call of `lines_to_lsn()`, about the node the test names. The test assumed where its evidence came from and never established it.

- In round 1 the skip read rows of the sampled ends and took them to be the shared node. They were the wrong rows.
- In round 2 the test read `node_errors.gpkg` as this run's verdict. It could have been a stale file left by an earlier run.

Checklist homes for this are code-check.md "A proxy is not the property" and "Verification that reads its own output". The second applies because the oracle (`st_line_sample` ends) is the very routine the fix replaces.

## Every place that assumption reaches, with a verdict for each

1. **Test 1 skip: rows 1 and 4 of `st_coordinates(st_line_sample(lines, c(0, 1)))`.** Holds. I printed the matrix. Rows run line 1 (start, end), then line 2 (start, end), so row 1 is the start of line 1 and row 4 is the end of line 2. Both sides are named `c(X, Y)`, so `identical()` compares like with like.
2. **Test 2 skip: rows 2, 4 and 5.** Holds. These are the end of line 1, the end of line 2 and the start of line 3.
3. **The skip's oracle against the base code's own derivation.** At base, `to_from_coords` came from `sample = c(0, 1)`, while `from_xy` and `to_xy` came from separate `sample = 0` and `sample = 1` calls. The skip reads only the `c(0, 1)` form. Holds: on both fixtures the `c(0, 1)` starts are bitwise identical to the `sample = 0` result and the ends to the `sample = 1` result. The sampled start equals the vertex exactly. The sampled end differs from the vertex by 1.16e-10 m (chain) and 2.33e-10 m (confluence), one ULP.
4. **`expect_null(out$errors)` as a stand-in for "no topology errors".** Holds. `node_errors.gpkg` is written only when `nrow(errors) > 0` (lines 582-588), inside `check_topology`, which the test passes as TRUE. Each call now gets its own `tempfile()` directory, so if the file exists, this run wrote it. At base both tests write the file: chain gives 1 Dangling Node, confluence gives 2 Unsnapped Node. At a613ba8 neither does.
5. **The `nodecat` expectations as a stand-in for "one node".** Holds, but carries less weight than test 1's title suggests.
   - Test 1: base and fix both write exactly `Pseudonode, Outlet, Source`. The split at base shows only in the errors file, not in `nodes.gpkg`. So `expect_setequal` here cannot tell base from fix, and only `expect_null(errors)` turns test 1 red on base. Not a defect: the test still fails on base and passes on the fix.
   - Test 2: base writes `Source, Confluence, Source, Confluence, Outlet`, and `sum(nodecat == "Confluence") == 1` catches that independently of the errors file.
6. **Hand-picked WKT standing in for the real data.** Holds. Printing every parsed x with `%.17g` reproduces text found in the WKT, so the doubles round-trip. The shared ends are character-identical in the source, so they parse bitwise-identical. Direction of flow (chain: line 2 into line 1; confluence: lines 1 and 2 into line 3) and the half-centimetre x (`.865`, a rounding tie at `ndec = 2` for `snap_tolerance = 0.001`) both match their comments. One factual claim is wrong: see Findings.
7. **pdist as the comparator the passing test relies on.** Holds. pdist 1.2.1's C code (`Rpdist`, read from its CRAN source) takes the direct float32 difference `xi - yi` per coordinate, with no BLAS and no norm expansion. Bitwise-identical inputs therefore give exactly 0 on every platform, and the fixed code's pass does not depend on the BLAS.
8. **The R change's output as a stand-in for the old output.**
   - `to_from_coords` keeps the interleaved first-then-last order. `matrix(t(cbind(f, t)), ncol = 2, byrow = TRUE)` yields `(fx1, fy1), (tx1, ty1), ...`. The later consumers index by `c("X", "Y")` (lines 621, 631) and `[, 1:2]`, and both names are set. Holds.
   - `all_nodes_as_single`: base built it from `st_line_sample` with the CRS of `in_edges`, and the new code uses `lst_crs`, which is the same CRS. Its only consumer is a 2-D `st_intersects` (line 521). Holds.
   - `from_xy` and `to_xy`: still unnamed n x 2 numeric matrices, and `drop = FALSE` keeps one row. They are not touched between line 275 and their first use (lines 345-346). Holds.
   - `L1` runs 1..n in feature order: empties are rejected (line 113), and the first feature's type check plus `st_coordinates()` refuse MULTILINESTRING or GEOMETRY. I measured a mixed LINESTRING/MULTILINESTRING input: base stops with `inherits(x, "sfc_LINESTRING") is not TRUE` and the fix stops with `not implemented for objects of class sfc_GEOMETRY`, so no input that base refused now runs. Holds.
9. **Undeclared packages in the test.** Holds. `tools:::.check_packages_used_in_tests()` reports nothing, and `sf` is in Imports. The helper names do not collide with anything in `tests/` or `R/`.

## Findings

- **[severity: fragile, comment only: no test or run fails]** tests/testthat/test-node_ends.R:20: the comment says the second chain line has 52 vertices. It has 49: `tabulate(st_coordinates(lines)[, "L1"])` gives `2 49`, and the WKT has 49 comma-separated coordinate pairs. This is a factual claim about the fixture in a file headed upstream. Write 49, or drop the count.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies"

Apart from that line, the mechanism does not recur anywhere in the diff: each of the places listed above holds as measured.

index, diff and changed files read from file
