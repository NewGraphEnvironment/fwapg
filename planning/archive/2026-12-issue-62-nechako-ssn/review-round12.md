# Code-check round 12 (#62): c24a050's fix, the claim table at round 11's fix, and the exit paths at HEAD

## Checklist read

- `code-check-infra.md`: in full.
- `code-check-python.md`: in full.
- `code-check.md`: the prose of all fourteen H3s under `## Mechanisms`, with table rows and evidence blocks left out. Nothing outside Mechanisms was read (25 headings not read).
- `code-check-shell.md`: by heading. Read: "Two bash 3.2 traps under `set -u`", "A second `trap … EXIT` replaces the first" (its bash 3.2 EXIT-trap exit-0 paragraph included), "A `local` statement cannot read a variable it is assigning in the same statement", "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN", "`a && b || c` runs `c` when any step before the `||` fails", "`pipefail` fails `cmd | head -N | grep -q` on SIGPIPE". The neighbouring sections those reads ran into ("Quoting", "`git worktree prune` …", "`git push --porcelain` …", "In a Perl replacement …", "`for x in $(cmd | grep … || true)` …", "A sed/awk range can run to EOF", "A list read page by page …", "An `ssh` inside a remote command …") were read but do not apply. About 105 other headings not read.
- `code-check-r.md`, `code-check-spatial.md`: index only. c24a050 changes no R, SQL or spatial code.

The diff file's `ssn_build.sh` hunk was checked against HEAD: identical content (only the file mode differs, as a diff of an extracted copy). `ssn_build.sh` was read in full at HEAD, as were `review-round11.md` and `review-enumeration.md`.

Index, diff and changed files read from file.

## How this round tested

A detached worktree at c24a050 (`git worktree add --detach`) in my scratch directory, removed afterwards with `git worktree remove --force`. `git worktree list` now shows only the checkout, `git status` is clean, and no `.lock` exists under the checkout's `data/ssnbler/`. The script ran under `/bin/bash` 3.2.57 with `DATABASE_URL` set to a dummy value and `PATH` set to my own stubs plus `/usr/bin:/bin`. No database was touched.

- `psql`: prints `${STUB_VERSION:-170000}` for the version, 5455 for the count, and one `check|${STUB_CHECK-t}` per `-f`.
- `ogr2ogr`: touches its output.
- `Rscript`: `ssn_sites.R` writes the CSV header. `ssn_build.R` prints `ssnbler:`, `lines:` and `afv:`, creates argument 5 (the `.ssn`) with a file in it, touches a start marker, sleeps `STUB_SLEEP`, prints `result: ok` when `STUB_R` is 0, and exits `STUB_R`.
- `rm`: passes through to `/bin/rm`. On the handler's exact `rm -rf data/nechako.ssn`, with `STUB_RMSLOW` set, it touches a marker and sleeps 3 s first.

A Python launcher started the script in its own session, so a signal went to the script alone or to its group 0.2 s after a marker appeared. It could also close stdout (`>&-`), read one line and close the pipe (`head -1`), or close the pipe at once (`| true`). Three probe variants were written as new files beside the script in the worktree only:

- `v_after.sh`: `touch marker; sleep 2` added after line 55 (the ignore);
- `v_before.sh`: the same, added before line 55, to widen the moment the header puts outside;
- `v_nopipe.sh`: `PIPE` removed from line 55's list, to test what the comment says a PIPE trap would do.

## Findings

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:52-54. **The consequence clause c24a050 rewrote is false for the half it newly covers, the reader that has gone.** It says "a trap's exit, run in here, would end it with no line, the lock held, and the status the handler came in with". Before c24a050 this read "its trap's exit", bound to "a signal". The rewrite attaches it to the PIPE case too.
  - **Measured** with `v_nopipe.sh` (PIPE armed in the handler, everything else as HEAD):

    | fault | HEAD | PIPE not ignored |
    |---|---|---|
    | server below the floor, stdout `\| true` (the handler is the first writer) | 1, `exit=1 stage=server`, lock released | **0**, `exit=1 stage=server`, lock released |
    | `\| head -1` | 141, `exit=141 stage=subset`, lock released | **0**, `exit=141 stage=subset`, lock released |
    | clean run, stdout `\| true` | not run | **0**, `exit=141 stage=sites`, lock released |
    | stdout closed (`>&-`) | 1, line, lock released | 1, line, lock released (EBADF raises no SIGPIPE) |

    A PIPE trap in the handler writes the line and releases the lock. The only damage is the status, which is 0 on a failed run. That fits: the handler's only stdout write is line 74, after the line (73) and the lock (67). Its only other write that can raise SIGPIPE is the stderr fallback on line 73, which runs only when runs.log cannot be written, also after the lock.
  - **So for PIPE, "no line, the lock held" cannot happen**, and the one consequence the clause shares with the signal case is the status. For a signal the clause holds as measured (`v_before.sh` below: no line, lock held, rc 0).
  - **Fix (wording):** for example, "a signal's trap exit, run in here, would end it with no line and the lock held, and a gone reader's after the line; either way with the status the handler came in with (0 after a bare exit), not $final". Row 52-54 of the claim table records only the property ("must not stop the handler"), which holds, so it cannot show this. Its claim cell should carry the consequence clause too.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies" ("Compression runs both ways": a rewording that gained a claim, here a consequence widened from one case to two, is unsupported until checked against each case).

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:26-27, against lines 17-18. **"a second signal before the handler's first command" is narrower than what that moment lets through.** A first signal does the same.
  - The handler starts after any exit, not only a signalled one: a failed check's bare `exit`, `set -e`, or a clean run's last line. A HUP, INT, QUIT or TERM that is the run's *first* signal and lands in that moment also runs `final=N; exit` inside the EXIT trap.
  - **Measured** with `v_before.sh`: a failed site check, no earlier signal, then one TERM to the script in the widened moment gives **rc 0, no line, lock held**. That is the accepted moment itself. Only the word "second" names a subset of it.
  - Lines 17-18 ("Every other run appends one line") therefore stay false for a run that exited on its own and met one signal at that instant. The header's list of exclusions does not cover it as worded.
  - **Fix:** drop "second": "a signal in the moment before the handler's first command". Row 24-28's claim cell and the enumeration's round-11 bullet ("a second signal ends the handler") change with it.
  - **Rule:** code-check.md "A guard that fails toward pass" ("Where the guard sits": a comment worded more narrowly than the code reaches is true of the case it names, so execute it over the population it quantifies over).

No other finding.

## Primary task 1: c24a050 itself

**The reordering is correct under `/bin/bash` 3.2.57.**

- `trap '' PIPE HUP INT QUIT TERM` as the function's first command, before `local`, is valid. `local` is legal anywhere in a function body, and traps are global (not function-scoped without `set -T`), so it reaches the whole shell as before.
- `local summary r` after it declares the two names unset. Under `set -u` neither is read before it is assigned (`r=` on 71, `summary=` on 72).
- `set +e` after the ignore has the same effect it had before. Round 11's table rows were re-run below: every failure path gives `$final` and a line.
- **Measured:** with `v_after.sh` (2 s widened right after the ignore), a failed check plus TERM to the script, QUIT to the script, or INT to the group, each gave **rc 1, `exit=1 stage=sites`, lock released**. The same widening before the ignore (`v_before.sh`) gave rc 0, no line, lock held. So the ignore now protects everything from line 56 on, and the only open moment is the one before line 55, which the header names (finding 2 is about its wording).
- **Children inherit the ignore** (SIG_IGN survives exec), as they did before c24a050, since the ignore already preceded the handler's first external command. A TERM to the group during the handler's `rm` therefore does not stop `rm`.

**Text c24a050 wrote or changed:**

| text | verdict |
|---|---|
| header 26-27, "a second signal before the handler's first command" | narrower than measured (finding 2) |
| header 27-28, "a runs.log that cannot be written (the handler says so on stderr)" | unchanged meaning; holds (round 10/11) |
| header 28, "a nechako.ssn that cannot be removed" | holds as an exclusion (round 11 measured a read-only data/ leaving it) |
| 52, "first, a signal must not stop the handler, nor a reader of stdout that has gone" | holds: line 55 is the first command; every signal and the head/closed rows log a line |
| 53-54, "a trap's exit, run in here, would end it with no line, the lock held, and the status the handler came in with" | holds for a signal, false for a gone reader (finding 1) |
| 57-58 (moved, unchanged) | holds |

## Primary task 2: the claim table at round 11's fix

Every row's line range matches HEAD. So does every line number in an evidence cell: the ignore on 55, `set +e` on 59, the pid write on 91 and traps on 92-97, the check on 116-117 before the DROP on 121, the exclusions on 24-28 with the `.ssn` one on 28, the two-`-f` `$PSQL` on 129, and README lines 7 and 9 (`data/sites.csv`, `data/nechako.ssn`).

| line | verdict | note |
|---|---|---|
| 4-6 | holds | `name=nechako`, `wscode=100.567134`; README.md exists |
| 8 | holds | no positional argument read |
| 10-14 | holds | a clean stub run leaves build.log, edges.gpkg, sites.csv, sites.gpkg, nechako.ssn, runs.log; `lsn/` comes from the real R |
| 16-17 | holds | unset: rc 2, runs.log 27 → 27; live holder: rc 2, 27 → 27, the holder's pid file unchanged |
| 17-18 | holds as worded against lines 24-28, but see finding 2 | every measured path logs a line (task 3); a first signal in the excluded moment does not, and "second" does not exclude it |
| 18-20 | holds | failed check 1, low server 1, R exits 1 → 1, clean 0 |
| 20 | holds | to the group while R runs: HUP 129, INT 130, QUIT 131, TERM 143 |
| 20-21 | holds | `head -1` 141; closed stdout 1; `\| true` with a low server 1 |
| 21-22 | holds | closed stdout and failed check both log `exit=1 stage=sites r_exit=none` |
| 22-23 | holds | R exits 1, every group and handler signal: `.ssn` absent; the unremovable case is outside (line 28) |
| 23-24 | holds | TERM to the script alone during a 2 s R: `r_exit=0` |
| 24-28 | holds as an exclusion list; "second" narrower than the moment (finding 2) | `v_before.sh` gives no line, lock held, rc 0 |
| 32-33 | holds | `../README.md:337` "on the fork, 17-18 GB at 21,700"; findings.md 5,455 lines |
| 42-45 | holds | every measured rc equals its line's `exit=` |
| 49 | holds | failed-check lines have empty R fields |
| 52-54 | **the property holds; the comment's consequence clause is false for PIPE** | finding 1. The claim cell omits that clause, so the table cannot show it |
| 57-58 | holds | round 11's rows; not re-run here |
| 60-61 | holds | not re-run (round 6); head and closed rows log a clean line |
| 63-65 | holds | line 66 runs before 67 |
| 68-70 | holds | TERM to the script alone: `r_exit=0`; to the group: `none` |
| 78-80 | holds | `../ssnbler_check.sh:60,69`: `dir=data/ssnbler`, `lock=$dir/.lock` |
| 99 | holds | `grep -qv '\|t$'` on line 104 |
| 110-111 | holds | line 112; README lines 7 and 9 |
| 114 | holds | 116-117 before 121 |
| 123 | holds | round 2's test; not re-run (needs a server) |
| 127 | holds | line 129 |
| 140-141 | holds | findings.md line 65, "22 sites each snapped onto its own segment" |
| 152-153 | holds | as 68-70 |

**Comment lines the table misses: none by range.** Comment lines at HEAD are 1 (the shebang), 4-28 (7, 9 and 15 bare `#`), 32-33, 42-45, 49, 52-54, 57-58, 60-61, 63-65, 68-70, 78-80, 99, 110-111, 114, 123, 127, 140-141 and 152-153. Every range is a row. The `#` on line 71 is a parameter expansion. Row 52-54's claim cell leaves out the clause in finding 1.

## Primary task 3: exit-path rows at HEAD

| row | at c24a050 |
|---|---|
| clean | 0, `stage=done r_exit=0`, lock released, `.ssn` present |
| failed site check | 1, `stage=sites r_exit=none`, lock released |
| R writes the `.ssn`, exits 1 | 1, `stage=done r_exit=1`, `.ssn` absent |
| TERM / QUIT / HUP / INT to the group while R runs | 143 / 131 / 129 / 130, `r_exit=none`, lock released, `.ssn` absent |
| TERM to the script alone while R runs | 143, `r_exit=0`, `.ssn` absent |
| stdout closed | 1, `stage=sites`, lock released |
| `\| head -1` | 141, `stage=subset`, lock released |
| low server, `\| true` | 1, `stage=server`, lock released |
| R exits 1, then TERM / QUIT / HUP / INT inside the handler's `rm`, each to the script and to the group (8 runs) | 1, `stage=done r_exit=1`, lock released, `.ssn` absent |
| failed check, TERM inside the handler's `rm` | 1, `stage=sites`, lock released |
| `DATABASE_URL` unset; live holder | 2, no line; the holder's lock intact |
| dead holder | taken over (stderr names it); 0, line, lock released |
| a signal in the moment before line 55 (widened) | 0, no line, lock held: the header's exclusion (finding 2 on its wording) |

## Verdict

c24a050's code is correct: with the ignore first, every signal from line 56 on is ignored, and every exit path re-run gives `$final` and a line. The two findings are in its text:

- the reworded comment on 53-54 now claims a PIPE trap would leave no line and the lock held, where it would leave both and only the status wrong (finding 1);
- "a second signal" names a subset of the moment the header puts outside (finding 2).

So the line "No defect inside c24a050; every claim-table row holds." is not written.
