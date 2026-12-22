# Plan review, #63 (2026-12-22)

By a `Plan` agent, against the baseline 70443e1, run beside Phase 1.

Blockers raised: 1
Owner forks: 0

| # | finding | kind | verdict |
|---|---|---|---|
| 1 | The refused second start from the other checkout would run the old script: a false pass, or a real second R | Blocker (Phase 3) | Folded: a copy of the new scripts, and the message is checked |
| 2 | The unlock frees the lock while workers live on, when R died on its own (`stop_run` returned at once with `pid` empty) | Gap | Confirmed by a case that fails on the old scripts ("R dies and leaves a worker"); fixed |
| 3 | No case fails if the unlock comes before `stop_run` or the `nechako.ssn` removal | Acceptance | Folded: a run started while each handler waits is refused |
| 4 | Export-only and `die` also exit 141 when the reader has gone | Gap | Confirmed (got 141, wanted 0 and 2); fixed |
| 5 | After `kill -9` the refusal names a dead pid | Gap | Folded: its own message, and a case |
| 6 | Nothing shows that real R and its workers hold descriptor 9 | Assumption | Folded into the real run (`lsof`) |
| 7 | An untrapped QUIT differs: bash 3.2 dies without the handler, bash 5 ignores it when it goes to the shell alone | Assumption | Folded: the mutation is read per platform |
| 8 | A run in any checkout can now end a sweep between two names | Scope | Folded: said in the sweep header and README. Waiting for the lock is left out |
| 9 | `9>` would empty the holder's line; `$HOME` unset ends the script under `set -u` | Gap | `9>>` and `${HOME:-}` used; both `HOME` cases added |
