# Code-check round 7 (#62): 80a022d's fix, the enumeration at HEAD, and the mechanism's reach

## Checklist read

- `code-check-infra.md`: in full.
- `code-check-python.md`: in full.
- `code-check.md`: the prose of all fourteen H3s under `## Mechanisms`, with table rows and evidence blocks left out. Nothing outside Mechanisms was read in full (25 headings).
- `code-check-shell.md`: by heading. Read: "Reading a file line-by-line drops the last line without a trailing newline", "Two bash 3.2 traps under `set -u`", "A second `trap … EXIT` replaces the first", "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN", "`pipefail` fails `cmd | head -N | grep -q` on SIGPIPE", "`a && b || c` runs `c` when any step before the `||` fails", "`if ! cmd; then rc=$?` captures the negation, not the command", "A failed `cd` lets every later command run in the directory you were already in". About 110 other headings not read.
- `code-check-r.md`, `code-check-spatial.md`: index only. 80a022d changes no R, SQL or spatial code, and round 5 read the R and SQL files.

index, diff and changed files read from file (for the R, SQL, CSV and README files, which 80a022d did not touch, the parts named below were read, not the whole diff again)

## How this round tested

A detached worktree at 80a022d (`git worktree add --detach`), removed afterwards. Stubs were put on `PATH`:

- `psql`: server version 170000, or `STUB_V`. It prints one `check|t` per `-f` (or `check|f`), and 5455 for the count.
- `ogr2ogr`: touches its output.
- `Rscript`: `ssn_sites.R` writes a CSV, and can print five lines. `ssn_build.R` prints the `ssnbler:`, `lines:`, `afv:` and `result: ok` lines, can sleep, creates the `.ssn` directory and exits `STUB_R`.

The real `ssn_build.sh` ran under `/bin/bash` 3.2.57 (its shebang), with a dummy `DATABASE_URL`. To close stdout and/or stderr's reader before the run, a Python launcher passed in the write end of a pipe whose read end it had already closed. No database was touched. The checkout was not edited apart from this file.

## Findings

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:20-21 (the claim) with 80, 86, 88, 100, 114, 103, 138
  - **What the header says:** 80a022d added "141 when the reader of its stdout has gone" beside "1 when anything failed (a check, the server version, …)". The PIPE trap on line 80 does not deliver that.
  - **What it delivers:** 141 means "a builtin in the shell itself got SIGPIPE", on stdout or on stderr. All measured at HEAD:
    - **stdout's reader gone, but the first write after it is a child's:** exit 1, not 141.
      - `cat build.log` (line 138), reached after `| head -3` exits while R runs: `exit=1 stage=ssnbler r_exit=0`, with `nechako.ssn` built.
      - `Rscript ssn_sites.R` printing (line 103) after the reader is gone: `exit=1 stage=sites`.
      - The child dies on SIGPIPE, and set -e exits with `final=1`.
    - **stdout fine, stderr's reader gone, and a check or the server version fails:** exit 141, not 1.
      - Server version below the floor: `exit=141 stage=server`. The `echo … >&2` on line 100 takes SIGPIPE, and the trap runs before the `exit`.
      - A failing check: `exit=141 stage=sites`, through line 88.
      - Line 114 has the same shape.
  - **Net effect:** the exit status and the `exit=` field no longer tell a lost reader from a failed check, in either direction. The header's list reads as a mapping from status to cause, and this exit set is what rounds 3-6 enumerated against the header.
  - **What is not wrong:** the line is still written and the lock is still released on every one of these paths.
  - **Fix, either of:**
    - Word the header as what is measured: "141 when the script's own write to stdout or stderr finds its reader gone; a write by a child, such as `cat build.log`, exits 1".
    - Put `trap '' PIPE` at top level, which round 6 also tested. A failed builtin write then exits 1 through set -e, and the header drops 141. An ignored signal, unlike a caught one, is inherited across exec, so `psql`, `Rscript` and `cat` would see EPIPE rather than SIGPIPE. That is still a failure under set -e, but it is a change to every child, and it would need re-measuring.
  - **Rule:** code-check.md "A proxy is not the property" (SIGPIPE to the shell stands in for "stdout's reader has gone", and the two differ in both directions)

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:93-95 (with ssn_build.R:116-131 and README.md:7-9)
  - **What the fix closed:** 80a022d closed round 6's finding 2 for an earlier run's outputs, and the comment on lines 93-94 scopes it to that.
  - **What it left open:** the same finding's core is still open for this run's own outputs. `ssn_assemble()` writes `data/nechako.ssn` (ssn_build.R:116), and only then does `ssn_check()` (line 128) decide whether the object is sound, followed by `ssn_create_distmat` (line 129).
  - **Measured at HEAD:** a stub R that creates the `.ssn` and then exits 1 (the shape of a failure on line 128) gives exit 1, `stage=done r_exit=1`, and `data/nechako.ssn` is left behind.
  - **Other paths that leave it:** a kill while `ssn_create_distmat` runs (SIGKILL/OOM: `r_exit=137`, which round 6 measured), or TERM/HUP to the process group, leaves an object without its distance matrices.
  - **Who reads it:** README.md's next step, `Rscript ssn_compare.R data/nechako.ssn …`, reads the path. Nothing ties it to a passing run, so a failed run's object is compared with no warning.
  - **The reverse case is benign:** row 15 (TERM to the shell alone) and "stdout gone during R" leave a complete object behind a run logged as failed.
  - **Fix:** build into a temporary path (`$dir/$name.ssn.tmp`) and `mv` it into place only when `r_exit: 0` and `result: ok` both hold (line 140). Or remove `$dir/$name.ssn` in the handler whenever `final` is not 0. That loses row 15's complete object, which is the safe direction.
  - **Rule:** code-check.md "Written data outlives the fix" (gate the persistence on the step that decides whether its claim holds, not on the step that produced it)

## Primary task: 80a022d itself

- **Does the PIPE trap at top level change behaviour elsewhere?**
  - **Children:** a caught signal is reset to the default in `$( )`, `( )` and on exec, so `psql`, `Rscript`, `ogr2ogr`, `cat` and the R subshell (line 137) behave as before.
  - **qa's `grep -qv … <<<`:** a here-string, written to a temporary file by bash 3.2, so there is no pipe and no SIGPIPE. Holds.
  - **logline's `grep | head -1`:** it runs only inside the handler, under `trap '' PIPE`. If `head` closed early, grep would get EPIPE (exit 2), pipefail would fail the pipeline, and `|| true` would keep head's first line. Holds.
  - **Other pipelines:** the body has none.
  - **The one change:** a builtin's stderr write now ends the run with 141 (finding 1).
- **Does the `/dev/null` write empty the buffer on every path into the handler?** Measured:
  - the PIPE trap (row 16: `exit=141 stage=subset r_exit=none`, lock released);
  - set -e after EBADF (`>&-`: `exit=1 stage=sites r_exit=none`);
  - an explicit `exit` after a failed stderr write (the server and check rows: line written);
  - signal traps (rows 15 and HUP to the group, unchanged).
  - With the line deleted in the copy, row 16 wrote no line and printed `line 70: check: unbound variable`, so the line is load-bearing.
  - There are no pending traps to race: the PIPE trap ran before the EXIT trap on every path measured, so `final` was 141 when the line was written.
- **Does the `rm -rf` on line 95 remove what is still needed, or run before the lock?**
  - It runs after the lock is held (line 51) and after the trap is armed (line 76).
  - It touches only `ssn/data/`. `../ssnbler_check.sh` uses `../data/ssnbler/`, and the lock lives there.
  - `runs.log` is kept.
  - `results/sites.csv` (tracked) is a different path from `data/sites.csv`.
  - Holds.

## The enumeration (review-enumeration.md) at HEAD

| row | at HEAD |
|---|---|
| 1-3, 5, 7-10, 12, 13 | 80a022d does not touch these paths. They were not re-run, except that the signal traps were re-run below. |
| 4 + stale | holds: `exit=1 stage=server r_exit=none`, and only `runs.log` is left in data/. |
| 6 (a check fails) | holds with stderr intact. With stderr's reader gone: `exit=141` (finding 1). |
| 11 | holds: exit 0, `stage=done r_exit=0`, R's fields. |
| 14 | not re-run (round 6: `r_exit=1`, R's real status). |
| 15 | holds: 143, `r_exit=0`, R's fields. |
| HUP to the group mid-R | holds: 129, `r_exit=none`. |
| 16 | holds: 141, `exit=141 stage=subset r_exit=none`, lock released. |
| stdout's reader gone during R (cat, line 138) | exit 1, `stage=ssnbler r_exit=0`. This does not match the header's 141 (finding 1). |

Missing rows, measured:
- **stdout closed (`>&-`):** exit 1, `stage=sites r_exit=none`.
- **stderr's reader gone and the server version below the floor:** exit 141, `stage=server`.
- **stdout's reader gone before `ssn_sites.R` prints:** exit 1, `stage=sites`.
- **R fails after writing the `.ssn`:** exit 1, `r_exit=1`, and the `.ssn` is left (finding 2).

No log field is missing. A line was written and the lock released on every path above.

## The mechanism, and every place it reaches

Round 6 named it as a value read from a channel the code does not own alone, joined to its meaning by position.

| # | place | channel shared with | verdict |
|---|---|---|---|
| 1 | the six `$( )` in `on_exit` (lines 70-71) | bash 3.2's pending stdout buffer | holds: flushed on line 66. Measured with the PIPE trap, set -e and EBADF; restoring the bug reproduces it. |
| 2 | `$( )` in the body (lines 57, 85, 99, 113) | the same buffer | holds: the only builtin stdout write (line 86) ends the run on failure, by the PIPE trap or by set -e, before any later `$( )`. |
| 3 | `r_exit:` in build.log, found by line start | R's output | holds by construction: `printf '\nr_exit: …'`. Measured with no final newline (round 6, 11b). |
| 4 | `lines:`, `afv:`, `ssnbler:` (the first match) | R's output | holds: `ssn_build.R` prints each once. |
| 5 | fixed paths under data/ from earlier runs | earlier runs | holds: removed on line 95, after the lock is held. |
| 6 | `data/nechako.ssn` from this run | this run's failed checks | **defect** (finding 2). |
| 7 | the exit status, and the `exit=` field | a lost reader against a failed check | **defect** (finding 1): 141 and 1 each carry both causes. |
| 8 | `runs.log`, appended | every run, by design | holds: one line per run, a short `>>`. |
| 9 | the lock's pid file | a run between `mkdir` and the pid write | accepted (fwapg#63). |
| 10 | `../ssnbler_check.sh`'s handler `$(workers)` | the same buffer | holds, as round 6 found, and it is not changed on this branch. |

## Rest of the diff

`reference_rebuild.sh` was re-read. Its `^sites: ` gate reads a log in a fresh temp dir; its cut-line checks are pinned at a fixed sha. The README's run order was re-read, which feeds finding 2. Nothing found beyond rounds 1-6 and the two findings above.
