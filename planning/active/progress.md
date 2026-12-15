# Progress — Check every watershed group with the fixed SSNbler fork (#19)

## Session 2026-12-14

- Plan-mode exploration — phases approved by user
- Created branch `19-check-every-watershed-group-with-the-fix` off origin/newgraph
- Scaffolded PWF baseline from issue #19 with approved phases
- Next: start Phase 1

## Phase 1, 2026-12-15

- Completed: `ssnbler_check.sh` takes `-` for a whole group, `SSNBLER_EXPORT=0|only`, `SSNBLER_PARALLEL`, `SSNBLER_CORES`, `path=` and `expected=` in `runs.log`, and samples memory on Linux from /proc. Tested on this Mac (tributary basin three ways, LTRE, VICT) and in a Linux container (cap kill, orphaned worker, old script, mutation).
- Plan review returned during the phase; findings and verdicts in `review-plan.md`, folded into `task_plan.md`.
- Next: Phase 2 (outlet SQL fixtures first), and the cloud machine needs issue.
