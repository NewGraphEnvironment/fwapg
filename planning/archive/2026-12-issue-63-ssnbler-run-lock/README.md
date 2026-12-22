## Outcome

`ssnbler_check.sh` and `ssn/ssn_build.sh` now share one lock for the whole machine (`extras/mainflow_tree/ssnbler_lock.sh`):
a kernel lock on `~/.cache/fwapg/ssnbler.lock`, taken through `perl` and inherited by R and its workers. It replaces a
directory with a pid file in it, which two runs could both take, which a run could take from one that was just starting,
and which each checkout had to itself. With a kernel lock there is no dead lock to take over: the lock goes when its last
holder does. `ssnbler_check.sh` also ignores further signals while its exit handler works, and traps QUIT, as
`ssn_build.sh` did. `extras/mainflow_tree/ssnbler_lock_test.sh` tests both scripts with stand-ins for R and the database.

What was learned: a write to a reader that has gone reaches further than the line that makes it. Bash itself writes to
stderr about a child that was killed, bash 3.2 puts the text of a failed write at the head of the next `$( )` (where
`kill` read a 0 as its own process group), and bash 5.3 can leave a trap without running the exit handler. Six review
rounds found these one at a time until the ways out were listed and walked.

## Measurement

- The old scripts showed every fault in the issue, the two not measured before in `ssnbler_check.sh` included: a signal
  inside its handler, or QUIT, left R running and the lock held.
- 185 cases pass on macOS (bash 3.2 and 5.3) and Linux (bash 5.2). 22 changes to the scripts, each undone alone, each fail
  a case on the platforms they concern (`findings.md`, "Each fix undone alone").
- A signal in the moment between starting R and noting its pid left R running with the lock free in 1 of 250 aimed tries;
  the gap was older than this work and is closed.
- 330 cells of stage, signal, closed output and shell: R gone and the lock free at the end of each (`review-round5.md`).
- A real parallel run (3,190 lines, three workers) gave the same result line as before the change; a second start from
  another copy was refused. A real `ssn_build.sh` run matched the one of 2026-12-04 but for the SSNbler build.
- A wrong turn: ignoring PIPE before each of the script's own `echo`s looked complete and missed bash's own messages. A
  command trap (`trap : PIPE`) near the top covers both, and children keep the default action.

## Evidence

`extras/mainflow_tree/ssnbler_lock_test.sh`; `findings.md`; `review-round*.md` in this directory.

## Owed

- Mark issue 63 done by hand once the pull request is merged, with a comment naming it (a merge into `newgraph` does not do it)

Closed by: the pull request for branch 63-ssnbler-run-lock-and-exit-handler-an-emp
