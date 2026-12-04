# Code-check round 6 (#62): a98cdc2's fix, the enumeration at HEAD, and stale files under data/

## Checklist read

- `code-check-infra.md`: in full.
- `code-check-python.md`: in full.
- `code-check.md`: the prose of all fourteen H3s under `## Mechanisms`, with table rows and evidence blocks left out. Nothing outside Mechanisms was read in full (25 headings).
- `code-check-shell.md`: by heading. Read: "Reading a file line-by-line drops the last line without a trailing newline", "Two bash 3.2 traps under `set -u`", "Quoting" (start), "A second `trap … EXIT` replaces the first" (the bash 3.2 exit-0 paragraph and the ERR-trap paragraph's start included), "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN", "`pipefail` fails `cmd | head -N | grep -q` on SIGPIPE", and, as neighbours on the same pages, "`git worktree prune` deregisters every missing worktree", "`git push --porcelain` ends with `Done`", "In a Perl replacement, `$1` followed by a digit", "`for x in $(cmd | grep … || true)` hides a failing `cmd`", "A sed/awk range can run to EOF", "A list read page by page repeats an item", "An `ssh` inside a remote command". About 105 other headings not read.
- `code-check-r.md`, `code-check-spatial.md`: index only. No heading names a pattern in a98cdc2's change, and the R and SQL files are unchanged since round 5 read them.

index, diff and changed files read from file (for the two pre-existing files, `extras/mainflow_tree/README.md` and `research/fwa_mainflow_tree.md`, the diff hunks were read and not the full files)

## How this round tested

A detached worktree at 9488f49, with stubs on `PATH` for `psql` (server version 170000, `check|t` for each `-f`, 5455 for the count), `ogr2ogr` (touches its output) and `Rscript` (`ssn_sites.R` writes a CSV; `ssn_build.R` has modes: pass, fail, SIGKILL itself mid-line, sleep then pass, or exec a real `Rscript -e 'Sys.sleep(20)'`). The real `ssn_build.sh` ran under `/bin/bash` 3.2.57 (its shebang) with `DATABASE_URL` pointing nowhere, so no database was touched. Signals went to the process group (`set -m`, `kill -- -pid`) or to the shell alone. The worktree has been removed; the checkout was not edited apart from this file.

## Findings

- **[severity: bug]** extras/mainflow_tree/ssn/ssn_build.sh:66-67 (the failed write is line 81)
  - **What happens:** when stdout's reader has gone (row 16's case, `./ssn_build.sh | head -1`), the handler's command substitutions pick up bash's own unflushed stdout buffer.
  - **Why:** `qa`'s `echo "$out"` (line 81) fails with EPIPE. Its text, `check|t`, stays in `/bin/bash` 3.2's stdout buffer. That bash has a SIGPIPE handler installed, because the EXIT trap is set, so the shell does not die at once. Every `$( )` child the handler then forks inherits the buffer and flushes it into its own output. Line 66 makes `r` read `check|t`. On line 67, `$((($(date +%s) - start + 59) / 60))` evaluates the leaked `check`, and `set -u` aborts the handler partway through.
  - **Measured at HEAD, 3 of 3 runs:** no runs.log line, process exit 1, and stderr reads `line 81: echo: write error: Broken pipe`, then `line 67: check: unbound variable`. The lock was removed, because round 5 moved its removal first.
  - **The same run with one stderr write added inside the handler** (an instrumented copy): the line is written, but it reads `exit=1 stage=sites r_exit=check|t minutes=0` with the lines, afv and ssnbler fields empty, and the process exits 141.
  - **What this breaks:** the header's "every other run appends one line" and row 16 of the enumeration are both false. The exit status (1 or 141) is decided by where the handler happens to abort.
  - **Version scope:** a minimal repro with the same trap shape leaks on `/bin/bash` 3.2.57 and not on bash 5.3.9.
  - **Fix, tested in the copy:** add `echo > /dev/null 2>&1 || true` as the handler's second line, right after `trap '' PIPE`. bash flushes its pending buffer into `/dev/null` there, before any `$( )`. With that line, the log reads `exit=1 stage=sites r_exit=none`, but the process still exits 141. bash caught the SIGPIPE, so it re-raises it after the trap, which is round 5's 141, still not among the header's statuses.
  - **Closing the status as well, both tested:**
    - `trap '' PIPE` at the top of the script beside the other traps gives process exit 1 and logs `exit=1`.
    - `trap 'final=141; exit' PIPE` gives exit 141 and logs `exit=141`; the header would then name 141.
    - `trap '' PIPE` at the top without the flush line still leaks: no line, `check: unbound variable`.
  - **Rule:** none (candidate: on bash 3.2, a failed builtin write to stdout stays in the shell's buffer and is prepended to the output of the next command substitution, the EXIT handler's included). It is the round's mechanism: the handler reads a field from whatever arrives on a channel it shares, joined by position.

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:88-89 (with 97 and 131)
  - **What is cleared:** line 89 removes the previous run's `build.log`, so it "must not be read as this one's", and line 111 removes the two GeoPackages before they are re-exported. The build's other outputs are not cleared: `data/nechako.ssn`, `data/sites.csv` and `data/lsn/`.
  - **Measured:** a passing run, then its mtime set back to a fixed date, then a run whose R step fails (exit 1, runs.log `exit=1 stage=done r_exit=1`). Afterwards `data/nechako.ssn` is still the earlier run's, with its mtime unchanged.
  - **What reads them:** README.md's next steps read both by path: `Rscript ssn_compare.R data/nechako.ssn …` and `Rscript ssn_data.R data/sites.csv results`. Nothing ties either file to the run that last wrote `fwapg.mainflow_tree_ssn_sites` and `_edges`, which a failed run has already rewritten. `ssn_compare.R` matches sites by station number, so a stale object with the same 22 sites gives a plausible `results/pairs.csv` and `fits.csv` with no warning.
  - **`sites.csv` the same way:** it is left from the earlier run whenever this run fails before `ssn_sites.R` writes it. That covers the server stage, and `ssn_sites.R` stopping on an older wet or on a site count other than 23.
  - **The partial case:** `lsn/` is rewritten partway when `ssn_build.R` fails after `lines_to_lsn`, so it can hold one run's network beside the other run's sites.
  - **Fix:** remove `"$dir/$name.ssn"` and `"$dir/sites.csv"` (and `lsn/` if a partial one matters) beside line 89. Another way is to build the SSN under a temporary name and move it into place only after `result: ok`.
  - **Rule:** code-check.md "Written data outlives the fix" (what a persisted file claims, the current build, did not happen; runs.log is the ledger and the files it describes are not checked against it)

## The enumeration (review-enumeration.md) at HEAD

| row | at HEAD |
|---|---|
| 1-11 | unchanged by a98cdc2. Row 10 now reads `r_exit=1` from build.log, written by the subshell. The fail stub gave `exit=1 stage=done r_exit=1`. |
| 12, 13 | unchanged (sent mid-subset, before R). |
| 14 | **stale.** INT to the process group while a real `Rscript` ran: process 130, log `exit=130 stage=ssnbler r_exit=1`, and build.log ends `Execution halted` / `r_exit: 1`. R catches INT and returns 1, and the subshell survives and records it, so the row's `r_exit=none` no longer holds. `1` is R's real status, so this is not a defect. |
| 15 | holds: TERM to the shell alone during the sleep stub gives 143, `r_exit=0`, and build.log ends `result: ok` / `r_exit: 0`. |
| 16 | **false** (finding 1): no line, exit 1; or a line with `r_exit=check|t`, exit 141. |

Missing rows, all measured on the stubbed script:

- **HUP to the shell alone while R runs:** 129, `r_exit=0`, as TERM in row 15.
- **TERM to the process group while R runs:** 143, `r_exit=none`. R and the subshell are both killed, so build.log ends at R's last line.
- **HUP to the process group while R runs:** 129, `r_exit=none`, the same way.
- **R killed by SIGKILL mid-line** (the OOM case the lock and `max_lines` exist for): exit 1, `stage=done r_exit=137`. bash's own `Killed: 9` job line ends the partial line, so `r_exit: 137` starts a line of its own.
- **Stdout's reader gone during the R step** (reader exits after three lines): exit 1, `stage=ssnbler r_exit=0`, with `nechako.ssn` built. `cat build.log` (line 132) fails, and set -e exits. This agrees with the header's "1 when anything failed".

No log field is missing from the set.

## The mechanism, and every place it reaches

Mechanism: **a value read from a channel the code does not own alone, joined to its meaning by position.** Positions here are the output of a `$( )`, the first line of a file that starts `r_exit:`, and a fixed path under `data/`. Each channel is shared with another writer: bash's own pending buffer, R's output, and every earlier run. Rounds 3-5's instances were the same shape: a summary on "the path through R", a preset `r_rc`, an `r_exit` taken from a branch.

1. The six `$( )` in `on_exit` (`logline r_exit`, both `date`s, and `logline lines`, `afv`, `ssnbler`) share fd 1 with bash's buffer. This is finding 1.
2. `data/nechako.ssn`, `data/sites.csv` and `data/lsn/` are fixed paths shared with earlier runs. This is finding 2.
3. `data/build.log` by path: closed by line 89's `rm`. It runs after the trap is armed (line 72) with only function definitions between, so it holds.
4. The `r_exit:` line in build.log, found by its line start. It holds for every writer measured: `ssn_build.R` ends each `cat()` with `\n`, R's errors end in a newline, and a death by signal adds bash's job line (measured with SIGKILL). An R that exited normally after output with no final newline would leave `r_exit` unreadable, so `none` and exit 1. Nothing in the build does that, so this is not reported; `printf '\nr_exit: %s\n' "$r"` would close it by construction.
5. The lock's pid file: shared with a run between its `mkdir` and its pid write. Accepted (fwapg#63).
6. `../ssnbler_check.sh`'s EXIT handler calls `$(workers)` inside `cleanup`. That handler would read the same leaked buffer after a failed stdout write in that script's body. Not measured, and its `kill` carries `|| true`. It is noted for the fix that lands in both scripts.

Rest of the diff: `reference_rebuild.sh` (its `^sites: ` gate reads a log in a fresh temp directory, printed after the last write) and `ssn_compare.R`'s remaining sections were re-read. Nothing found beyond rounds 1-5.
