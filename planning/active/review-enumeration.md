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
  stderr while a check fails gives 141. The header now says that 1 or 141 means a reader went away. Round 7's
  fix also claimed that the log line's stage tells a failed check from a lost reader. Round 8 measured that
  as false, and the claim was cut (below).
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

### Round 8 (2026-12-04), at df3e4ed and then with round 8's fix

- **The header's "the line's stage does" was false.** A lost reader, a failed site check and a failed
  `ssn_sites.R` give the same line, `exit=1 stage=sites r_exit=none`. This was the second time the sentence
  had been found short of the facts, so it was cut, not reworded. The header now says only "Neither the
  status nor the line says why a run stopped."
- **A signal inside the handler ended it early.** The HUP, INT and TERM traps stayed armed in `on_exit`.
  Their `exit`, run inside the EXIT trap, ends bash at once: no line, the lock held, and the status the
  handler came in with, which is 0 after a bare `exit`. The handler now starts with
  `trap '' PIPE HUP INT TERM`.

Re-run in a worktree under `/bin/bash`. The stub `rm` sleeps only on the handler's `rm -rf data/nechako.ssn`
and touches a marker as it starts. TERM is sent when the marker appears.

| fault | script | rc | line | lock | `nechako.ssn` |
|---|---|---|---|---|---|
| failed site check, TERM in the handler | df3e4ed | 0 | none | held | absent |
| failed site check, TERM in the handler | fixed | 1 | `exit=1 stage=sites` | released | absent |
| R writes the `.ssn` then exits 1, TERM in the handler | df3e4ed | 1 | none | held | absent |
| R writes the `.ssn` then exits 1, TERM in the handler | fixed | 1 | `exit=1 stage=done r_exit=1` | released | absent |
| none | fixed | 0 | `exit=0 stage=done` | released | present |

The first two probes of this were wrong and were thrown away. A `psql` stub edit had not applied, and a slow
`rm` that slept on every call let the TERM land in the body. Then a stub that round 8 had rewritten read
`STUB_R`, not `RFAIL`. Each one showed itself as a case that did not fail where it should have.

Round 9 found round 8's claim table short (below), so it is replaced by the table after the round 9 section.

### Round 9 (2026-12-04), at 360cafa and then with round 9's fix

Round 9 found no defect in 360cafa's code: TERM, HUP or INT inside the handler, sent to the script or to the
group, all logged a line and released the lock. It found that the claim table did not hold:

- **Line 55's "From here every exit goes through the handler" was false.** `start=$(date +%s)` ran between the
  lock and the traps. A failing `date` or a TERM in that gap left no line and the lock held.
- **"137 when R was killed" (added in 360cafa) held only for SIGKILL.** A TERM to R logs `r_exit=143`.
- **QUIT skipped the handler** (pre-existing, round 4's HUP one signal over). QUIT to the group while R runs
  left no line and the lock held.
- **The table missed comment lines 4-6 and 8.**

Instead of rewording, round 9's fix changed the structure. The handler and its variables are now defined
before the lock is taken, and the traps are armed on the line after the pid write, so nothing runs between
the lock and the traps but that write. QUIT is trapped (131) and ignored in the handler. The 137 parenthetical
was cut. The header no longer compares the script with `../ssnbler_check.sh`, and it lists what it does not
cover: a kill -9, any other signal, and a fault before the traps are armed.

Re-run in a worktree under `/bin/bash`, against the 360cafa script on the same stubs:

| fault | 360cafa | round 9's fix |
|---|---|---|
| none | 0, line, lock released | 0, line, lock released |
| failed site check | 1, line | 1, line |
| stdout's reader gone | 141, line | 141, line |
| QUIT to the group while R runs | 131, no line, lock held | 131, line `exit=131 stage=ssnbler r_exit=none`, lock released |
| TERM to the group while R runs | 143, line | 143, line |
| TERM during `start=$(date +%s)`, widened with a slow `date` stub | 143, no line, lock held | 143, no line, no lock taken (it now runs before the lock) |

### Round 10 (2026-12-04), at 53c9058 and then with round 10's fix

Round 10 found **no defect inside 53c9058**:

- `lock` is set before the traps;
- both exit-2 paths are unchanged;
- QUIT gives 131 with a line, whether sent to the script alone or to the group;
- every claim-table row holds, every line number matches, and no comment line is missed.

Its one finding has been there since round 5: `set -e` stays on inside the handler. A failing `rm` of the
lock, or a failing stderr fallback, ended the handler with no line and status 1, whatever `$final` was.
Round 10's fix adds `set +e` as the handler's first command. It also adds a `runs.log` that cannot be
written to the header's list of what it does not cover, because no line can be appended there.

Round 9's wording, "nothing runs between the lock and the traps but that write", is exact only for a fresh
lock. On a takeover, the `cat` and the message to stderr run before the pid write, while the dead holder's
lock is in place. That is the takeover race in fwapg#63.

Re-run in a worktree under `/bin/bash`, against the 53c9058 script:

| fault | 53c9058 | round 10's fix |
|---|---|---|
| none | 0, line, lock released | 0, line, lock released |
| failed site check | 1, line | 1, line |
| lock directory made read-only while R runs | 1, no line, lock held | `$final` (1: the stub R never ends clean), line, lock held for the next run to take over |
| TERM to the group while R runs | 143, line | 143, line |

### Round 11 (2026-12-04), at d67184e and then with round 11's fix

Round 11 found d67184e's `set +e` correct. A failing `rm` of the lock, and a read-only runs.log with stderr
closed, both now give `$final` and a line. It found two edges:

- **Inside d67184e:** `set +e` came before the signal-ignore. That widened, by one command, the moment in
  which a second signal ends the handler with no line, the lock held and status 0. The ignore is now the
  handler's first command. The moment between bash starting the handler and that command cannot be closed
  from the script, so the header names it (round 12: for any signal in that moment, not only a second one).
- **Since round 7:** a `.ssn` the handler cannot remove (a read-only data/) survives, because of the
  `|| true`. The header now names it among what it does not cover.

Re-run under `/bin/bash`, with round 11's fix and the same stubs:

| fault | result |
|---|---|
| none | 0, line, lock released, `.ssn` present |
| failed site check | 1, line, `.ssn` absent |
| TERM to the group while R runs | 143, line |
| failed check, TERM inside the handler's `rm` of the `.ssn` | 1, line, lock released |
| failed check, QUIT inside the handler's `rm` of the `.ssn` | 1, line, lock released |

### Round 12 (2026-12-04), at c24a050 and then with round 12's fix

Round 12 found no defect in c24a050's code. With the ignore first, a delay inserted after it, and a TERM,
QUIT or INT landing there, the run still gave rc 1, a line and the lock released. Every exit row it re-ran
matched. Both findings were in text c24a050 wrote:

- **The handler comment's consequence clause** ("would end it with no line, the lock held") was false for
  PIPE. The handler's only stdout write comes after the line and the lock removal. That comment had now been
  reworded twice, so it was cut to the property, which round 12 measured: neither a signal nor a gone reader
  stops the handler before its line and `exit "$final"`.
- **"A second signal"** in the header was too narrow. A run that exits on its own and then gets a single
  signal at that instant hits the same moment. It now reads "a signal in the moment before the handler's
  first command".

Round 12 changed comments only, with no code change, so no exit row could move.

### Every claim in ssn_build.sh's comments, at round 12's fix

| line | claim | evidence |
|---|---|---|
| 4-6 | builds the Nechako SSN object with the reference model's sites; see README.md | `name=nechako`, `wscode=100.567134`; the sites from `ssn_sites.R` (the reference's codes); README.md exists |
| 8 | the usage is `./ssn_build.sh`, with no arguments | the script reads no positional argument |
| 10-14 | needs and writes | the run order; rows 11 and 4 + stale |
| 16-17 | exit 2 with no line: no `DATABASE_URL`, lock held | rows 1, 2 (both before the traps are armed) |
| 17-18 | every other run appends one line, from the handler, with its stage | rows 3-16; rounds 6-10's tables, a failing `rm` of the lock included (round 10). round 11 (TERM and QUIT inside the handler's `rm`: a line). What the header puts outside (lines 24-28) is not claimed |
| 18-20 | 0 when built and checked; 1 on a check, the server version, psql, ogr2ogr, R | rows 4-11; R exits 1 (round 7) |
| 20 | 129, 130, 131, 143 on HUP, INT, QUIT, TERM | rows 12-15; round 9 (QUIT 131) |
| 20-21 | 1 or 141 when a reader has gone | round 7 (a child meets it first: 1; the shell does: 141) |
| 21-22 | neither the status nor the line says why | round 8 (three causes, one line) |
| 22-23 | every run that logs a line and does not exit 0 removes `nechako.ssn` | rounds 7-8's tables and round 11's: R exits 1, TERM in R, reader gone, TERM or QUIT in the handler; one that cannot be removed is outside (line 28) |
| 23-24 | a signal to the script alone waits for the running step | rows 15 and 13 (HUP alone); bash waits for its foreground child |
| 24-28 | not covered: kill -9, any other signal, a fault before the traps, a signal in the moment before the handler's first command, a runs.log that cannot be written, a nechako.ssn that cannot be removed | stated as outside, not claimed; round 9 (USR1, ALRM: a line, then killed by the signal); round 10 (runs.log read-only: `could not append` on stderr); round 11 (a read-only data/ leaves the `.ssn`; the signal-ignore is the handler's first command, line 54, and the moment before it cannot be closed from the script) |
| 32-33 | memory and subset size | `findings.md`, Build; README |
| 42-45 | armed once the lock is held, every exit but those outside goes through the handler, which exits `$final` | the traps on lines 91-96 follow the pid write on line 90; the handler ignores signals (round 8), so its `exit "$final"` is reached |
| 49 | a line R never printed is left out | `logline`'s `grep -o` prints nothing; rows 3-9 have empty fields |
| 52-53 | neither a signal nor a gone stdout reader stops the handler before its line and `exit "$final"` | the ignore is the handler's first command (line 54); row 16; rounds 8, 9, 11 and 12 (signals and `\| head -1` inside the handler: a line, the lock released) |
| 56-57 | a failing command in the handler does not stop it before its line and `exit "$final"` | `set +e` on line 58; round 10 (lock directory read-only: a line, `exit=$final`) |
| 59-60 | bash 3.2 keeps a failed write's text and puts it in the next `$( )` | round 6 (minimal repro on 3.2.57, not on 5.3.9) |
| 62-64 | the object is removed while the lock is held | the `.ssn` is removed before the lock in `on_exit` |
| 67-69 | R's status from the subshell when R ends; none when the subshell died | row 15 (R returned: 0); round 9 (R got TERM: 143); round 6 (SIGKILL: 137; group TERM: none) |
| 77-79 | the lock is shared and per checkout | the lock path; fwapg#63 |
| 98 | a NULL result fails | `qa`'s `grep -qv '\|t$'` on `name\|` |
| 109-110 | earlier outputs removed, and who reads them | round 6's "4 + stale" row; README lines 7-9 |
| 113 | the version is checked before the database is written | the check (lines 115-116) comes before the first write, the DROP TABLE (line 120) |
| 122 | HEADER MATCH refuses a reordered CSV | round 2's test |
| 126 | the subset and its tests run in one session | one `$PSQL` with two `-f` |
| 139-140 | each site sits on its own segment | `findings.md`, Build: 22 sites each snapped onto its own segment |
| 151-152 | R's status reaches the log line when the script was signalled | row 15 |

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
