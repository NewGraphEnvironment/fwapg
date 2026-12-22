## Checklist read

- `code-check-infra.md`: in full.
- `code-check-python.md`: in full.
- `code-check-shell.md`: 27 headings read, 50 not. Read: "Reading a file line-by-line drops the last line without a trailing newline"; "Two bash 3.2 traps under `set -u`"; "Quoting"; "A heredoc whose body contains its own delimiter ends early, and the rest runs as shell"; "Paths"; "`mktemp` template needs enough X's, and a failed `mktemp` leaves an empty var"; "BSD vs GNU sed/grep portability (macOS hits this constantly)"; "`&` binds to the whole `&&` list, so assignments never reach the parent"; "A value validated with one numeric grammar and consumed with another"; "`wait` with no argument waits for every background job in the shell"; "`if ! cmd; then rc=$?` captures the negation, not the command"; "A `pgrep -f` waiter matches a waiter's command line, so it never exits"; "`timeout` is GNU coreutils — a portable deadline"; "A verification command can be shadowed by a shell function or alias"; "`pwd` keeps typed case; key on `env pwd -P`"; "A second `trap … EXIT` replaces the first"; "A `local` statement cannot read a variable it is assigning in the same statement"; "Assert capabilities, not versions — a tool upgrade can remove one silently"; "`grep -c` prints the count AND exits 1 when it is zero"; "`exit` inside a loop condition ends the shell, not the test"; "A failed `cd` lets every later command run in the directory you were already in"; "An apostrophe in a comment inside a single-quoted program closes the program"; "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN"; "In a Perl replacement, `$1` followed by a digit is a different group"; "`for x in $(cmd | grep … || true)` hides a failing `cmd`"; "`a && b || c` runs `c` when any step before the `||` fails"; "`pipefail` fails `cmd | head -N | grep -q` on SIGPIPE". The index lines of the other 50 were read.
- `code-check.md`: 16 headings read, 23 not. Read: the prose of the 14 under "Mechanisms" (table rows and evidence blocks skipped), "Documentation Staleness", "An ordered dispatch makes severity ordering load-bearing, and nothing enforces it".
- `code-check-r.md`: 3 headings read, 133 not. Read: "Rscript reads a script as it runs, so never edit a script while a run of it is in flight"; "`system2(stdout = TRUE)` warns on a non-zero exit instead of raising, so a `tryCatch(error =)` around it never fires"; "Forked `parallel::mclapply()` workers segfault in `glm.fit` under macOS Accelerate BLAS".
- `code-check-spatial.md`: 1 heading read, 100 not. Read: "GDAL reserves 3,276 MB per process before reading a cell, and PSOCK workers outlive their master".

index, diff and changed files read from file

## Findings

- **[severity: bug]** extras/mainflow_tree/ssnbler_check.sh:173-174, 106-113 (header 34-36, README.md:295-296) — A signal that lands between starting R and `pid=$!` leaves R running, with no memory cap and the lock free. The trap runs before `pid` is set, so `stop_run` finds no pid and no workers and returns, and `lock_release` then unlocks explicitly although R still holds descriptor 9. The next run starts beside it: two networks in memory, which the lock exists to prevent. The header and README say the script "then stops R and the workers".
  - Unmodified script, `/bin/bash` 3.2, TERM aimed at the moment R starts: 1 of 250 tries exited 143 with R alive.
  - With a 1 s pause put before `pid=$!`: every time, for TERM to the script and INT to its group (R started with `&` ignores INT), on 3.2 and on bash 5.3. R alive, lock free, exit 143 or 130.
  - With the handler falling back to `$!` when `pid` was never set, the same four runs stopped R. The fallback must not apply once `wait` has returned.
  - The window is older than this branch, but the claim and the unlock order are the branch's.
  - **Rule:** code-check-shell.md "A second `trap … EXIT` replaces the first"

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:90 (header 18-22, comment 47-50) — On bash 5.3, when stdout and stderr go to the same reader and it has gone (`./ssn_build.sh 2>&1 | tee log`, tee killed), the EXIT handler never runs: exit 1 and no `runs.log` line. The header says every run past the lock appends one, "from the EXIT handler". The failed `echo` raises PIPE, bash's own "write error" message raises it again inside the trap, and the second `exit` ends the shell.
  - bash 5.3.9 on macOS: 8 of 8 runs exit 1 with no line. Bash 3.2 on macOS and 5.2.21 on Linux: exit 141 with the line. Bash 5.3 on Linux was not run. With stdout alone closed, 5.3 is right too.
  - `trap 'trap "" PIPE; final=141; exit' PIPE` gave 141 and the line on all three.
  - The trap is older than the branch (the version before it also left the lock behind here; now the kernel frees it). The suite's closed-output cases for this script are all refusals, so none reaches line 90.
  - **Rule:** code-check-shell.md "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN" ; code-check.md "A fix lands in one of two callers that share a harness"

- **[severity: fragile]** extras/mainflow_tree/ssnbler_lock.sh:21, extras/mainflow_tree/ssnbler_check.sh:37-38 — `perl` is a third tool that can write to a reader that has gone, and it changes the status to 2, not 5. This is the sentence rounds 1 and 2 changed. When the machine lacks the locale `LANG` names, common in containers and over ssh, `perl` prints a "Setting locale failed" warning, dies of PIPE, and the lock is reported as not taken.
  - Measured with an unknown `LANG`, on bash 3.2, 5.3 and 5.2.21 on Linux: exit 0 when the output is read; exit 2, no line and R never started when the reader has gone. The sweep stops on 2.
  - Either `lock_flock` sets `PERL_BADLANG=0` or `LC_ALL=C` for `perl` (each silences the warning), or the header names it.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies"

- **[severity: fragile]** extras/mainflow_tree/ssnbler_lock.sh:12-14, README.md:302-303, ssn/README.md:11 — The "Not covered" list leaves out a run started with `Rscript ssnbler_check.R` directly, which README.md:283 documents. It builds a network with no lock and no cap, so `ssn_build.sh` does start beside one, though ssn/README.md:11 says it "runs only when no other SSNbler run is going on the machine".
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies"

- **[severity: fragile]** extras/mainflow_tree/ssnbler_check.sh:40-42 — "a failure no line here anticipated ... reads as 5, never as a plausible 0 or 1" stops holding at line 275, where `final` becomes R's status. With `date` failing at line 289, the script exited 0 with no `runs.log` line, on 3.2 and 5.3. The 0 is R's true result; the missing line goes unreported. The branch rewrote this sentence.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies"

- **[severity: fragile]** extras/mainflow_tree/ssnbler_lock_test.sh:9, 134 — Two comments the code does not bear out. The header says two temporary checkouts; line 76 makes three (`a`, `b`, `slow`). `reset` says "no process of the last case left", but it kills only jobs and the stand-ins' pids, and its next sentence says others can live on.
  - **Rule:** code-check.md "Documentation Staleness"

## The mechanism

A claim is written for every case ("the reader has gone", "it stops R", "not covered") after a fix was measured on one. What breaks it each time is an actor the script does not write itself: bash's own messages, a tool's warning, a trap that runs between two commands, a second signal, a command started by hand. The places it reaches are the claims (table 1) and the ways out (table 2). Of the 97 claims, 83 hold and 14 are false; those 14 are the six findings above plus one older sentence (rows 23 and 84).

## Table 1: claims (97)

"Suite" is `ssnbler_lock_test.sh`, unmodified: 131 of 131 on macOS, `/bin/bash` 3.2, 2 min 10 s. "Run" is a run of this round with stand-ins, on 3.2 and 5.3 unless noted. "Read" is the code.

| # | file:line | claim | checked by | verdict |
|---|---|---|---|---|
| 1 | ssnbler_lock.sh:1 | sourced by both scripts | read | holds |
| 2 | ssnbler_lock.sh:2-3 | one at a time; several networks at once crashed a machine | suite; the archive README of issue 2 records it | holds |
| 3 | ssnbler_lock.sh:5-6 | kernel lock on descriptor 9; macOS has no `flock` command | run: none in `/usr/bin` or `/bin` | holds |
| 4 | ssnbler_lock.sh:6-7 | inherited; held until released or the last process is gone | suite (kill -9 cases) | holds |
| 5 | ssnbler_lock.sh:7-9 | after -9 nothing to clean up; a live R keeps the next run out | suite | holds |
| 6 | ssnbler_lock.sh:9 | the pid is for the message only | read | holds |
| 7 | ssnbler_lock.sh:9-10 | never removed; otherwise a second run could lock a new file | read; run: after a removal a second opener got the lock | holds |
| 8 | ssnbler_lock.sh:12 | one file per HOME, whichever checkout | suite | holds |
| 9 | ssnbler_lock.sh:12-14 | the list of what is not covered | read | **false**: a direct `Rscript` run is missing |
| 10 | ssnbler_lock.sh:19 | 0 done, 75 held elsewhere, else an error | run: 0, 75, 9 | holds |
| 11 | ssnbler_lock.sh:28 | to stderr, whether or not it is read | suite; run with stderr closed | holds |
| 12 | ssnbler_lock.sh:33 | take it, or say why and return 1 | read, every return | holds |
| 13 | ssnbler_lock.sh:37 | `>` would empty the holder's line | read; round 2's `9>` change | holds |
| 14 | ssnbler_lock.sh:43-44 | bash 3.2 puts a failed write into the next `$( )` | run: 3.2 yes, 5.3 no | holds |
| 15 | ssnbler_lock.sh:50 | "perl's flock failed (status n)" | suite (127); run (141 from the locale warning) | holds |
| 16 | ssnbler_lock.sh:54-55 | a dead pid can be an earlier run's | suite | holds |
| 17 | ssnbler_lock.sh:62 | "just starting or ending" when there is no pid | read: emptied before the unlock | holds |
| 18 | ssnbler_lock.sh:64 | "already going (pid, script, directory)" | suite | holds |
| 19 | ssnbler_lock.sh:66 | "is gone, but something it started" holds the lock | suite | holds |
| 20 | ssnbler_lock.sh:71 | frees it even where a child has the descriptor | suite | holds |
| 21 | ssnbler_check.sh:4 | one run at a time (older) | suite | holds |
| 22 | ssnbler_check.sh:16-17 | `only`: no lock and no line (older) | suite; read | holds |
| 23 | ssnbler_check.sh:24-25 | "Each run appends one line" (older) | run: none for a refusal or for a failure before R starts | **false**, and was before the branch |
| 24 | ssnbler_check.sh:28-30 | 0 clean, 1 node errors and the like | run | holds |
| 25 | ssnbler_check.sh:30-31 | 2: arguments, a run going, no lock | suite | holds |
| 26 | ssnbler_check.sh:32 | 3 cap or low memory, 4 not sampled | run: 3, 3, 4 | holds |
| 27 | ssnbler_check.sh:33-34 | 5 no result | run: seven ways, all 5 | holds |
| 28 | ssnbler_check.sh:34 | 6 the area step failed | run | holds |
| 29 | ssnbler_check.sh:34-36 | on a signal: status, stops R and workers, frees the lock, no line | suite; run | **false** between lines 173 and 174 |
| 30 | ssnbler_check.sh:36-37 | its own writes to a gone reader do not change the status | suite; run | holds |
| 31 | ssnbler_check.sh:37-38 | a tool that writes to one can die, and the run exits 5 | run | **false** for `perl`: 2 |
| 32 | ssnbler_check.sh:40-42 | an unforeseen failure reads as 5, never 0 or 1 | run | **false** after line 275 |
| 33 | ssnbler_check.sh:45-47 | a failed write does not end the script; the tools keep the default | suite; run | holds |
| 34 | ssnbler_check.sh:89-91 | one at a time; an export alone takes no lock | suite | holds |
| 35 | ssnbler_check.sh:104-105 | TERM, KILL after 10 s; workers can outlive R | suite | holds |
| 36 | ssnbler_check.sh:108-110 | a failed write reaches `kill`; a working write drops it | run: 3.2 yes | holds |
| 37 | ssnbler_check.sh:121-122 | the lock last; without it nothing to stop | suite; read | holds |
| 38 | ssnbler_check.sh:128-129 | a second signal cannot end the handler | suite, all four | holds |
| 39 | ssnbler_check.sh:290 | a closed stdout cannot lose the line (older) | suite | holds |
| 40 | ssn/ssn_build.sh:16-17 | exits 2 and logs nothing in three cases | suite | holds |
| 41 | ssn/ssn_build.sh:18-19 | every other run appends one line, from the handler | run | **false** on bash 5.3 with both outputs closed |
| 42 | ssn/ssn_build.sh:19-21 | 0 built and passed, 1 anything failed | run: one clean, six failures | holds |
| 43 | ssn/ssn_build.sh:21 | 129, 130, 131, 143 | suite | holds |
| 44 | ssn/ssn_build.sh:21-22 | 1 or 141 when the reader has gone | run: 141 on 3.2 and 5.2, 1 on 5.3 | holds |
| 45 | ssn/ssn_build.sh:22-23 | neither says why it stopped (older) | read | holds |
| 46 | ssn/ssn_build.sh:23-24 | a logged run that does not exit 0 removes `nechako.ssn` | run: R fails after writing it | holds |
| 47 | ssn/ssn_build.sh:24-25 | a signal to the script alone waits for the step, lock held | run | holds |
| 48 | ssn/ssn_build.sh:25-30 | the list of what is not covered | suite (kill -9); run | **false**: row 41's case is missing |
| 49 | ssn/ssn_build.sh:39-40 | before the handler, a refusal keeps its status | suite | holds |
| 50 | ssn/ssn_build.sh:47-50 | every exit goes through the handler, and exits with `$final` (older) | run | **false**, as row 41 |
| 51 | ssn/ssn_build.sh:57-58 | no signal or gone reader stops the handler (older) | suite; run | holds once it has started |
| 52 | ssn/ssn_build.sh:61-62 | a failing command does not end the handler | read | holds |
| 53 | ssn/ssn_build.sh:64-65 | a failed write leads the next `$( )` on 3.2 (older) | run | holds |
| 54 | ssn/ssn_build.sh:67-69 | `nechako.ssn` is removed while the lock is held (older) | suite | holds |
| 55 | ssn/ssn_build.sh:82 | one at a time, shared with the check | suite | holds |
| 56 | ssnbler_sweep.sh:19-20 | one at a time (older) | read | holds |
| 57 | ssnbler_sweep.sh:20-21 | 0, 1 and 6 are done, any other is run again (older) | read | holds |
| 58 | ssnbler_sweep.sh:25-27 | stops when another run has the lock; run it again to go on | run: check exits 2, one check started, sweep exits 1 | holds |
| 59 | ssnbler_sweep.sh:206 | what 2 means | read | holds |
| 60 | ssnbler_lock_test.sh:4-5 | tests the lock and the exit handling | read | holds |
| 61 | ssnbler_lock_test.sh:9 | copies in two temporary checkouts | read | **false**: three |
| 62 | ssnbler_lock_test.sh:9-11 | no database, R or SSNbler; never this machine's lock | read; the real lock file kept its time | holds |
| 63 | ssnbler_lock_test.sh:11-13 | takes a few minutes, needs perl, exits 1 on a failure | suite; read | holds |
| 64 | ssnbler_lock_test.sh:24-27 | what the stand-in R does | read | holds |
| 65 | ssnbler_lock_test.sh:35 | R dies on QUIT unless it is ignored | read | holds |
| 66 | ssnbler_lock_test.sh:63 | `rm` is slow on one removal only | read | holds |
| 67 | ssnbler_lock_test.sh:82 | `slow` pauses before the pid write (round 1) | suite: its guard passed | holds |
| 68 | ssnbler_lock_test.sh:99 | until it succeeds, or the time is up | read | holds |
| 69 | ssnbler_lock_test.sh:110 | "none" is no process | read | holds |
| 70 | ssnbler_lock_test.sh:112-114 | own group, default signals, and why | suite | holds |
| 71 | ssnbler_lock_test.sh:129 | the status, or "timeout" after 40 s | read | holds |
| 72 | ssnbler_lock_test.sh:134-135 | no process of the last case left, and no lock | read | **false**: its next sentence says so |
| 73 | ssnbler_lock_test.sh:144-145 | free means the next run gets it | read | holds |
| 74 | ssnbler_lock_test.sh:147 | tested first, as the next line ends R (round 2) | read | holds |
| 75 | ssnbler_lock_test.sh:155-156 | what `unlocked` tests; held some seconds after a -9 | suite | holds |
| 76 | ssnbler_lock_test.sh:161 | refused, and no second R | suite | holds |
| 77 | ssnbler_lock_test.sh:180 | past the lock or refused within 15 s | suite | holds |
| 78 | ssnbler_lock_test.sh:272-273 | the message is about the new holder (round 1) | suite | holds |
| 79 | ssnbler_lock_test.sh:289 | no HOME; a file that cannot be opened | suite | holds |
| 80 | ssnbler_lock_test.sh:325 | a second signal while the handler waits | suite | holds |
| 81 | ssnbler_lock_test.sh:359-360 | the reader has gone a second before; the alarm | read | holds |
| 82 | ssnbler_lock_test.sh:405 | the sweep stops on a signal, goes on after a failure | suite | holds |
| 83 | README.md:285-286 | one at a time on a machine; killed over the cap | suite; run | holds |
| 84 | README.md:290-292 | it appends a line to `runs.log` (older) | run | **false** where row 23 is, and was before the branch |
| 85 | README.md:292-295 | statuses 0 to 6 | run | holds |
| 86 | README.md:295-296 | on a signal it stops R and the workers, no line | run | **false** as row 29 |
| 87 | README.md:298-300 | one file for both scripts and every checkout; needs perl | suite | holds |
| 88 | README.md:300-301 | the run, R and workers hold it; what -9 leaves | suite; real workers rest on findings.md's `lsof` | holds |
| 89 | README.md:301-302 | the file stays | read | holds |
| 90 | README.md:302-303 | what it does not reach | read | **false**: incomplete, as row 9 |
| 91 | README.md:303-304 | what the test covers, in a few minutes | suite | holds |
| 92 | README.md:311 | `only`: no lock, no line (older) | suite | holds |
| 93 | README.md:449 | the sweep checks one at a time (older) | read | holds |
| 94 | README.md:453-455 | names at 0, 1 or 6 are skipped (older) | read | holds |
| 95 | README.md:455-456 | the lock is free between names; the sweep stops; run it again | run (row 58) | holds |
| 96 | README.md:464-465 | 5 with `r_exit` 137 is R killed from outside (older) | suite; round 2 | holds |
| 97 | ssn/README.md:11 | runs only when no other SSNbler run is going | read | **false** for a direct `Rscript` run |

## Table 2: ways out

`ssnbler_check.sh` (25). "None started" means R had not been started.

| # | where | status | R and workers | lock |
|---|---|---|---|---|
| 1 | 55, `cd` fails | 5 (read) | none started | not taken |
| 2 | 58-75, `die 2` (12 of them) | 2 (suite: one) | none started | not taken |
| 3 | 83, `mkdir` fails | 5 (run) | none started | not taken |
| 4 | 87 or 92, `pwd` or the lock file missing | 5 (read) | none started | not taken |
| 5 | 95, refused, or no lock | 2 (suite) | none started | not taken |
| 6 | 95, reader gone and `perl` warns | 2 (run) | none started | not taken |
| 7 | a signal before 130 | 129, 143, 130 to the group; QUIT to the group on bash 5 can give 2 (round 2) | none started | the kernel frees it |
| 8 | 147, export fails | 5 (run) | none started | freed, or not taken with `only` |
| 9 | 143, `rm` fails | 5 (read) | none started | as 8 |
| 10 | 149, no GeoPackage | 5 (run) | none started | freed |
| 11 | 152, no area column | 5 (run) | none started | freed |
| 12 | 156, 157, no count or 0 | 5 (run) | none started | freed, or not taken with `only` |
| 13 | 161, `only` done | 0 (suite) | none started | not taken |
| 14 | 144-155, `ogr2ogr` or `ogrinfo` warns, reader gone | 5 (round 2) | none started | freed, or not taken with `only` |
| 15 | 165-171, md5 or `date` fails | 5 (run) | none started | freed |
| 16 | a signal between 173 and 174 | 129, 130, 131 or 143 (run: 130, 143) | **R is not stopped** | **freed while R runs** |
| 17 | a signal, 174 to 266 | 129, 130, 131, 143 (suite) | stopped | freed after them |
| 18 | a `set -e` failure in the loop | 5 (read) | stopped | freed after them |
| 19 | 260-264, cap or low memory, to 293 | 3 (run) | stopped | freed |
| 20 | 260-264, not sampled, to 293 | 4 (run) | stopped | freed |
| 21 | 293, R ended by itself | 0, 1, 6 or 5 (run) | R has ended, leftover workers stopped (suite) | freed |
| 22 | 282-289, a tool fails after `final` is set | R's status, no line (run: 0) | as 21 | freed |
| 23 | a signal after 291 | the signal's, though the line has R's status (run with a pause: 143, line says 0) | as 21 | freed |
| 24 | 291-292, reader gone or the log unwritable | unchanged (suite) | as 21 | freed |
| 25 | `kill -9` | 137 | they live on | held until they end (suite) |

`ssn/ssn_build.sh` (16). R runs in the foreground here, on the serial path, so it has no workers.

| # | where | status | R | lock |
|---|---|---|---|---|
| 1 | 38, 45, `cd` or `mkdir` fails | 1, no line (run: `mkdir`) | none started | not taken |
| 2 | 42, no `DATABASE_URL` | 2 (suite) | none started | not taken |
| 3 | 83, the lock file missing | 1 (read) | none started | not taken |
| 4 | 84, refused, or no lock (reader gone and `perl` warns: read) | 2 (suite) | none started | not taken |
| 5 | a signal between 84 and 89 | not run | none started | the kernel frees it |
| 6 | 105, 127, `rm` fails | 1 (read) | none running | freed |
| 7 | 109, 114, 117, 123, `psql` fails | 1 (run: 109) | none running | freed |
| 8 | 110, old server | 1 (run) | none started | freed |
| 9 | 113, `ssn_sites.R` fails | 1 (read) | has ended | freed |
| 10 | 99, a check fails, or `psql` in `qa` | 1 (run: a check) | none running | freed |
| 11 | 124, too many lines | 1 (run) | none running | freed |
| 12 | 128, 135, `ogr2ogr` fails | 1 (run) | none running | freed |
| 13 | 96, 98, 110, 124, its own write to a gone reader | 141 with a line; bash 5.3, both outputs closed: **1, no line, the handler does not run** (run: 96) | none running | freed, by the kernel on 5.3 |
| 14 | 148, `cat` dies of a gone reader | 1 (read) | has ended | freed |
| 15 | 151, the end | 0, or 1 when R failed (run) | has ended | freed |
| 16 | a signal after 89, or `kill -9` | 129, 130, 131, 143 (suite; to the script alone: run, 143); 137 | to the group: stopped; to the script alone: waited for; -9: lives on | freed after R; -9: held until R ends |

## Checked, no finding

- After the runs of this round, the machine's real lock file had the same time and size.
- The commit messages and the added lines, searched by kind: home paths, addresses, ports, host names, credentials, machine sizes, issue references to other repositories. Nothing found.
- `findings.md`'s table "Each fix undone alone" has the 15 rows its text states. Round 2 re-ran 13 of them; none was re-run here.
