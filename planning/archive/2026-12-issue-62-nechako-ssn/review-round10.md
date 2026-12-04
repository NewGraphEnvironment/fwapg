# Code-check round 10 (#62): 53c9058's fix, the claim table at round 9's fix, and the exit paths at HEAD

## Checklist read

- `code-check-infra.md`: in full.
- `code-check-python.md`: in full.
- `code-check.md`: the prose of all fourteen H3s under `## Mechanisms`. Table rows and evidence blocks were left out. Nothing outside Mechanisms was read (25 headings not read).
- `code-check-shell.md`: by heading. Read: "Two bash 3.2 traps under `set -u`", "A second `trap … EXIT` replaces the first", "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN", "A `local` statement cannot read a variable it is assigning in the same statement", "`a && b || c` runs `c` when any step before the `||` fails", "`pipefail` fails `cmd | head -N | grep -q` on SIGPIPE". About 115 other headings not read.
- `code-check-r.md`, `code-check-spatial.md`: index only. 53c9058 changes no R, SQL or spatial code.

Index, diff and changed files read from file.

## How this round tested

I made a detached worktree at 53c9058 (`git worktree add --detach`) under my scratch directory and removed it afterwards. The real `ssn_build.sh` ran under `/bin/bash` 3.2.57 with a dummy `DATABASE_URL`. A Python launcher started it in its own session, so signals could go to the script alone or to its group. My own stubs were on `PATH`:

- `psql`: prints the server version 170000 (or `STUB_V`), one `check|t` per `-f` (or `check|$STUB_CHECK`), and 5455 for the count. It can sleep first (`STUB_PSQL_SLEEP`).
- `ogr2ogr`: touches its output.
- `Rscript`: `ssn_sites.R` writes the CSV header. `ssn_build.R` prints `ssnbler:`, `lines:` and `afv:`, creates argument 5 (the `.ssn`) with a file in it, writes its pid, sleeps `STUB_SLEEP`, prints `result: ok` when `STUB_R` is 0, and exits `STUB_R`.
- `rm`: passes through to `/bin/rm`. It can sleep 3 s on the handler's `rm -rf data/nechako.ssn`, touching a marker first, or fail on the handler's `rm -rf ../data/ssnbler/.lock`.
- `date`: passes through. It can fail on its first `+%s` call (line 46).

My first NULL-result probe passed when it should have failed. The cause was the stub: `${STUB_CHECK:-t}` replaced the empty value with `t`. I changed it to `${STUB_CHECK-t}` and re-ran it (row 94 below).

No database was touched. The checkout was not edited apart from this file. For one probe I edited my worktree copy (adding `set +e` in the handler) and restored it before removing the worktree.

## Findings

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:62 and 68, against the claims at lines 17-18 and 40-43. **`set -e` is still in force inside the EXIT handler.** An unguarded command that fails there ends the handler with status 1. No line is written, the lock may be left, and `exit "$final"` is never reached.
  - **The claims:**
    - Lines 40-43 say every exit goes through the handler "and it exits with $final and nothing else".
    - Lines 17-18 say every other run appends one line.
    - The header's exclusions (lines 24-26) name a kill -9, any other signal and a fault *before* the traps are armed. A fault *inside* the handler is not among them.
    - The claim table's evidence for 40-43 is "the handler ignores signals (round 8), so its `exit "$final"` is reached". That accounts for signals and not for errexit.
  - **The unguarded commands:**
    - line 62, `rm -rf "$lock"`;
    - line 68, the `echo ... >&2` after `||`. It is the last command of an `||` list, so errexit applies to it.
  - **Measured at HEAD under `/bin/bash` 3.2.57:**
    | fault | rc | runs.log | lock | `nechako.ssn` |
    |---|---|---|---|---|
    | clean run; `../data/ssnbler` made read-only while R runs (a real `rm: ../data/ssnbler/.lock: Permission denied`) | 1 | **no line** | **held** | present |
    | clean run; the stub `rm` fails on the lock | 1 | **no line** | **held** | present |
    | clean run; `data/runs.log` read-only and stderr closed | 1 | not appended (it cannot be), and no summary on stdout | released | present |
    | clean run; `data/runs.log` read-only, stderr open | 0 | not appended; "could not append" on stderr; summary on stdout | released | present |
  - **Why it matters:** these are filesystem faults, so it is about as likely as round 9's failing `date`. It is reported for the same reason round 9's was: the claim table is what ends the loop, and row 40-43's claim is false on a path the header does not exclude. When it happens the outcome is a kill -9's: no line, and a lock the next run takes over. A signalled run would also exit 1 instead of 129, 130, 131, 141 or 143.
  - **This was there before 53c9058:** line 62 has been unguarded since round 5 moved the lock removal into the handler. 53c9058 did not introduce it, and rounds 1-9 did not find it.
  - **Fix:** put `set +e` on the handler's first line after `local`, so nothing in it can end it before `exit "$final"`. `-u` stays, since every variable it reads is set before the traps are armed. Tested in my worktree copy:
    - the stub `rm` failure on the lock gives rc 0 and `exit=0 stage=done`, with the lock left for the next run to take over;
    - a clean run gives 0;
    - TERM to the group while R runs gives 143 with a line;
    - a failed check gives 1 with a line.
    
    Narrower alternatives are `rm -rf "$lock" || true` on line 62 and `|| true` after the `>&2` echo on line 68. Either way, the claim-table row 40-43 then needs "errexit off in the handler" in its evidence.
  - **Rule:** code-check.md "A guard that fails toward pass" ("Where the guard sits": a comment stating a property is an unexecuted claim, so execute it over the population it quantifies over). Also code-check-shell.md "A second `trap … EXIT` replaces the first", whose bash 3.2 paragraph is about the trap and errexit interacting. That paragraph covers errexit around the handler, not errexit inside it, so this is a candidate addition there.

No other finding.

## Primary task 1: 53c9058 itself

**No defect was found inside 53c9058's change.** Every question the brief asked, answered:

- **`$lock` on every path into the handler.** The EXIT trap and all five signal traps are armed only at lines 87-92. Line 76, `lock=../data/ssnbler/.lock`, runs unconditionally before them. No trap is armed earlier, so no path reaches `on_exit` with `lock` unset. The exit-2 lock path (line 82) leaves before the traps: measured rc 2, no line, the live holder's lock directory and pid file untouched.
- **`final=1` and `start=$(date +%s)` moved before the lock.**
  - `final` is read only in the handler.
  - Both exit-2 paths are an explicit `exit 2` with no handler armed, so they are unchanged (measured: `DATABASE_URL` unset gives 2 with no line).
  - Under `set -u`, both variables are assigned before anything reads them.
  - A failing `date` at line 46 now gives rc 1, no line and **no lock taken**. That is "a fault before the traps are armed", which the header puts outside.
- **QUIT, under `/bin/bash` 3.2.57:**
  | case | rc | runs.log | lock | `.ssn` |
  |---|---|---|---|---|
  | QUIT to the script alone while R runs | 131 | `exit=131 stage=ssnbler r_exit=0` (the script waited for R) | released | absent |
  | QUIT to the group while R runs | 131 | `exit=131 stage=ssnbler r_exit=none` | released | absent |
  | QUIT to the script alone during a 3 s `psql` in `$( )`, sent at 0.5 s | 131 | `exit=131 stage=server` (it took 3.2 s, so the script waited for psql) | released | absent |
  | QUIT to the group during that `psql` | 131 | `exit=131 stage=server` | released | absent |
  | failed site check, QUIT to the script while the handler's `rm` runs | 1 | `exit=1 stage=sites` | released | absent |
  | failed site check, QUIT to the group while the handler's `rm` runs | 1 | `exit=1 stage=sites` | released | absent |
  | R exits 1, then QUIT, TERM, HUP and INT to the group while the handler runs | 1 | `exit=1 stage=done r_exit=1` | released | absent |
- **Comments 53c9058 wrote or changed:**
  - lines 20-26 (the header): hold, measured.
  - lines 40-43: false under errexit (the finding above). The rest holds.
  - line 54 (QUIT added to the ignore list): holds.
  - lines 63-65 ("when R ends", the 137 cut): holds. TERM to the script alone logs `r_exit=0`; to the group, `r_exit=none`.
  - lines 147-148: holds.
- **Two windows 53c9058 leaves, both not findings:**
  - **Between line 87 (EXIT armed) and lines 88-91 (the signal traps).** There are three `trap` builtins in that gap, a matter of microseconds. A QUIT landing there kills the shell with no line and the lock held. A HUP, INT or TERM there runs the handler with `exit=1`, and bash then dies of the signal. No order of the `trap` lines closes this, because the handlers differ. The header's "a fault before the traps are armed" covers it, if "fault" is read to include a signal. The accepted list already reads it that way for the pid write.
  - **The takeover path, lines 79-84.** The lock directory already exists (the dead holder's) while `cat`, `kill -0` and the `echo` to stderr run before our pid write. The enumeration's "nothing runs between the lock and the traps but that write" is exact only for the fresh-`mkdir` path. A fault or signal there leaves the dead holder's lock as it was found, and the next run takes it over again. That is the accepted double takeover (fwapg#63).

## Primary task 2: the claim table at round 9's fix

Every line number in the table matches HEAD (53c9058). The evidence cells' own line numbers hold too: traps 87-92 after the pid write at 86; the check at 111-112 before the DROP at 116; the exclusions from line 24. Verdict per row:

| line | verdict | note |
|---|---|---|
| 4-6 | holds | `ssn/README.md` exists |
| 8 | holds | the script reads no positional argument (only `$0`) |
| 10-14 | holds | wet floor at `ssn_sites.R:16`; PG 15 check at line 112; `mainflow_tree_ssn_edges` created by `sql/ssn_subset.sql:40`; the data/ outputs match the stub run; `node_errors.gpkg` goes under `lsn/` |
| 16-17 | holds | measured: unset gives 2 with no line; live holder gives 2 with no line and the holder's lock intact |
| 17-18 | **false at one edge** | holds for every path measured except a failing command inside the handler (finding) |
| 18-20 | holds | measured: failed check, server below the floor and R exiting 1 each give 1; clean gives 0 |
| 20 | holds | re-run to the group while R runs: HUP 129, INT 130, QUIT 131, TERM 143 |
| 20-21 | holds | re-run: `\| head -1` gives 141 (PIPESTATUS 141). Round 7's "1" not re-run. |
| 21-22 | holds | three causes, one line (`exit=1 stage=sites`) |
| 22-23 | holds | the `.ssn` is absent in every non-zero run measured that logged a line. Line 61 runs before line 68 on every path that logs one. |
| 23-24 | holds | QUIT or TERM to the script alone waited for R (`r_exit=0`) and for a 3 s `psql` in `$( )` (3.2 s) |
| 24-26 | holds | stated as outside, not claimed; date failure measured as no line and no lock |
| 30-31 | holds | `../README.md:337` "17-18 GB at 21,700" on the fork; 5,455 lines (`ssn/README.md:34`, `findings.md:55`) |
| 40-43 | **false under errexit** | "exits with $final and nothing else" fails when `rm -rf "$lock"` (line 62) or the stderr echo (line 68) fails (finding). The traps-after-pid-write part holds. |
| 47 | holds | failed-check lines carry no R fields |
| 51-53 | holds | QUIT, TERM, HUP and INT in the handler, to the script or the group: a line, lock released |
| 55-56 | holds | minimal repro re-run on 3.2.57: a failed `echo LEAKED` then `x=$(echo inner)` gives `x=[LEAKED\ninner]` |
| 58-60 | holds | `ssn_build.R:116` assembles, 128 checks, 129 builds the distance matrices; line 61 runs before line 62 |
| 63-65 | holds | TERM or QUIT to the script alone: `r_exit=0`; to the group: `none` |
| 73-75 | holds | `../ssnbler_check.sh:60,69` gives `data/ssnbler/.lock` under `extras/mainflow_tree`, which is the path line 76 resolves to |
| 94 | holds | re-run with `check\|`: rc 1, `stage=sites` (after the stub fix above) |
| 105-106 | holds | `ssn/README.md` lines 7 and 9 read `data/sites.csv` and `data/nechako.ssn` |
| 109 | holds | |
| 118 | holds | round 2's test; not re-run |
| 122 | holds | `ssn_subset.sql:21` creates the temporary `ssn_tree_nodes`, which `ssn_subset_qa.sql:23` reads, in one `psql` |
| 135-136 | holds | by reading (clamped to 0.01-0.99); `findings.md:64-65` |
| 147-148 | holds | as 63-65 |

**Comment lines the table misses: none.** The comment lines in `ssn_build.sh` are 4-26, 30-31, 40-43, 47, 51-53, 55-56, 58-60, 63-65, 73-75, 94, 105-106, 109, 118, 122, 135-136 and 147-148. Lines 7, 9 and 15 are a bare `#`, and the `#` in line 66 is a parameter expansion. Every claim-bearing line is in a row.

**So not every row holds.** Rows 17-18 and 40-43 are false for a failing command inside the handler. The fix above is one line. The loop does not end on this table as it stands.

## Primary task 3: exit-path rows at HEAD

| row | at HEAD |
|---|---|
| 1 (`DATABASE_URL` unset) | 2, no line |
| 2 (live holder) | 2, no line, holder's lock and pid intact |
| dead holder | taken over; 0, line, lock released |
| 4 (server below the floor) | 1, `stage=server` |
| 6 (a check fails) | 1, `stage=sites` |
| 10 / R writes the `.ssn` and exits 1 | 1, `stage=done r_exit=1`, `.ssn` absent |
| 11 (clean) | 0, `stage=done r_exit=0`, lock released, `.ssn` present |
| 13 (group HUP while R runs) | 129, `r_exit=none` |
| 14 (group INT while R runs) | 130, `r_exit=none` (the stub R does not catch INT; the real R returns 1) |
| 15 (TERM to the script alone while R runs) | 143, `r_exit=0`, `.ssn` absent |
| 16 (`\| head -1`) | 141, lock released |
| group TERM while R runs | 143, `r_exit=none` |
| QUIT rows | task 1's table |
| `date` fails at line 46 | 1, no line, no lock |
| a fault in the handler | the finding |

## Primary task 4: the rest of the diff

- `reference_rebuild.sh` was re-read. Its `^sites: ` gate reads a line `reference_rebuild.R` prints last (line 102), from a fresh temp directory.
- `NewGraphEnvironment/fish-passage-22b` is still public.
- The heads of `ssn_build.R` (its four arguments, in the order line 149 passes them) and `ssn_sites.R` were re-read.
- Nothing new beyond the finding. `ssn_compare.R`, `ssn_data.R` and the SQL were not re-read in full this round. Rounds 1-9 covered them.
