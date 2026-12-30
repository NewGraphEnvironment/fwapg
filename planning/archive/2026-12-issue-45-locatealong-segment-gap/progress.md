# Progress — `FWA_LocateAlong()` returns no point for a measure at a segment's rounded end (#45)

## Session 2026-12-29

- Explored and drafted the phases; no plan gate in this pane: parked for the coordinator's plan gate
- Created branch `45-fwa-locatealong-returns-no-point-for-a-m` off origin/newgraph
- Scaffolded PWF baseline from issue #45 with the drafted phases
- Parked 2026-12-29, resumed the same day

## Phases 1 to 5, 2026-12-29

- Phase 1: merged upstream's `main` (204 only)
- Phases 2 and 3: the fix on `locatealong-segment-gap`, off upstream's `main`; 12 test lines, 7 red on today's function, all `t` with the fix; six reverts each red; no point lost or moved
- The owner's condition on decision 1, a check of each caller's needs, found positions just below the start of a line that starts above 0; the rule now covers them
- Phase 4: cherry-picked here; `research/fwa_position_codes.md` revised
- Phase 5: `drafts.md` written, posted nowhere
- Next: `/code-check branch`, push both branches, archive, open the PR

## Review, 2026-12-29

- `/code-check branch`, four rounds: nothing found in the function, tests or migration; 12 findings, all in text, all fixed. One was inside an earlier fix, so round 4 was an enumeration (55 items), and its one finding is fixed
- Next: push both branches, archive, open the PR
