# Code-check round 11 (#62): d67184e's fix, the claim table at round 10's fix, and the exit paths at HEAD

## Checklist read

- `code-check-infra.md`: in full.
- `code-check-python.md`: in full.
- `code-check.md`: the prose of all fourteen H3s under `## Mechanisms`, with table rows and evidence blocks left out. Nothing outside Mechanisms was read (25 headings not read).
- `code-check-shell.md`: by heading. Read: "Two bash 3.2 traps under `set -u`", "A second `trap … EXIT` replaces the first", "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN", "A `local` statement cannot read a variable it is assigning in the same statement", "`a && b || c` runs `c` when any step before the `||` fails", "`pipefail` fails `cmd | head -N | grep -q` on SIGPIPE". About 115 other headings not read.
- `code-check-r.md`, `code-check-spatial.md`: index only. d67184e changes no R, SQL or spatial code.

The diff file's `ssn_build.sh` hunk was checked against HEAD (identical content). The index was read for the sections above. `ssn_build.sh` was read in full at HEAD.

Index, diff and changed files read from file.

## How this round tested

I made a detached worktree at d67184e (`git worktree add --detach`) under my scratch directory, and removed it afterwards (`git worktree remove --force`; `git worktree list` now shows only the checkout). The real `ssn_build.sh` ran under `/bin/bash` 3.2.57, with a dummy `DATABASE_URL` and `PATH` set to my own stubs plus `/usr/bin:/bin`. A Python launcher started it in its own session, so a signal could go to the script alone or to its group. It can also close stdout or stderr, read one line of stdout and then close the pipe (`head -1`), or chmod a directory once R has started.

- `psql`: prints 170000 for the version, one `check|${STUB_CHECK-t}` per `-f`, and 5455 for the count.
- `ogr2ogr`: touches its output.
- `Rscript`: `ssn_sites.R` writes the CSV header. `ssn_build.R` prints `ssnbler:`, `lines:` and `afv:`, creates argument 5 (the `.ssn`) with a file in it, writes its pid, sleeps `STUB_SLEEP`, prints `result: ok` when `STUB_R` is 0, and exits `STUB_R`.
- `rm`: passes through to `/bin/rm`. On the handler's exact `rm -rf ../data/ssnbler/.lock` it can fail. On the handler's exact `rm -rf data/nechako.ssn` it can fail, or touch a marker and sleep 3 s.

No database was touched. The checkout was not edited apart from this file. For two probes I edited my worktree copy and restored it with `git checkout --` before the next probe:

- a `touch marker; sleep 2` added after `set +e`, to widen the start of the handler;
- the same, with `trap ''` moved to the handler's first line.

## Findings

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:51-58, against the claims at lines 17-18, 41-44 and 55-57. **A HUP, INT, QUIT or TERM that lands before line 58 ignores signals still ends the handler, with no line, the lock held, and status 0.** d67184e added a second command to that window.
  - **The window:** the handler's signal ignore is its third command. `local summary r` (line 51) and, since d67184e, `set +e` (line 54) run before it. The signal traps (lines 92-95) are armed throughout. A signal handled after either command runs `final=N; exit` inside the EXIT trap, and bash ends there. This is round 8's finding, cut down to the commands before the ignore rather than closed.
  - **Measured** in my worktree copy, with the window widened by `touch marker; sleep 2` after `set +e`. A failed site check, then TERM to the script when the marker appeared: **rc 0, no line, lock held**. A failed run reports success. That is the same result as round 8's "df3e4ed" row.
  - **Not covered by the header:** lines 24-27 exclude a kill -9, *other* signals, a fault before the traps are armed, and an unwritable runs.log. This window is after the traps are armed, and the signals are the four the script traps. So lines 17-18 (one line), 41-44 ("exits with $final and nothing else") and 55-57 ("nor may a signal") are false here.
  - **How likely:** it needs a signal to arrive within the microseconds of two builtins, so in practice a second signal sent just after the first one. Round 10 put a window of the same size (between the EXIT trap and the signal traps) outside, because the header's "a fault before the traps are armed" covers it. Nothing in the header covers this one.
  - **Fix:** make `trap '' PIPE HUP INT QUIT TERM` the handler's first line, before `local` and `set +e`. Tested in my copy, with the same widening after `set +e`:
    - a failed check with TERM in the window: rc 1, `exit=1 stage=sites`, lock released;
    - TERM to the group while R runs: 143 with a line;
    - a clean run: 0 with a line.

    The time between bash's `exit` and the handler's first command is left open. It cannot be widened or closed from the script, so either the header names "a signal as the handler starts" among what it does not cover, or rows 17-18, 41-44 and 55-57 say so in their evidence.
  - **Rule:** code-check.md "A guard that fails toward pass" ("Where the guard sits": a comment stating a property is an unexecuted claim, so execute it over the population it quantifies over; here a failed run exits 0).

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:65, against the claim at lines 22-23, "Every run that logs a line and does not exit 0 removes nechako.ssn". **When the removal fails, the run logs its line, exits non-zero, and leaves `nechako.ssn` in place.** The `|| true` on line 65 swallows the failure, and the header does not list it among what it does not cover.
  - **Measured at HEAD under `/bin/bash` 3.2.57:**
    | fault | rc | runs.log | lock | `nechako.ssn` |
    |---|---|---|---|---|
    | `data/` made read-only while R runs, R exits 1 (a real `rm: data/nechako.ssn: Permission denied`) | 1 | `exit=1 stage=done r_exit=1` | released | **present** (emptied, since its own directory was still writable) |
    | `data/` made read-only while R runs, TERM to the group | 143 | `exit=143 stage=ssnbler` | released | **present** |
    | the stub `rm` fails on the handler's `rm -rf data/nechako.ssn`, R exits 1 | 1 | `exit=1 stage=done r_exit=1` | released | **present, with its contents** |
  - **Why it matters:** the removal exists so that `ssn_compare.R` cannot read a partial object (lines 62-64). Row 22-23 of the claim table is the only record that it always happens. It is the same class as round 10's finding: a filesystem fault inside the handler, on a path the header does not exclude, about as likely as round 10's read-only lock directory.
  - **This was there before d67184e.** Line 65 has carried `|| true` since round 7 added the removal. d67184e's `set +e` does not change it.
  - **Fix:** the smallest is wording. Add "a nechako.ssn that cannot be removed (rm says so on stderr)" to the header's list of what it does not cover, and qualify row 22-23's evidence to match. The handler could also put the failure in the line, but that is a design change, not a correction.
  - **Rule:** code-check.md "A guard that fails toward pass" ("Which direction it fails": `|| true` hides a real error; "Where the guard sits": execute a stated property over the population it quantifies over).

No other finding.

## Primary task 1: d67184e itself

**`set +e` does what it was added to do, and changes nothing else the handler relies on.** The one ordering effect is the first finding: `set +e` was placed before the signal ignore, so the window before it is now two commands.

- **What `set +e` could have touched:**
  - **`set -u`** stays on. Every variable the handler reads (`final`, `dir`, `name`, `lock`, `wscode`, `stage`, `start`) is assigned before the traps (lines 38, 29-30, 45-47, 80). `r` and `summary` are assigned before they are read, and `logline` gets `$1` on every call.
  - **`pipefail`** stays on. Its only pipeline is `logline`'s `grep | head -1`, inside `[ -f ] && … || true`, so it returns 0 either way, a SIGPIPE to `grep` included.
  - **Each `$( )`** returns what it printed. Errexit never decided their values: `logline` ends in `|| true`, and a failing `date` now leaves an empty field instead of ending the handler.
  - **`exit "$final"`** is explicit, so the handler's status never depended on errexit.
  - **Scope:** the handler always ends in `exit`, so `set +e` cannot reach the body.
- **Measured, failures inside the handler at HEAD:**
  | fault | rc | runs.log | lock |
  |---|---|---|---|
  | clean run; stub `rm` fails on the lock | 0 | `exit=0 stage=done` | held, for the next run to take over |
  | TERM to the group while R runs; stub `rm` fails on the lock | 143 | `exit=143 stage=ssnbler` | held |
  | failed check; stub `rm` fails on the lock; stderr closed | 1 | `exit=1 stage=sites` | held |
  | clean run; `../data/ssnbler` made read-only while R runs (a real `rm: ../data/ssnbler/.lock: Permission denied`) | 0 | `exit=0 stage=done` | held |
  | clean run; `data/runs.log` read-only | 0 | none: bash's `Permission denied`, then `could not append to data/runs.log` on stderr | released |
  | clean run; `data/runs.log` read-only, stderr closed | **0** (round 10 measured 1 here before the fix) | none | released |
  | failed check; `data/runs.log` read-only, stderr closed | 1 | none | released |
  | `\| head -1`; `data/runs.log` read-only, stderr closed | 141 | none | released |

  Each exits `$final`. Before d67184e, round 10 measured status 1 and no line for the first and fourth rows.
- **Other paths where no line is written, beyond what the header lists:**
  - the window in the first finding;
  - an `nechako.ssn` that is not removed. That is a line written with a false claim beside it (second finding), not a missing line.

  The runs.log rows above are the header's new exclusion. I found no other path.
- **The new header text, lines 26-27:** "a runs.log that cannot be written (the handler says so on stderr)" holds as measured. With runs.log read-only, the run logs nothing, and stderr carries bash's `data/runs.log: Permission denied` and then the handler's `could not append to data/runs.log`. With stderr also closed, the handler still writes the message, and no one receives it. That needs two faults at once, and the summary still reaches stdout if stdout is open. I count it as holding.
- **The new comment, lines 52-53:** it holds. Both commands it names fail without ending the handler: the lock rows above, and the stderr-closed rows, where the status is still `$final`.

## Primary task 2: the claim table at round 10's fix

Every row's line range matches HEAD (d67184e). So do the line numbers in the evidence cells:

- `set +e` on 54;
- the traps on 91-96, after the pid write on 90;
- the check on 115-116, before the DROP on 120;
- the exclusions on 24-27;
- README lines 7 and 9, which read `data/sites.csv` and `data/nechako.ssn`.

| line | verdict | note |
|---|---|---|
| 4-6 | holds | `name=nechako`, `wscode=100.567134`; `ssn/README.md` exists |
| 8 | holds | no positional argument is read |
| 10-14 | holds | data/ after a clean stub run: build.log, edges.gpkg, sites.csv, sites.gpkg, nechako.ssn, runs.log. `lsn/` comes from the real R (`ssn_build.R`'s third argument); the stub does not write it |
| 16-17 | holds | unset: rc 2, runs.log 31 → 31 lines. Live holder: rc 2, 31 → 31 lines, the holder's pid file unchanged |
| 17-18 | **false at one edge** | holds on every path measured (above, and task 3) except a signal before line 58 (finding 1) |
| 18-20 | holds | failed check 1, NULL check 1, R exits 1 → 1, clean 0 |
| 20 | holds | to the group while R runs: HUP 129, INT 130, QUIT 131, TERM 143 |
| 20-21 | holds | `\| head -1` 141; closed stdout 1 |
| 21-22 | holds | a closed stdout and a failed check both log `exit=1 stage=sites r_exit=none` |
| 22-23 | **false at one edge** | holds except when the handler's `rm` of the `.ssn` fails (finding 2) |
| 23-24 | holds | TERM to the script alone took 2.3 s against a 2 s stub R, `r_exit=0` |
| 24-27 | holds | stated as outside; the runs.log case measured as above |
| 31-32 | holds | `../README.md:337` "on the fork, 17-18 GB at 21,700"; 5,455 lines |
| 41-44 | **false at one edge** | "exits with $final and nothing else" fails in finding 1's window (rc 0 on a failed check). Errexit no longer breaks it (task 1) |
| 48 | holds | failed-check lines have empty R fields |
| 52-53 | holds | task 1's table |
| 55-57 | **false at one edge** | holds for a signal from line 58 on: all four signals, to the script or the group, during the handler's `rm`. False before line 58 (finding 1) |
| 59-60 | holds | not re-run (round 10 re-ran the minimal repro on 3.2.57); the line exists, and the head and closed-stdout rows log a clean line |
| 62-64 | holds | line 65 runs before line 66 |
| 67-69 | holds | TERM to the script alone: `r_exit=0`. TERM to the group: `none`. TERM to R alone: `r_exit=143` (exit 1, `stage=done`) |
| 77-79 | holds | `../ssnbler_check.sh:69` `lock=$dir/.lock`, the same `data/ssnbler/.lock` |
| 98 | holds | `check\|` gives rc 1, `stage=sites` |
| 109-110 | holds | line 111; README lines 7 and 9 |
| 113 | holds | the check on 115-116 comes before the DROP on 120 |
| 122 | holds | round 2's test; not re-run (needs a server) |
| 126 | holds | one `$PSQL` with two `-f`, line 128 |
| 139-140 | holds | by reading: clamped to 0.01-0.99 |
| 151-152 | holds | as 67-69 |

**Comment lines the table misses: none.** An `awk` over lines starting with `#` gives 1 (the shebang), 4-27, 31-32, 41-44, 48, 52-53, 55-57, 59-60, 62-64, 67-69, 77-79, 98, 109-110, 113, 122, 126, 139-140 and 151-152. Lines 7, 9 and 15 are a bare `#`. The only other `#` in the file is the parameter expansion on line 70. Every comment range is a row.

## Primary task 3: exit-path rows at HEAD

| row | at HEAD |
|---|---|
| `DATABASE_URL` unset | 2, no line |
| live holder | 2, no line, the holder's lock and pid intact |
| dead holder | taken over (stderr names it); 0, line, lock released |
| clean | 0, `stage=done r_exit=0`, lock released, `.ssn` present |
| failed site check | 1, `stage=sites`, lock released |
| R writes the `.ssn`, exits 1 | 1, `stage=done r_exit=1`, `.ssn` absent |
| TERM / QUIT / HUP / INT to the group while R runs | 143 / 131 / 129 / 130, `r_exit=none`, lock released, `.ssn` absent |
| TERM to the script alone while R runs | 143, `r_exit=0`, `.ssn` absent |
| `\| head -1` | 141, `stage=subset`, lock released |
| stdout closed | 1, `stage=sites`, lock released |
| a failing `rm` of the lock (stub, or a read-only `../data/ssnbler`) | `$final`, line, lock held (task 1) |
| TERM, QUIT, HUP, INT inside the handler's `rm`, to the script or the group, after a failed check | 1, `exit=1 stage=sites`, lock released, `.ssn` absent (8 runs) |
| R exits 1, then TERM to the group inside the handler | 1, `stage=done r_exit=1`, lock released |
| a signal before line 58 | finding 1 |
| the `.ssn` cannot be removed | finding 2 |

## Verdict

d67184e's own change is correct: errexit is off in the handler, and every failure inside it measured exits `$final`. The one effect beyond that is ordering. It placed `set +e` ahead of the signal ignore, which widens finding 1's window by one command.

Two rows were already short before this commit, and are now found:

- rows 17-18, 41-44 and 55-57 fail at the start of the handler (finding 1);
- row 22-23 fails when the `.ssn` cannot be removed (finding 2).

So the line "No defect inside d67184e; every claim-table row holds." is not written: not every row holds.
