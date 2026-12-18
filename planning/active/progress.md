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

## Phase 2 and code-check, 2026-12-15

- Completed: `sql/ssnbler_outlets.sql` (held to the Nechako 8, Skeena 1, LTRE 3, KLUM 1, and VICT's 201 equal to SSNbler's), `ssnbler_sweep.sh` export / run / report, the station priority (104 groups), the lists for each machine, the cloud machine needs filed in the repo that builds them.
- The export ran on the database machine: 7.7 min, 253 GeoPackages, 9.8 GB; the groups' outlet classes sum to the tree QA's totals.
- The Mac list started, was stopped after round 1 (its lines would not have carried the md5 the fix keys on), and restarted from a frozen copy of the scripts at f9873e1. Rounds 2-4 changed export and report only.
- `/code-check branch`: 4 rounds, plus the plan review (6 reviewer agents in all). Round 2's and round 4's findings were inside the previous round's fix; the loop ended on enumerations (round-3 and round-4 files). Verdict in `review-verdict.md`.
- Commits: 255005c, df38427, f9873e1, c345709, 19fb646, b90312c.
- Next: the cloud machines' lists (Phase 3), then explain every non-clean run (Phase 4) and write it down (Phase 5).

## Phase 3 and 4 so far, 2026-12-15

- The Mac list (178 groups) and the basin list (300, 600, 800, 500, 700) ran on this Mac. 175 exit 0; 8 exit 1, every one explained in `findings.md`: 6 subsets hit the interpolated-ends defect (reprex case C, commit 64cc5a9; stub on the SSNbler fork), COWN a 0.125 mm FWA end offset, KUMR a 0.95 m mouth segment under the 1 m tolerance. Outlets equal SQL in all 183.
- The draft upstream note waits on the owner's word; nothing posted.
- Left: the Mackenzie, the Fraser and 68 large groups, waiting on a cloud machine (or the larger Mac, the owner's call). Scripts for long runs are frozen in a copy outside the checkout at f9873e1; remove it after the sweep.
- Next: those lists, then Phase 5 (README results, research file, issue body), `report`, a code-check round over the changes since b90312c.

## Phase 4, the SSNbler fix, 2026-12-17

- The interpolated-ends defect is fixed and tested on the SSNbler fork (PR #2, draft, into its `newgraph`); 3 review rounds, clean of inside-a-fix findings (10 reviewer agents for #19 in all). Five of the six affected subsets rerun clean on the fixed build. Details in `findings.md`.
- Decided (owner): fork fix first, then rebuild the results on it, then draft the upstream issue. In the #19 body.
- Commits: 06bc04e, 66433cf, 6d7763a (review rounds); this entry.
- Next: the owner's word on merging SSNbler PR #2; then pin, install on both machines, rerun the six subsets, run the 68 groups and the two big basins on the larger Mac, then Phase 5.

## Phase 4, the last two reruns, 2026-12-18

- The Columbia (300) and the Yukon (800, with its area step) rerun clean on the fixed build: all six affected subsets now give 0 node errors and outlets equal to SQL. SSNbler PR #2's body and the fork stub (SSNbler#1) carry the results; the stub now says the upstream note is its own issue.
- Commits: 57ab8d4.
- Open: whether the 175 clean results from 37ca338 stand on the new pin or get a spot-check (round 1 found old and new outputs byte-identical on `MF_streams`, which argues they stand); decide when pinning, say so in the README.
- Next: the owner's word on merging SSNbler PR #2; then pin `ssnbler_sweep.sh` to the merged commit, install on both Macs, run the 68 groups and the Fraser and the Mackenzie on the larger Mac, then Phase 5.
