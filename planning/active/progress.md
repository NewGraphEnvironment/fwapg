# Progress — SSNbler run lock and exit handler: an empty pid file reads as free, takeover races, per-checkout lock, signals in the handler (#63)

## Session 2026-12-22

- Plan-mode exploration — phases approved by user
- Created branch `63-ssnbler-run-lock-and-exit-handler-an-emp` off origin/newgraph
- Scaffolded PWF baseline from issue #63 with approved phases
- Next: start Phase 1

## Phases 1 and 2, 2026-12-22

- Completed: `ssnbler_lock_test.sh` (118 cases), the shared `ssnbler_lock.sh`, both scripts and the sweep moved to it.
  Unfixed scripts fail as the issue says (`findings.md`); 118 of 118 pass after the fix on macOS, `/bin/bash` 3.2.
- Plan review folded in (`review-plan.md`): 9 findings, all taken.
- Next: Phase 3 (mutations, Linux, real runs)

## Phases 3 and 4, 2026-12-22

- Completed: 15 mutants on two platforms, each caught (one is specific to bash 3.2); Linux run; real SSNbler and Nechako
  runs; READMEs and headers.
- Next: `/code-check branch`
