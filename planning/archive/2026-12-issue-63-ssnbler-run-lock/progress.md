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

## Review, 2026-12-22

- Rounds 1 to 3 of `/code-check branch`: 5, 3 and 6 findings, all fixed; round 2 found a defect in a round 1 fix, so
  round 3 enumerated the 97 claims and 41 ways out. 146 cases; 18 changes undone on both platforms.
- The real parallel run was repeated on the scripts as they stood after round 3: same result line, second start refused.
- Round 4, over round 3's fixes: 4 findings, all fixed (one the PIPE fault of round 3 in the build's other signal
  traps). 180 cases; 19 changes undone on both platforms.
- Round 5, over round 4's fixes: 3 findings, all fixed; it also walked 330 cells (stage, signal, output, shell), R gone
  and the lock free in each. 183 cases; 21 changes undone on both platforms.
- Round 6, over round 5's fixes: 1 finding, fixed (older than the branch: a log that cannot be written was read as this
  run's). It walked the 46 commands from R's start to the end of the script. 185 cases; 22 changes undone.
- The real parallel run was repeated on the final scripts: same result line, second start refused.
- Next: archive, PR
