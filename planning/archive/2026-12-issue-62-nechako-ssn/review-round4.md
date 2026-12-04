# Code-check round 4 (#62)

## Checklist read

- code-check-infra.md: in full.
- code-check-python.md: in full.
- code-check-shell.md: 9 of 77 headings read in full: "Two bash 3.2 traps under `set -u`", "A `pgrep -f` waiter matches a waiter's command line, so it never exits", "A second `trap … EXIT` replaces the first" (with its bash 3.2 exit-0 paragraph), "`exit` inside a loop condition ends the shell, not the test", "A failed `cd` lets every later command run in the directory you were already in", "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN", "`a && b || c` runs `c` when any step before the `||` fails", "`pipefail` fails `cmd | head -N | grep -q` on SIGPIPE", "Quoting" (start). 68 not read.
- code-check-r.md: 1 of 136 read ("`utils::URLencode()` returns its input unchanged once it holds any `%xx`", for the URLdecode change); 135 not read.
- code-check-spatial.md: none of 101 read this round (no spatial code changed since round 3).
- code-check.md: the prose of all 14 H3s under `## Mechanisms` (tables and evidence skipped); the 25 other headings not read.

## Findings

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:64-66 — No HUP trap, so a hangup is the one exit where the runs.log line and the real exit disagree, and the header's exit list leaves it out. With HUP untrapped, bash runs the EXIT handler, which logs `exit=$final` (1), and then bash re-raises the signal: the real status is 129. Measured on the real script in a worktree copy at 9affce3, its process group sent HUP during the subset stage: `rc=129`, runs.log `exit=1 stage=subset r_exit=none`. A second effect, measured on a copy with the same trap block under `/bin/bash` 3.2.57: a HUP sent to the shell alone makes it exit at once, without waiting for its foreground child. The handler then removes the shared SSNbler lock while the child (R, SSNbler) keeps running, and another SSNbler run can start beside it. With a trap set, bash waits for the child to finish first, as it does for TERM. `../ssnbler_check.sh` shares this lock and already traps HUP (`final=129`), and stops its R before it removes the lock. So round 3's fix landed in one of the two scripts. Fix: `trap 'final=129; exit' HUP`, and name 129 in the header.
  - **Rule:** code-check.md "A fix lands in one of two callers that share a harness"

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:120-121 — `r_rc=0` is set before R runs. So a run interrupted during the ssnbler stage logs `r_exit=0` although R was killed. A signal's trap runs before `|| r_rc=$?` is reached, so the preset value is what gets logged. Measured on a copy with the same structure under `/bin/bash` 3.2.57, INT sent to the process group while the child ran: log `exit=130 stage=child r_exit=0`. The `exit=` field is right. But runs.log is the run record, and its `r_exit` field then says something that did not happen. Fix: leave `r_rc` unset (or `running`) until R returns, e.g. `Rscript ... && r_rc=0 || r_rc=$?`, so the handler's `${r_rc:-none}` reports it.
  - **Rule:** code-check.md "Written data outlives the fix"

## The round-3 mechanism, in the round-3 fix

Mechanism: two separately produced things that the code relies on agreeing. It still reaches the EXIT handler in the two places above.

- The log's `exit=` field and the shell's real status agree only on exits the handler decides. On HUP, bash decides the status by re-raising the signal.
- `r_exit` reads a variable preset to the success value, not one written by R's return.

The version check and the URL decode are clean:

- `[ "$v" -ge 150000 ]` on an empty or non-numeric `v`: the test errors, the `||` branch runs, and the handler exits 1.
- `utils::URLdecode` gives `p%40ss%2Fw%3Ard` → `p@ss/w:rd` and leaves `+` alone, as libpq does.

## The enumeration (review-enumeration.md), tested

Tested against its rows:

- The handler's design holds where bash 3.2 would otherwise exit 0. An unbound variable injected after the trap gives exit 1, a log line and the lock removed (measured, `/bin/bash` 3.2.57).
- INT to the process group gives 130 whether the child dies of SIGINT (`sleep`), catches it and exits 1 (python), or is `Rscript`.
- TERM to the shell alone gives 143, but only after the foreground child finishes. bash defers the trap, so TERM does not stop a running SSNbler step. The lock is held until then, which is correct.
- Row 2: the lock-held exit happens before the trap is armed, so it leaves the holder's lock in place. Confirmed by reading the code.

Exit paths the enumeration misses:

1. HUP: real exit 129, logged `exit=1`; HUP to the shell alone releases the lock while the child runs (finding 1).
2. A signal during the ssnbler stage logs `r_exit=0` (finding 2).
3. KILL of the shell: no log line, and the lock is left behind with a dead pid. The child R is orphaned and keeps running (measured: the child survived its shell's SIGKILL). The next run takes the lock over while that R may still be running. This cannot be trapped, and ssnbler_check.sh has the same property, so it is not reported.
4. A failure before the trap is armed (`cd`, `mkdir -p data`, `mkdir -p ../data/ssnbler`, `echo $$ > "$lock/pid"`): exit 1, no log line. The header says only the two exit-2 cases log nothing. Only a filesystem fault reaches this, so it is not reported.

## Side effects of this review

`ssn_build.sh` was run once in a detached worktree copy and stopped by HUP at the subset stage. It rebuilt `fwapg.mainflow_tree_ssn_sites` (23 rows). `fwapg.mainflow_tree_ssn_edges` still exists afterwards, but the run may have rebuilt it partway, so rebuild both with the real run. The worktree was removed with `git worktree remove --force`, so nothing in the checkout changed.

index, diff and changed files read from file
