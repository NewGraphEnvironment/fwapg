## Checklist read

- `code-check-infra.md`: in full.
- `code-check-python.md`: in full.
- `code-check-shell.md`: 29 headings read, 48 not. Read: the 27 that round 3's file lists, "macOS `/bin/bash` 3.2 quote-matches a heredoc inside `$( )`, so an apostrophe in the body is a syntax error" and "A sed/awk range can run to EOF". The index lines of the other 48 were read.
- `code-check.md`: 16 headings read, 23 not. Read: the prose of the 14 under "Mechanisms" (table rows and evidence blocks skipped), "Documentation Staleness", "An ordered dispatch makes severity ordering load-bearing, and nothing enforces it".
- `code-check-r.md`: 0 headings read, 136 not; index lines only. The branch changes no R.
- `code-check-spatial.md`: 0 headings read, 101 not; index lines only.

index, diff and changed files read from file

## Findings

- **[severity: bug]** extras/mainflow_tree/ssn/ssn_build.sh:86, 88 (header 18-22 and 25-30, comment 47-50) — On bash 5.3, HUP or QUIT to the group while R runs, with the reader of stderr gone, ends the script without its EXIT handler: status 129 or 131, no `runs.log` line, and a `nechako.ssn` already written stays. Closing the terminal on `./ssn_build.sh 2>&1 | tee log` sends HUP to the group and ends `tee` together. This is the fault round 3 fixed in the PIPE trap, still in the traps beside it: bash reports the killed R on stderr, that raises PIPE while the HUP or QUIT trap runs, and the PIPE trap's `exit` ends the shell.
  - bash 5.3.9 on macOS, both outputs read by a process killed while R ran, then the signal to the group: HUP 6 of 6 and QUIT 6 of 6 with no line; `nechako.ssn` was left in all 10 runs that looked for it. With stderr alone closed from the start: the same, 1 of 1 each.
  - INT gave 130 and TERM 141, both with the line. Bash 3.2 on macOS and 5.2.21 on Linux wrote the line for all four signals.
  - With `trap "" PIPE` first in the HUP, INT, QUIT and TERM traps too, all four signals gave a line and removed `nechako.ssn` on 5.3.
  - Older than the branch. The suite has no case that sends a signal with the output closed, so it passes 146 of 146 on 5.3.
  - **Rule:** code-check.md "A fix lands in one of two callers that share a harness" ; code-check-shell.md "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN"

- **[severity: fragile]** extras/mainflow_tree/ssnbler_check.sh:24-26, extras/mainflow_tree/README.md:290 — Round 3's new sentence, "Each run that gets as far as R, and is not signalled, appends one line", is false in the case round 3 measured. When the last `date` in line 293 fails, `set -e` ends the script with R's status and no line, and the script itself says nothing. Round 3 narrowed the comment at 41-43 to allow the status, and then wrote this sentence without the exception.
  - Re-run on the scripts as they stand, 3.2 and 5.3: exit 0, no `runs.log`, nothing on stdout or stderr.
  - A `runs.log` that cannot be written is a second exception; there the script does say so.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies"

- **[severity: fragile]** extras/mainflow_tree/ssnbler_check.sh:37-38, 46-48 — "What the script itself writes to a reader that has gone does not change the status", and "bash's own messages included", are false on bash 5 when `LC_ALL` names a locale the machine lacks. Bash prints its own `setlocale` warning before the first line of the script, so before `trap : PIPE`, and dies of it. Rounds 1 to 3 each changed this passage; round 3 fixed `perl`'s warning for `LANG`.
  - Both outputs closed, `LC_ALL` unknown: exit 141 and R never started, on 5.3.9 and on 5.2.21 on Linux. A refusal exits 141 there too, not 2 (5.3.9). Bash 3.2 prints no such warning and exits 0 or 2. With the output read, all exit 0.
  - The script cannot prevent it, so this is for the header. The suite's locale case deletes `LC_ALL`, so it does not reach it.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies"

- **[severity: fragile]** extras/mainflow_tree/ssn/README.md:11, extras/mainflow_tree/ssnbler_check.sh:107-108 — Two sentences round 3 wrote are wider than the code; neither has an effect on a run.
  - "runs only when neither it nor `../ssnbler_check.sh` is already running": an export alone (`SSNBLER_EXPORT=only`) takes no lock, and a build started beside one ran to exit 0.
  - "where only the shell's own job list has R": `$!` has it there too. The job list is still the better source, because `$!` keeps R's pid after `wait` and the list does not.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies"

## Round 3's fixes

- **`jobs -p` in `stop_run`: it can name a process that is not this run's R, but only one that has already ended.** Printed from inside the handler:

| moment | bash 3.2 | bash 5.3 |
|---|---|---|
| before R, TERM to the group | empty | empty |
| before R, INT to the group while a foreground command runs | that command, already dead | empty |
| R started, `pid` not yet noted | R, or empty when the signal has already killed R | R |
| R dead, not yet waited for | empty | empty |
| after `wait` and `pid=""`, TERM | empty | empty |
| after `wait` and `pid=""`, INT to the group while a foreground command runs | that command, already dead | empty |
| after a process substitution or a `$( )` | empty | empty |

  `kill` on the dead command fails, the loop ends at once, and the exit status was right each time. Harm would need its pid to be reused within that moment, so this is not a finding. In the window itself no foreground command runs, so the list holds one pid. All four signals to the group there, with an R that dies of TERM and one that ignores it, on both shells (16 runs): R ended each time, killed after 10 s where it had to be.
- **`LC_ALL=C` reaches only `perl`.** The shell and a child started after it kept their own value, set or unset, on 3.2 and 5.3, after the lock and after the unlock.
- **The build's PIPE trap holds** on 3.2, 5.3.9 and 5.2.21 for the script's own writes: 141 with the line, with stdout alone or both outputs closed (5.2.21: both closed only). The signal traps beside it do not (first finding).
- **Each fix undone alone, whole suite:** the job list (3.2) fails the four "R is stopped" cases before the pid is noted; `LC_ALL=C` (3.2) fails the locale case, exit 2; the PIPE trap (5.3) fails the two cases of a run past the lock, exit 1 and no line.
- **Suite, unmodified:** 146 of 146 on macOS `/bin/bash` 3.2 (2 min 31 s), on macOS with every script under bash 5.3.9, and on Linux with bash 5.2.21.

## Table 1: claims re-checked (32)

Rows 1 to 14 are the claims round 3 called false, with round 3's row number. Rows 15 to 32 are the others its fixes wrote or changed. "Run" is with stand-ins, on 3.2 and 5.3 unless noted.

| # | file:line | claim | how checked | verdict |
|---|---|---|---|---|
| 1 (9) | ssnbler_lock.sh:12-14 | the list of what is not covered | read; every script here that calls SSNbler listed: the only other one is `ssnbler_reprex.R`, on a few synthetic lines | holds |
| 2 (23) | ssnbler_check.sh:24-26 | each run that reaches R and is not signalled appends one line | run | **false**: second finding |
| 3 (29) | ssnbler_check.sh:35-37 | on a signal: status, stops R and workers, frees the lock, no line | suite; run, 16 in the window; run with a pause after the log write: 143 or 130, and the line of the finished run is there | holds, but for a signal after the line is written (round 3's way out 23) |
| 4 (31) | ssnbler_check.sh:38-39 | a tool that writes to a gone reader can die, and the run exits 5 | suite; run with an unknown `LANG`, also on 5.2.21: 0 | holds; `perl` no longer writes |
| 5 (32) | ssnbler_check.sh:41-43 | until R's result is in, an unforeseen failure reads as 5 | run: md5 fails, 5 | holds |
| 6 (41) | ssn/ssn_build.sh:18-19 | every other run appends one line, from the handler | run | **false** on 5.3: first finding |
| 7 (48) | ssn/ssn_build.sh:25-30 | the list of what is not covered | run | **false**: row 6's case is missing |
| 8 (50) | ssn/ssn_build.sh:47-50 | every exit goes through the handler | run | **false**, as row 6 |
| 9 (61) | ssnbler_lock_test.sh:9 | copies in temporary checkouts | read | holds |
| 10 (72) | ssnbler_lock_test.sh:138-140 | stops the runs and stand-ins, removes the locks, and the outputs | read | holds |
| 11 (84) | README.md:290-292 | once R has run, appends a line | run | **false**, as row 2 |
| 12 (86) | README.md:295-296 | on a signal it stops R and the workers, no line | as row 3 | as row 3 |
| 13 (90) | README.md:302-303 | what the lock does not reach | read | holds |
| 14 (97) | ssn/README.md:11 | runs only when neither it nor the check is running | run: a build beside an export alone | **false** for an export alone: fourth finding |
| 15 | ssnbler_lock.sh:21-22 | an unknown locale makes `perl` warn, and the warning to a gone reader ends it | suite with the fix undone: exit 2 | holds |
| 16 | ssnbler_check.sh:37-38, 46-48 | the script's own writes do not change the status, bash's included | run, also 5.2.21 | **false** on bash 5 with an unknown `LC_ALL`: third finding |
| 17 | ssnbler_check.sh:105-107 | `pid` is empty once R has ended, and in the window | run | holds |
| 18 | ssnbler_check.sh:107-108 | only the job list has R there | run: `$!` too | **false** as worded: fourth finding |
| 19 | ssn/ssn_build.sh:90-91 | bash 5.3 reports the failed write, and a second PIPE ends the shell | round 3's run; the fix undone, row 28 | holds |
| 20 | ssn/ssn_build.sh:21-22 | 1 or 141 when a reader has gone | run, also 5.2.21: 141 at its own write, 1 when `cat` dies | holds |
| 21 | ssnbler_lock_test.sh:86 | `late` pauses 2 s between starting R and noting its pid | read; its guard passed | holds |
| 22 | ssnbler_lock_test.sh:330 | a signal between starting R and noting its pid | the fix undone: 4 cases fail | holds |
| 23 | ssnbler_lock_test.sh:378-379 | `UNREAD_LANG` sets the script's `LANG` | read; it also deletes `LC_ALL` | holds |
| 24 | findings.md, "Each fix undone alone" | 18 changes | counted: 18 rows | holds |
| 25 | the same | 146 of 146 on macOS 3.2, Linux, and macOS under 5.3 | suite on all three | holds |
| 26 | the same, the job list row | R lives on with the lock free | suite with the fix undone, 3.2: the "R is stopped" cases fail, the "lock is free" cases pass | holds |
| 27 | the same, the `LC_ALL=C` row | exit 2, R never started | suite with the fix undone, 3.2: exit 2 | holds |
| 28 | the same, the PIPE trap row | bash 5.3 only: exit 1 and no line | suite with the fix undone, 5.3: exit 1, wanted 141, and no line | holds |
| 29 | the same | each fails on both platforms but for two rows that name a shell | read; not re-run on Linux | consistent with the rows |
| 30 | progress.md, "Review" | 5, 3 and 6 findings | counted in the three files | holds |
| 31 | the same | 97 claims, 41 ways out, 146 cases, 18 changes | read; suite | holds |
| 32 | the same | the real parallel run was repeated after round 3 | not checked: no R was started here | not checked |

Of the 14, 6 hold outright, 2 hold but for the moment in row 3, and 6 are false. Of the other 18, 14 hold, 2 are false, 1 was read only and 1 was not checked.

## Table 2: ways out re-checked (7)

| # | where | status | R and workers | lock | verdict |
|---|---|---|---|---|---|
| check 6 | 95, reader gone, unknown locale | `LANG`: 0, and 2 when refused, on 3.2 and 5.3. `LC_ALL`: the same on 3.2, 141 on bash 5 | `LANG`: runs, or not started when refused. `LC_ALL` on bash 5: not started | freed, or not taken | fixed for `LANG`; bash 5 with `LC_ALL` is the third finding |
| check 16 | a signal between 177 and 178 | 129, 130, 131, 143 | stopped, TERM then KILL | freed after them | fixed |
| check 17 | a signal, 178 to 270 | 129, 130, 131, 143, with either, both or no output closed | stopped | freed after them | holds |
| check 21 | 297, R ended by itself | 0 or 5 (run, suite); 1 and 6 not re-run | the job list is empty; leftover workers stopped (suite) | freed | holds |
| check 22 | 286-293, a tool fails after `final` is set | R's status, no line (run: 0) | as 21 | freed | unchanged; the status is now documented, the missing line is not (second finding) |
| build 4 | 84, refused, or no lock | 2, also with an unknown `LANG` and the reader gone; `LC_ALL` on bash 5: 141 | not started | not taken | fixed for `LANG` |
| build 13 | 98, 100, 112, 126, its own write to a gone reader | 141 with a line on 3.2, 5.3.9 and 5.2.21 (run: 98) | none running | freed | fixed |

A signal to the build with the reader gone, which round 3's row 16 did not run, is the first finding.

## Checked, no finding

- The machine's real lock file had the same time and size after this round's runs as before them.
- The added lines, searched by kind: home paths, addresses, ports, host names, credentials, machine sizes, issue references to other repositories. Nothing found.
