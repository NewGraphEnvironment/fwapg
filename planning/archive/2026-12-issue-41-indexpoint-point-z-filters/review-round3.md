# Code check of #41, round 3, 2026-12-31

## Checklist read

- `code-check-infra.md`: in full.
- `code-check-python.md`: in full.
- `code-check-r.md`: 2 headings read ("Postgres row order is never fixed unless the query fixes it, ..."; "A CTE used once can re-run for every outer row"), 140 not.
- `code-check-shell.md`: 3 headings read ("psql does not interpolate ...", "`git diff a..b` compares TIPS ...", "On a fork, `main` may track upstream by design ..."), 76 not.
- `code-check-spatial.md`: 7 headings read (the three that start with "FWA", "A point on a polygon edge can test outside on arm64 and inside on amd64", "A relation between FWA watershed codes is not a place", "A Freshwater Atlas main stem's downstream end ...", and the first part of "A name is not a key ..."), 96 not.
- `code-check.md`: the prose of all 14 H3 under Mechanisms (table rows skipped), plus "Documentation Staleness"; 24 not.
- Two gaps in the changed-files dump: `CLAUDE.md` was read as loaded in the session, plus its one changed line from the diff; the new `planning/` files and the two migrations were read in the diff, which holds them whole.

index, diff and changed files read from file, with those gaps

## Clean

No issues found.

## The mechanism, and where it reaches

The earlier findings share one shape: a statement was written from the nearest thing read (a sample's largest value, one test point, the file being edited) and worded for everything it covers. Each place that shape reaches was checked against the whole population, or against a one-change revert.

| statement | where | checked against | result |
|---|---|---|---|
| the measure and the point's m differ by less than 1 cm, except on two segments | docs, the header of `202612310959`, both upstream texts, the research note, `findings.md`, `task_plan.md` | round 2 compared segment ends only. Here also at 25, 50, 75 and 100% of every segment, and at every vertex of two samples (74,239 and 122,920 segments) | holds. Over 1 cm only on 111006060, 831802657 and the 6010 connector; the next largest is 9.3 mm, and 6.1 mm at a vertex |
| "by up to 175m and 82m" | the same places | the new function at 1, 50, 99 and 99.99% of both segments | holds (175.2 and 81.6 m, at the top) |
| 75 segments over 5 mm, three over 1 cm | research note, `findings.md` | all 4,907,441 segments | holds |
| "No other column changes" | first upstream text, header of `202612310959` | dropping `ST_LineMerge` compared on all 4,907,191 segments the function can return | holds. The 2D line is the same on all but 6, which differ only by repeated points |
| the results are the same as before by default | second upstream text, header of `202612311002` | the code: with both options true each condition is true for every row, and the in-BC flag differs only where the old one failed | holds |
| "26 streams", "14,640 rows", "less than 1e-9 m" | upstream texts | the wording | each names its sample |
| what `FWA_IndexPoint` can leave out | the two `pcic_crosswalk` files, the research note | every file that names the function | no statement about the old function is left standing as current |

Two leftovers are not findings. `task_plan.md:46` and `:80` still say "a few mm", as the wording of ticked tasks; line 27 of the same file corrects it. The message of commit 4f4a599 on this branch says it too; the one on `indexpoint-point-z` is corrected.

**Defaults, options and branches no test reaches.** One-change reverts of `202612311002`, each run against `test_FWA_IndexPoint.sql`:

| revert | cases not `t` |
|---|---|
| each of the four `include_` defaults set to `false` | 1 each |
| the two options swapped in the `whse_basemapping` function | 3 |
| `<@ '999'` changed to `= '999'` | 2 |
| the default tolerance set to 10, in either function | `whse_basemapping`: 2 `f` and one line missing; `postgisftw`: two lines missing |
| the default number of features set to 2, in either function | errors, `f` or a blank line |
| the tolerance filter removed; `postgisftw` not passing its tolerance | 3; 2 |
| the 6010 exclusion removed | none |
| the `linear_feature_id` tie order removed | none |

The last two were in the function before this branch, which does not change them, and nothing in the branch says they are tested. With both options `false` in one call, which no case does, the function returned five rows, all with a local code and none disconnected.

## What was run

Read-only queries, or rolled-back transactions through the trial script, one at a time. The four function md5s on the database were unchanged afterwards.

- `test_FWA_IndexPoint.sql` with the four pending migrations: 22 of 22.
- The Sooke River outputs in the README and both docs pages, the outputs quoted in both upstream texts, the z in GeoJSON, and the `ST_Force2D` cast into a 2D column: all match.
- The migrations, tests and docs pages are the same as on `indexpoint-stream-filters`. `README.md` differs there from this branch.
- Upstream issues 86 and 161 say what the second and first texts take from them.
- Added lines were searched for home paths, addresses, hardware sizes, host labels and credentials: nothing found.

Not run: the 2,933-point comparison, the independent query, the timings, the drafted diffs against `schema.sql`, and the `wet` and `link` tests.
