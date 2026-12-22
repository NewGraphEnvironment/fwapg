# Findings — SSNbler run lock and exit handler: an empty pid file reads as free, takeover races, per-checkout lock, signals in the handler (#63)

## Issue context

The SSNbler run lock that `extras/mainflow_tree/ssnbler_check.sh` takes, and that `extras/mainflow_tree/ssn/ssn_build.sh` shares (#62), has three limits, measured in #62's code review (rounds 5 and 8). Its exit handling has two more, which #62 fixed in `ssn_build.sh` only.

- **An empty pid file reads as a dead holder.** A run is in that state between its `mkdir` of the lock and its pid write. With a 1 s pause injected there, two runs started together both got past the lock. In the reverse timing (the holder exits between the second run's `mkdir` and its pid write) the second run's `echo $$ > pid` fails before its exit handler is armed. The window is milliseconds.
- **Two runs can both take over a dead holder's lock.** Each one reads the dead pid, removes the lock and recreates it. With a 1 s pause injected before the pid write, both runs completed (round 8). A fix written only for the empty-pid case does not close this one.
- **The lock is per checkout.** It lives under the untracked `extras/mainflow_tree/data/ssnbler/`, so runs in two worktrees do not exclude each other, though the reason for the lock (several large SSNbler networks in memory at once) is machine-wide.
- **The HUP, INT and TERM traps stay armed inside the EXIT handler.** A signal that lands in the handler runs its trap's `exit` there, and bash ends at once: no `runs.log` line, the lock left, and the exit status the handler was entered with, which is 0 after a bare `exit`. Measured in `ssn_build.sh` (round 8), and fixed there by starting the handler with `trap '' PIPE HUP INT TERM`. `ssnbler_check.sh`'s `cleanup` has the same trap shape and was not measured. Its window is wider, because `stop_run` can wait up to 10 s for R and the workers to stop.
- **QUIT is not trapped.** Ctrl-\\ (QUIT) to the process group while R runs kills the shell without running the EXIT handler: no line, and the lock left. Measured in `ssn_build.sh` (round 9), and fixed there with `trap 'final=131; exit' QUIT` and QUIT in the handler's ignore list. `ssnbler_check.sh` traps the same signals and was not measured.

Both scripts carry the same lock block, so a fix belongs in both at once: for example, write the pid to a temporary file and `mv` it into the lock directory (or treat an empty pid file younger than a few seconds as held), make the takeover itself atomic (rename the dead lock away and take it only when the rename succeeds), keep the lock in a path every checkout shares, trap QUIT, and ignore the signals at the top of `ssnbler_check.sh`'s exit trap.

Found while reviewing #62; not blocking it.


## The scripts before the fix (2026-12-22, macOS, `/bin/bash` 3.2)

`ssnbler_lock_test.sh` run against copies of the unfixed scripts. Every fault in the issue shows, the two in
`ssnbler_check.sh` that had not been measured included:

- A signal inside the handler: R lives on, the lock is left, and the exit status is 0 for HUP, INT or TERM after a TERM
  (131 for QUIT).
- QUIT to the group: R lives on (it ignores QUIT, as bash starts background commands that way) and the lock is left.

The run stopped at its time limit after the last line below, in a case that has had a time limit of its own since; the
sweep case failed in the run before (on 131 the sweep went on to its second name).

```
FAIL  nobody holds it: one of five starts gets the lock: got 5, wanted 1
FAIL  nobody holds it: the other four exit 2: got 0, wanted 4
FAIL  after a killed run: one of five starts gets the lock: got 5, wanted 1
FAIL  after a killed run: the other four exit 2: got 0, wanted 4
FAIL  check in checkout b, while check runs in a: no second R: got 2, wanted 1
FAIL  check in checkout b, while check runs in a: exit: got 0, wanted 2
FAIL  check in checkout b, while check runs in a: names the holder
FAIL  build in checkout b, while build runs in a: no second R: got 2, wanted 1
FAIL  build in checkout b, while build runs in a: exit: got 0, wanted 2
FAIL  build in checkout b, while build runs in a: names the holder
FAIL  check killed with -9, its R alive: no second R: got 2, wanted 1
FAIL  check killed with -9, its R alive: the second run's exit: got still running, wanted 2
FAIL  check killed with -9, its R alive: says the run is gone
FAIL  check killed with -9, its R gone: the next run gets the lock
FAIL  build killed with -9, its R alive: no second R: got 2, wanted 1
FAIL  build killed with -9, its R alive: the second run's exit: got still running, wanted 2
FAIL  build killed with -9, its R alive: says the run is gone
FAIL  build killed with -9, its R gone: the next run gets the lock
FAIL  check, R dies and leaves a worker: the worker is stopped
FAIL  check without perl: exit: got 0, wanted 2
FAIL  check without perl: no R: got 1, wanted 0
FAIL  check without perl: says so, not that a run is going
FAIL  build without perl: exit: got 0, wanted 2
FAIL  build without perl: no R: got 1, wanted 0
FAIL  build without perl: says so, not that a run is going
FAIL  check, HOME unset: exit: got 0, wanted 2
FAIL  check, HOME unset: no R: got 1, wanted 0
FAIL  check, HOME unset: says so
FAIL  check, HOME blocked: exit: got 0, wanted 2
FAIL  check, HOME blocked: no R: got 1, wanted 0
FAIL  check, HOME blocked: says so
FAIL  build, HOME unset: exit: got 0, wanted 2
FAIL  build, HOME unset: no R: got 1, wanted 0
FAIL  build, HOME unset: says so
FAIL  build, HOME blocked: exit: got 0, wanted 2
FAIL  build, HOME blocked: no R: got 1, wanted 0
FAIL  build, HOME blocked: says so
FAIL  check, QUIT to its group: R is stopped
FAIL  check, QUIT to its group: the lock is free
FAIL  check, HUP inside the handler: exit: got 0, wanted 143
FAIL  check, HUP inside the handler: R is stopped
FAIL  check, HUP inside the handler: the lock is free
FAIL  check, INT inside the handler: exit: got 0, wanted 143
FAIL  check, INT inside the handler: R is stopped
FAIL  check, INT inside the handler: the lock is free
FAIL  check, QUIT inside the handler: exit: got 131, wanted 143
FAIL  check, QUIT inside the handler: R is stopped
FAIL  check, QUIT inside the handler: the lock is free
FAIL  check, while the handler waits for R to stop: no second R: got 2, wanted 1
FAIL  check, while the handler waits for R to stop: the second run's exit: got still running, wanted 2
FAIL  check, TERM inside the handler: exit: got 0, wanted 143
FAIL  check, TERM inside the handler: R is stopped
FAIL  check, TERM inside the handler: the lock is free
FAIL  build, while the handler removes nechako.ssn: no second R: got 2, wanted 1
FAIL  build, while the handler removes nechako.ssn: the second run's exit: got still running, wanted 2
FAIL  check, output closed, a clean run: exit: got 141, wanted 0
FAIL  check, output closed, SSNBLER_EXPORT=only: exit: got 141, wanted 0
FAIL  check, output closed, a bad argument: exit: got 141, wanted 2
```

## bash 3.2 puts a failed write into the next `$( )`, and `stop_run` hands that to `kill`

Found by the closed-output case while fixing. With PIPE ignored, the last `echo "$summary"` fails when the reader has
gone, bash 3.2 keeps its text, and the handler's `$(workers)` then starts with the whole summary line:
`kill 2026-12-22 ... node errors: 0 outlets: 1 ...`. The `0` is the caller's process group, so the script sent TERM to
itself, the test and the `timeout` above it. `stop_run` now begins with a write that works, which drops the text, as
`ssn_build.sh`'s handler already did. That also covers a full disk, where the "killed" line written to the log just
before `stop_run` could fail the same way.

## Each fix undone alone (2026-12-22)

22 changes to the fixed scripts, the whole test file run on each, on macOS
(`/bin/bash` 3.2) and Linux (bash 5.2, aarch64 container). Unchanged, both give 185 of 185, and so does macOS under
bash 5.3. Each change fails at least one case on both, but for the two rows that name a shell and the one on a
read-only log, which root in the container can write. How many fail varies by a case or two between runs for some of them.

| undone | what fails |
|---|---|
| the lock call (always "taken") | the cases where a second run should be refused |
| the lock per checkout | the pairs in two checkouts, the runs after a `kill -9` or while a handler works, the cases that block the file under `HOME`; five starts in one checkout and the two pairs in one checkout still exclude each other |
| `9>>` opened as `9>` | the refusal does not name the holder |
| the second look at a dead pid | a refusal in the moment before the holder writes its line names the dead run |
| the explicit unlock | a child left behind blocks the next run |
| unlock before `stop_run` | a run started while the handler waits gets in |
| unlock before the `nechako.ssn` removal | the same, for the build |
| the signals ignored in the check's handler | R lives on, the lock is held, exit 0 |
| the check's QUIT trap | macOS: R lives on and holds the lock; Linux: exit 5, not 131 |
| the build's QUIT trap | no `runs.log` line; Linux also exit 1, not 131 |
| `trap : PIPE` in the check | exit 141, and no line when R was killed from outside |
| `trap : PIPE` in the build | a refusal exits 141, not 2 |
| the flush at the head of `stop_run` | macOS only: a finished run kills itself (137); bash 5 does not keep a failed write |
| workers stopped after R has died | the worker lives on |
| the job list as a second source of R's pid | a signal between starting R and noting its pid leaves R running with the lock free |
| `LC_ALL=C` for `perl` | with a locale the machine lacks and the reader gone, exit 2 and R never started |
| PIPE ignored first in the build's signal traps | bash 5.3 only (macOS): both outputs closed, no `runs.log` line, `nechako.ssn` stays |
| `\|\| true` after the check's summary | a `date` that fails after R: no `runs.log` line |
| the `? ?` for a `date` that fails | the name is not in field 3 of the line, where the sweep reads it |
| the old log removed before R | an earlier run's read-only log is read as this run's: exit 1, R never started |
| `\|\| true` after the `sleep` between samples | a `sleep` that fails while R runs: exit 5 and no line |
| 131 in the sweep | the sweep goes on to its second name |

QUIT untrapped differs by shell: bash 3.2 dies without its EXIT handler, bash 5 ignores it and goes on when its child
dies.

## Real runs (2026-12-22, macOS, SSNbler 1c49549)

- `ssnbler_check.sh` with `SSNBLER_EXPORT=0 SSNBLER_AREA=1 SSNBLER_PARALLEL=1 SSNBLER_CORES=3` on `canary_trib` (3,190
  lines): exit 0, and the same lines, node errors, outlets, relationships and area line as the run of 2026-12-19. While it
  ran, `lsof` on the lock file listed the script, R and all three workers. A second start from another copy exited 2,
  naming the first one's pid and directory.
- The same run with R killed by `kill -9` while three workers ran: exit 5, `r_exit=137`, no worker left, lock free.
- `ssn_build.sh` on the local database: exit 0, the same line as 2026-12-04 (5,455 lines, 1 outlet, the same additive
  function values) but for the SSNbler build. A check started beside it exited 2, naming it.

## A reader that has gone, bash's own messages included (review round 1)

Ignoring PIPE only before the script's own `echo`s left out what bash writes itself: with R killed from outside and the
reader gone, "Killed: 9" ended the script with 141 and no `runs.log` line. `ssnbler_check.sh` now has `trap : PIPE` from
its start. A trap that is a command, unlike an ignored signal, is not passed on, so R and the tools keep the default.

## Errors Encountered

| Error | Resolution |
|-------|------------|
| the test run died of TERM with no case failing | the finding above; the case now runs in its own process group |
| refusal messages never printed | `( ... >&2) 2> /dev/null` sends them to `/dev/null` too; stderr saved on descriptor 3 first |
| "after a killed run" got 0 starts, wanted 1 | what the killed script was running (`sleep 3`, `top`) holds the lock until it ends; the case waits for that |
| Linux: "its R gone: the next run gets the lock" failed | the killed script's `sleep 3` still held the lock; the case waits for it |
| Linux: R lived on after QUIT to the build's group | the stand-in R was a bash 5 script, which ignores QUIT; it now dies on it, as R does |
| "HOME unset: says so" failed once in a few runs | a leftover of the case before (its script killed with -9) wrote into the same output file; the outputs are now removed between cases |
