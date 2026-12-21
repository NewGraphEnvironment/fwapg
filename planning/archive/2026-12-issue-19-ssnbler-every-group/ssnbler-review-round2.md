# SSNbler node ends fix: review round 2

Branch `fix-vertex-node-ends` at 3aeb20f, base 65eaf20 (`R/lines_to_lsn.R`, `tests/testthat/test-node_ends.R`).

## Checklist read

- code-check.md: every H3 under `## Mechanisms` read in prose, table rows skipped (14 of 14): A guard that fails toward pass; A fixture that cannot reach the failure mode; A proxy is not the property; Verification that reads its own output; A guard's scope, escape hatches, and remedies; A fix lands in one of two callers that share a harness; Restore the bug and prove the guard fires; A shared working tree, and what generators leave in it; A wrapper's exit is not the work; Zero-length, empty, and unset are three different things; The probe is broken before the world is; Written data outlives the fix; Serialization loses meaning silently; One fact derived twice. Not read: the 26 H3s under the other sections (none names a tool or shape this diff uses).
- code-check-r.md: read Tests that silently do not run; testthat counts an uncaught error under `error`, not `failed`; A `skip_if_not()` skips only its own `test_that()` block; Under `R CMD check`, tests run from a temp dir against the INSTALLED package; A `pkg::` call in a test passes `devtools::test()` and fails `R CMD check` if `pkg` is undeclared; `identical(-0, 0)` is TRUE in R, and the two still digest differently (6). Not read: 130.
- code-check-spatial.md: read `pdist::pdist()` loses centimetres at projected coordinates; sf: name validation must account for the geometry column; A point on a polygon edge can test outside on arm64 and inside on amd64 (3). Not read: 98.
- code-check-shell.md: read none (the diff has no shell). Not read: 77.

## What was checked for the round 1 fix

`sf::st_coordinates()` of `st_line_sample(sample = c(0, 1))` returns two rows per line, in line order: row 2i-1 is line i's start, row 2i its end.

- Chain: line 1 starts at the shared vertex and line 2 ends there, so rows 1 and 4. The skip compares rows 1 and 4: correct.
- Confluence: lines 1 and 2 end at the shared vertex and line 3 starts there, so rows 2, 4 and 5. The skip requires 2 == 4 and 2 == 5: correct, and it does not fire when two ends agree with each other but not with the third.
- Measured on this machine (worktree at 3aeb20f): every start (`sample = 0`) equals its first vertex bitwise; line 2's end in each case differs from its last vertex (chain y ...71199999948 vs ...71199999936; confluence x ...8650000000 vs ...8650000002). Both skips evaluate FALSE.
- With the base `R/lines_to_lsn.R` restored from 65eaf20 in the worktree: test 1 fails 1, test 2 fails 2, none skipped, no errors. With 3aeb20f: 0 failed, 0 skipped, 0 errors. So each skip fires exactly when the sampled ends of every line at the shared node are identical, which is when the old code cannot split the node.
- `identical()` on `ends[i, 1:2]` compares two vectors both named `X`, `Y`; no name or type mismatch can make it FALSE for equal values.

## Findings

- **[severity: fragile]** tests/testthat/test-node_ends.R:9-17 (`check_lsn()`), with the paths at lines 39 and 50 — the helper reads `node_errors.gpkg` if it exists, but `lines_to_lsn()` writes that file only when it finds errors and never removes one already there (`R/lines_to_lsn.R` around line 583, `if (nrow(errors) > 0)`). The output directories are fixed names under `tempdir()`, which lasts the whole R session. So in one session, a run on the defective code leaves `node_errors.gpkg` behind, and the next run on the fixed code reads that stale file and fails `expect_null(out$errors)`. Measured: base `lines_to_lsn()` then the test's `check_lsn()` with the fix, same session and path: errors file present after the first call, `out$errors` non-NULL after the second, while `nodecat` from the fixed run is correct (Source, Confluence, Source, Outlet). This is the restore-the-bug-then-fix sequence run interactively (`load_all()` twice, `test_file()` twice); a fresh `R CMD check` or a fresh Rscript is unaffected. A false red, not a false green. Removing the directory first (`unlink(lsn_path, recursive = TRUE)` at the top of `check_lsn()`) or using a fresh `tempfile()` per call would close it.
  - **Rule:** code-check.md, "Written data outlives the fix"

No other issues found in the round 1 fix: both skips compare the rows that hold the shared node, and each fires exactly when the old code could not fail.

index, diff and changed files read from file
