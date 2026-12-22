## Checklist read

- `code-check-infra.md`: in full.
- `code-check-python.md`: in full.
- `code-check-shell.md`: 32 headings read, 45 not. Read: "Two bash 3.2 traps under `set -u`", "Quoting", "Heredoc precedence in pipelines", "A heredoc whose body contains its own delimiter ends early, and the rest runs as shell", "Paths", "Parallel writers sharing one output file interleave mid-record", "`mktemp` template needs enough X's, and a failed `mktemp` leaves an empty var", "BSD vs GNU sed/grep portability (macOS hits this constantly)", "On this Mac `stat` and `date` are GNU, so the same flag letter means something else", "`&` binds to the whole `&&` list, so assignments never reach the parent", "A value validated with one numeric grammar and consumed with another", "`wait` with no argument waits for every background job in the shell", "`if ! cmd; then rc=$?` captures the negation, not the command", "A `pgrep -f` waiter matches a waiter's command line, so it never exits", "`timeout` is GNU coreutils — a portable deadline", "A verification command can be shadowed by a shell function or alias", "`pwd` keeps typed case; key on `env pwd -P`", "psql does not interpolate `:'var'` inside a dollar-quoted string, and `\quit N` exits 0", "A second `trap … EXIT` replaces the first", "A `local` statement cannot read a variable it is assigning in the same statement", "`grep -c` prints the count AND exits 1 when it is zero", "`exit` inside a loop condition ends the shell, not the test", "A failed `cd` lets every later command run in the directory you were already in", "macOS `/bin/bash` 3.2 quote-matches a heredoc inside `$( )`, so an apostrophe in the body is a syntax error", "An apostrophe in a `${VAR:?message}` inside double quotes is an unterminated quote", "An apostrophe in a comment inside a single-quoted program closes the program", "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN", "In a Perl replacement, `$1` followed by a digit is a different group", "`for x in $(cmd | grep … || true)` hides a failing `cmd`", "A sed/awk range can run to EOF", "`a && b || c` runs `c` when any step before the `||` fails", "`pipefail` fails `cmd | head -N | grep -q` on SIGPIPE".
- `code-check.md`: 18 headings read, 21 not. Read: the prose of the 14 under "Mechanisms" (table rows and evidence blocks skipped), "Do not edit files a long test run is reading", "Documentation Staleness", "An ordered dispatch makes severity ordering load-bearing, and nothing enforces it", "An assertion that matches an interpolated value cannot see the claim around it".
- `code-check-r.md`: 0 headings read, 136 not. The branch changes no R.
- `code-check-spatial.md`: 0 headings read, 101 not.

index, diff and changed files read from file

## Findings

Round 4's fix to the build's signal traps holds in every run below. Three fragile points remain, none in the lock or in stopping R.

- **[severity: fragile]** extras/mainflow_tree/ssnbler_check.sh:24-26, extras/mainflow_tree/README.md:290-292 — "Each run that gets as far as R, and is not signalled, appends one line" is still false. Round 4's `|| true` closed the last way out (line 296), but four commands between starting R and its result can still end the script under `set -e` with no line and nothing on stderr: `uname` (188), `sleep 1` (249), `sleep 3` (264) and the `sleep 1` in `stop_run` (123) when it is called at 269.
  - Run on 3.2 and 5.3, each made to fail: `uname` or `sleep 3`, exit 5 and no line; `sleep 1` at 249, exit 5 and no line where the same run otherwise exits 4 with one; `sleep 1` at 123 with an R that ignores TERM, exit 3 and no line where the same run otherwise exits 3 with one. R was stopped and the lock freed each time.
  - The likeliest real case is a `sleep` killed from outside while R runs. PIPE sent to the whole group does it too (exit 5, no line, in all 6 cells below).
  - `|| true` on those four closes the list: every other command from 180 to 298 is an assignment, a function definition, a test or already guarded.
  - Rounds 3 and 4 each changed this passage.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies"

- **[severity: fragile]** extras/mainflow_tree/ssnbler_check.sh:294 — "a tool that fails in here spoils its own field, not the whole line" (round 4) is false for the first `date`. The line then starts at the name, so every field moves two places to the left, and `ssnbler_sweep.sh` takes the name from field 3 (`last_exit`, line 173; the report, line 265).
  - Run on 3.2 and 5.3: exit 0 and a line. The sweep's own `$3 == n` test on that line returns no exit status, where the same line with its date returns 0, so the sweep would run that name again.
  - A failure of `awk` or of the second `date` spoils only its own field (`peak_gb=` empty, `minutes=` negative).
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies" ; code-check.md "Zero-length, empty, and unset are three different things"

- **[severity: fragile]** extras/mainflow_tree/ssnbler_lock_test.sh:35-50 — The stand-in R sometimes survives INT, so the build's two "INT to its group" cases (one of them round 4's) can fail with the scripts correct. The stand-in is a bash loop around `sleep 0.2`; bash without an INT trap goes on when the child it waits for ends normally as INT arrives. The build then waits for it, as its header says, and `finish` gives up at 40 s with "got timeout".
  - The stand-in's loop alone, INT to its group: it survived 3 of 300 under 3.2 and 2 of 300 under 5.3. QUIT and TERM: 0 of 300 each, on both.
  - The build with a stand-in R of the same shape: 1 of 20 INT runs timed out, with R alive. Real R ends on INT, so this is the stand-in, not the script.
  - With `trap 'exit 130' INT` beside the QUIT trap on line 36: 0 of 300 on each shell. Where INT is ignored at start (the check's R), that trap has no effect.
  - The check's INT cases are not affected: the script stops that R itself.
  - **Rule:** none

## Round 4's fixes

- **`stopped()`** (ssn/ssn_build.sh:82-99): holds. After arming, 120 of 120 cells in table 2 have one line whose status is the exit status, with `nechako.ssn` gone, R gone and the lock free. Six more runs each of the five signals to the group while R runs, with stderr alone closed and with both closed, on both shells: 120 of 120 the same. With `tee` in the same group, as when a terminal closes (HUP, INT, QUIT, TERM, 10 runs each, both shells): the build 79 of 80, the other being the stand-in of the third finding; the check 80 of 80, with no line, as its header says.
- **`trap '' PIPE` in `stopped()` undone, whole suite:** 5.3, 169 of 180. The 11 failures are the run past the lock, and HUP, QUIT and TERM with the output closed: exit 0, no line, `nechako.ssn` left. 3.2, 180 of 180. As `findings.md` says.
- **`|| true` after the summary undone, whole suite:** 179 of 180 on each shell; the case that fails is "date fails after R: its log line".
- **Suite, unmodified:** 180 of 180 on `/bin/bash` 3.2 (2 min 55 s) and with every script under bash 5.3.9 (3 min 2 s), run side by side.

## Table 1: claims re-checked (29)

"R4" marks a claim round 4 called false or qualified; the others are those its fixes wrote or changed. "Run" is with stand-ins, on 3.2 and 5.3.

| # | file:line | claim | how checked | verdict |
|---|---|---|---|---|
| 1 (R4) | ssnbler_check.sh:24-26 | each run that reaches R and is not signalled appends one line | run: `date`, `uname`, `sleep` made to fail | **false**: first finding |
| 2 (R4) | README.md:290-292 | once R has run, appends a line | as row 1 | **false**, as row 1 |
| 3 (R4) | ssnbler_check.sh:35-37 | on a signal: its status, R and workers stopped, lock freed, no line unless it already had | run: 24 cells before the line, none; 24 after it, one line of the finished run | holds |
| 4 (R4) | README.md:295-296 | the same | as row 3 | holds |
| 5 (R4) | ssnbler_check.sh:37-38, 48-50 | the script's own writes to a gone reader do not change the status, bash's included | run: exit 0 with stdout or both closed; suite, R killed from outside: 5 | holds; bash 5's exception is now at 40-41 |
| 6 | ssnbler_check.sh:38-40 | a tool that writes to one can die of it, and the run exits 5 | read; round 4 ran it and the code is unchanged | holds |
| 7 | ssnbler_check.sh:40-41 | bash 5 can die before the first line, warning of an unknown `LC_ALL` (141) | run, both closed: 5.3 ended by PIPE, R not started; 3.2, 0. Read, or stdout alone closed: 0 on both | holds |
| 8 (R4) | ssnbler_check.sh:107-110 | `pid` is empty once R has ended, and between starting R and `pid=$!`; the job list has R by then | suite, the four cases before the pid is noted | holds |
| 9 | ssnbler_check.sh:294 | a tool that fails spoils its own field, not the whole line | run; the sweep's test on the line | **false** for the first `date`: second finding |
| 10 | ssnbler_check.sh:295 | the time is in UTC | read | holds |
| 11 (R4) | ssn/ssn_build.sh:18-19 | every other run appends one line, from the handler | run: 120 cells, 120 repeats, `tee` in the group | holds |
| 12 | ssn/ssn_build.sh:21-22 | 129, 130, 131 or 143 on a signal, 1 or 141 when a reader has gone | run. Where both apply: HUP, INT, QUIT keep theirs; TERM with stderr closed gives 141 (143 once in 20 with `tee`) | holds |
| 13 | ssn/ssn_build.sh:23-24 | a run that logs a line and does not exit 0 removes `nechako.ssn` | run: none left in 120 cells | holds |
| 14 (R4) | ssn/ssn_build.sh:25-30 | the list of what is not covered | run: 30 cells before the traps, no line | holds |
| 15 (R4) | ssn/ssn_build.sh:47-50 | once the lock is held every exit goes through the handler, but for those the header puts outside | as row 11 | holds |
| 16 | ssn/ssn_build.sh:82-84 | bash 5.3 writes about a failed write or a step the signal ended, and a PIPE inside the trap ends the shell without the handler | the fix undone: 11 cases fail on 5.3, none on 3.2 | holds |
| 17 (R4) | ssn/README.md:11 | runs only when neither script is already building a network | read: an export alone takes no lock; suite, the four pairs | holds |
| 18 | ssnbler_lock_test.sh:430 | a signal to the group while R runs, once the reader of both outputs has gone | read; suite | holds |
| 19 | ssnbler_lock_test.sh:446-447 | TERM: the report of the ended step raises PIPE, handled before TERM, so 141 | run: 141 with stderr or both closed, 143 with stdout alone closed, both shells | holds |
| 20 | ssnbler_lock_test.sh:458-459 | the check asks `date` for the time three times, the first before R | read: 177, and twice in 296 | holds |
| 21 | findings.md, "Each fix undone alone" | 19 changes | counted: 19 rows | holds |
| 22 | the same | 180 of 180 unchanged | suite on 3.2 and 5.3 | holds; Linux not re-run |
| 23 | the same, the PIPE row for the build's signal traps | bash 5.3 only: no line, `nechako.ssn` stays | the fix undone, both shells | holds |
| 24 | the same, the `\|\| true` row | a `date` that fails after R: no line | the fix undone, both shells | holds |
| 25 | the same | each fails on both platforms but for the two rows that name a shell | read: the flush row and the PIPE row | consistent with the rows; Linux not re-run |
| 26 | progress.md, "Review" | round 4: 4 findings | counted | holds |
| 27 | the same | one was round 3's PIPE fault in the build's other signal traps | read | holds |
| 28 | the same | 180 cases | suite | holds |
| 29 | the same | 19 changes undone on both platforms | read; 2 of the 19 run here | consistent; Linux not re-run |

3 are false (rows 1, 2 and 9; rows 1 and 2 are one claim in two places), 24 hold and 2 were checked by reading only (25, 29). Of the 10 marked R4, 8 now hold.

## Table 2: the traps (330 cells)

11 stages by 5 signals by 3 states of the outputs (read, stdout closed, both closed) by 2 shells; the reader goes just before the signal. A row stands for the 6 cells of one signal at one stage, or as it says. "Group" is a signal to the process group. In all 330 cells R was gone (or never started) and the lock free when the script had exited.

| script, traps in force | stage | HUP, INT, QUIT, TERM | PIPE | log line | as the header says |
|---|---|---|---|---|---|
| check, 47 and 51 | taking the lock, group | ended by HUP, INT, TERM; QUIT: ended on 3.2, 2 on 5.3 (`perl` dies, a refusal) | 2, as `perl` dies | none | the traps for signals are not armed yet; round 3's row 7 |
| check, 137-140 and 51 | R running, group | 129, 130, 131, 143 | 5: R and `sleep` die | none | yes for the four; PIPE is the first finding |
| check, 137-140 and 51 | R running, the script alone | 129, 130, 131, 143 | 0, the run goes on | none; PIPE: one | yes |
| check, 136 | in the handler after TERM, R ignoring TERM, group | 143 | 143 | none | yes |
| check, 137-140 and 51 | R ended, before the line, group | 129, 130, 131, 143 | 0 | none; PIPE: one | yes |
| check, 137-140 and 51 | R ended, after the line, group | 129, 130, 131, 143 | 0 | one, `exit=0` | yes, "unless it already had" |
| build, 41 | taking the lock, group | as the check | 2 | none | yes, before the traps are armed |
| build, 95-99 | `psql` running, group | 129, 130, 131, 143 | 141 | one, the same status | yes |
| build, 95-99 | R running, group | 129, 130, 131; TERM 143, or 141 with both closed | 141 | one, the same status | yes |
| build, 95-99 | R running, the script alone | 129, 130, 131, 143, once R has ended; the lock held until then | 141, the same | one, the same status | yes |
| build, 94 | in the handler after TERM to the group, group | 143, or 141 with both closed (the first TERM's) | the same | one, the same status | yes |

The two shells differ in one row pair only: QUIT before the traps are armed. The build's 120 cells after arming left no `nechako.ssn`. One of the 60 cells taken before the lock (the build, INT, output read, 5.3) first ran on to exit 0, because the pausing stand-in for `perl` was a bash loop, as in the third finding; with a stand-in that is `perl` itself all 60 are as in the table.

Not run in this round: Linux, real R, SSNbler or a database.

## Checked, no finding

- The machine's real lock file had the same time and size after this round's runs as before them.
- The added lines, searched by kind: home paths, addresses, ports, host names, credentials, machine sizes, issue references to other repositories. Nothing found.
