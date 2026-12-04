# Enumeration for #62's code-check loop

Round 3 found defects inside round 2's fix, so the loop ends on an enumeration, not a quiet round.

**Mechanism** (named by round 3): two separately produced things that the code relied on agreeing, joined by
position or by "this path always runs" instead of by a key or a check. Rounds 2 and 3 found its instances in
`ssn_build.sh`'s exits: a summary written only on the path through R, and a load feature (HEADER MATCH) whose
version requirement was checked nowhere.

## Every exit of ssn_build.sh, faults injected in a worktree copy at 9affce3 (2026-12-04)

| # | fault | exit | runs.log line | stage |
|---|---|---|---|---|
| 1 | DATABASE_URL unset | 2 | none (as the header says) | - |
| 2 | lock held by a live process | 2 | none (as the header says); the holder's lock left in place | - |
| 3 | server unreachable | 1 | yes | server |
| 4 | server version below the floor (floor raised in the copy) | 1 | yes | server |
| 5 | `ssn_sites.R` fails | 1 | yes | sites |
| 6 | a site check returns false | 1 | yes | sites |
| 7 | a subset check returns false | 1 | yes | subset |
| 8 | subset over `max_lines` | 1 | yes | subset |
| 9 | `ogr2ogr` export fails | 1 | yes | export |
| 10 | R exits before printing a line | 1 | yes, `r_exit=1` | done |
| 11 | none | 0 | yes | done |
| 12 | TERM mid-run | 143 | yes | subset |
| 13 | HUP to the process group mid-run (round 4) | 129 | yes, `exit=129` | subset |
| 14 | INT to the process group while R runs (round 4) | 130 | yes, `r_exit=none` (R stopped) | ssnbler |
| 15 | TERM to the script alone while R runs (round 5) | 143 | yes, `r_exit=0`: R ran to the end and its own status is read from build.log | ssnbler |
| 16 | stdout's reader gone (piped to `head -1`, round 5) | 1 | yes, `exit=1`; the lock released first, PIPE ignored in the handler | sites |

Rows 15 and 16 were tested at 2f9d011 plus round 5's fix (R's status written into build.log by the subshell
around it; `trap '' PIPE` and the lock removed first in the handler), on a stub R step. Rows 13 and 14 were tested at 9affce3 plus round 4's fix (a HUP trap; `r_rc` set only when R returns); in both R
was stopped and the lock released. Two exits are outside what the script can handle, as in
`../ssnbler_check.sh`, and the header says so for the first: `kill -9` of the shell (no line, a lock the next
run takes over), and a filesystem fault before the trap is armed (`cd`, `mkdir`, the pid file).

Every exit the header names, and every stage, was reached; each matches the header.

### Round 6 (2026-12-04), at a98cdc2 and then with round 6's fix

Round 6 measured the table at a98cdc2 under `/bin/bash` 3.2 (the shebang's shell), with stub `psql`,
`ogr2ogr` and `Rscript`:

- Row 14 now logs `r_exit=1`: R catches INT and returns 1, and the subshell records that. This is R's real
  status.
- Row 15 holds.
- Row 16 was false at a98cdc2: no line, exit 1 (`check: unbound variable` in the handler). bash 3.2 keeps the
  text of the failed `echo` and adds it to the start of the handler's next `$( )`.
- New rows, all measured: HUP to the shell alone while R runs gives 129 and `r_exit=0`. TERM or HUP to the
  process group while R runs gives 143 or 129 and `r_exit=none`. R killed with SIGKILL mid-line gives exit 1
  and `r_exit=137`. Stdout gone during R gives exit 1, `stage=ssnbler`, `r_exit=0`, and an SSN that was built.

Round 6's fix added three things to the handler and the trap list, and one to the cleanup:

- a write to `/dev/null` after `trap '' PIPE`, which empties the buffer;
- `trap 'final=141; exit' PIPE`, with 141 named in the header;
- `r_exit` written after a newline, so a last R line that lacks one cannot hide it;
- the earlier run's `sites.csv`, gpkgs, `lsn/` and `nechako.ssn` removed with `build.log`.

All of this was re-run in a worktree under `/bin/bash` with the same stubs:

| # | fault | exit | runs.log line |
|---|---|---|---|
| 11 | none | 0 | `stage=done r_exit=0`, R's fields |
| 4 + stale | server below the floor, with an earlier `nechako.ssn`, `lsn/` and `sites.csv` planted | 1 | `stage=server r_exit=none`; only `runs.log` is left in data/ |
| 11b | R's last line has no newline | 0 | `r_exit=0` |
| 16 | stdout's reader gone (`\| head -1`) | 141 | `exit=141 stage=subset r_exit=none`; lock released |
| 15 | TERM to the script alone while R runs | 143 | `r_exit=0`, R's fields |

The bug was put back to check the test: the a98cdc2 script, with the same row 16, wrote no line, exited 1 and
printed `check: unbound variable`.

### Round 7 (2026-12-04), at 80a022d and then with round 7's fix

Round 7 measured two problems in round 6's fix.

- **141 is not "stdout's reader gone".** A child process that meets the closed reader first gives 1. A closed
  stderr while a check fails gives 141. The header now says that 1 or 141 means a reader went away, and that
  the stage on the log line, not 1 alone, says whether a check failed.
- **This run's own `nechako.ssn`.** `ssn_assemble()` writes it before `ssn_check()` and the distance matrices
  run, so a run that stopped after that point left it in place. The handler now removes it on every run that
  does not exit 0, while the lock is still held.

Re-run in a worktree under `/bin/bash`, with a stub R that writes the `.ssn`:

| fault | exit | runs.log | `nechako.ssn` |
|---|---|---|---|
| none | 0 | `stage=done r_exit=0` | present |
| R writes the `.ssn` and then exits 1 | 1 | `stage=done r_exit=1` | absent |
| TERM to the script alone while R runs (row 15) | 143 | `stage=ssnbler r_exit=0` | absent |
| stdout's reader gone (row 16), after a clean run | 141 | `stage=subset r_exit=none` | absent |

The bug was put back to check the test: the 80a022d script, with R writing the `.ssn` and then exiting 1, left
the `.ssn` in place. My first probe of this was wrong in the other direction, because its stub wrote argument
4 (`lsn/`) where the `.ssn` path is argument 5. It read "absent" on a clean run, and it was fixed before the
table above was measured.

The same exposure in `../ssnbler_check.sh` cannot be reached. Its handler does call `$(workers)`, but its only
builtin write to stdout is its last line (`echo "$summary" || true`), after R has returned. By then `pid` is
gone, so `stop_run` makes no call to `$(workers)`.

## The other places the mechanism reaches (round 3's table, rechecked after its fixes)

Hold by key or by construction: `read_matrix()` (row and column names from one vector), SSN2's distance matrix
dimnames, `table()` against `tapply()` in `ssn_data.R`, every matrix in `ssn_compare.R` indexed by site code,
`pairs.csv`'s `group`/`class` against README.md's table, the Chilako and reservoir site lists against the sites'
watershed codes, `afv_tree` against `afvArea` per edge, `reference_rebuild.sh`'s cut lines (first and last line
asserted at a pinned sha), the `ogr2ogr` exports and the `\copy` (by column name, HEADER MATCH).

`reference_rebuild.R`'s `DATABASE_URL` parse against libpq's: now percent-decodes user and password, tested with
an encoded password; query parameters are not read, and the comment above the connection says so.

## Accepted, not fixed here

The lock's two limits round 5 measured are in the lock block `ssn_build.sh` shares with `../ssnbler_check.sh`,
which predates this branch: an empty pid file (a run between its `mkdir` and its pid write) reads as a dead
holder, and the lock is per checkout, so runs in two worktrees do not exclude each other. The header now says the
lock is per checkout; both limits are filed as their own issue, to fix in both scripts at once.
