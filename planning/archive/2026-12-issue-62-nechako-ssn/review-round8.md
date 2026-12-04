# Code-check round 8 (#62): df3e4ed's fix, the enumeration at HEAD, and the mechanism's reach

## Checklist read

- `code-check-infra.md`: in full.
- `code-check-python.md`: in full.
- `code-check.md`: the prose of all fourteen H3s under `## Mechanisms`, with table rows and evidence blocks left out. Nothing outside Mechanisms was read in full (25 headings not read).
- `code-check-shell.md`: by heading. Read: "Two bash 3.2 traps under `set -u`", "A second `trap … EXIT` replaces the first", "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN", "`a && b || c` runs `c` when any step before the `||` fails", "`pipefail` fails `cmd | head -N | grep -q` on SIGPIPE", "A failed `cd` lets every later command run in the directory you were already in". About 112 other headings not read.
- `code-check-r.md`, `code-check-spatial.md`: index only. df3e4ed changes no R, SQL or spatial code. `ssn_build.R` was re-read in full because the handler's new `rm` depends on when it writes the object.

index, diff and changed files read from file. For the files df3e4ed did not touch, only the parts named below were read, not the whole diff again.

## How this round tested

I made a detached worktree at df3e4ed (`git worktree add --detach`) and removed it afterwards. Stubs on `PATH`:

- `psql`: server version 170000, or `STUB_V`. It prints one `check|t` per `-f` (or `check|f` under `STUB_CHECK=f`), and 5455 for the count.
- `ogr2ogr`: touches its output.
- `Rscript`: `ssn_sites.R` writes a CSV header and prints `sites: 23`. `ssn_build.R` prints `ssnbler:`, `lines:` and `afv:`. It then creates argument 5 (the `.ssn` path) with a file inside, can sleep (`STUB_SLEEP`), prints `result: ok` only when `STUB_R` is 0, and exits `STUB_R`.
- Some runs added a second `PATH` stub. It is an `rm` that sleeps 3 s only when called as `rm -rf data/nechako.ssn` alone, which is the handler's call and not line 100's list. It stands in for a slow child inside the handler.

The real `ssn_build.sh` ran under `/bin/bash` 3.2.57, with a dummy `DATABASE_URL`. To close stdout's reader, a Python launcher passed in the write end of a pipe whose read end it had already closed. No database was touched, and the checkout was not edited apart from this file.

## Findings

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:20-22. This is the reworded header from df3e4ed.
  - **The claim:** "so 1 alone does not say a check failed: the line's stage does."
  - **What was measured:** at HEAD, three different causes write the same runs.log fields:
    - stdout's reader gone before `ssn_sites.R` prints;
    - a site check that returns false;
    - `ssn_sites.R` failing.
    Each gives `rc 1` and `exit=1 stage=sites r_exit=none`, with the `lines:`, `afv:` and `ssnbler:` fields empty. The stage names where the run stopped, not why it stopped.
  - **Where the causes do separate:**
    - At `stage=ssnbler`, `r_exit` tells R's failure from a lost reader. A lost reader at `cat build.log` gives `r_exit=0`.
    - At `stage=subset` the only stdout write is a builtin (qa's `echo`), so a lost reader there gives 141.
    - The ambiguity is `stage=sites`, where the first write after the reader goes is a child's (`Rscript ssn_sites.R`).
  - **Where the cause is written:** stderr has it (`a check failed (above); no SSN object built`), and runs.log carries no cause.
  - **Round 7 had already measured this.** Its "missing rows" list has "stdout's reader gone before `ssn_sites.R` prints: exit 1, `stage=sites`", next to row 6 (`stage=sites`). So the new wording contradicts the measurement it was written from. `review-enumeration.md`'s Round 7 section repeats the claim ("the stage on the log line, not 1 alone, says whether a check failed").
  - **Fix, either of:**
    - Word it as measured: "so neither the status nor the log line says why a run stopped; stderr does".
    - Or give the line a cause, for example `qa` and the server and `max_lines` branches setting `why=check` before their `exit`, logged as `why=${why:-}`.
  - **Rule:** code-check.md "A proxy is not the property" (the stage stands in for the cause, and two causes give one value). Also code-check.md "A guard's scope, escape hatches, and remedies": the sentence was written over the population round 7 measured, and was not checked against it.

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:61-85, the handler and the signal traps. Rounds 1-7 did not reach this; df3e4ed's `rm` on line 71 sits inside it.
  - **The mechanism:**
    - `on_exit` ignores PIPE, but HUP, INT and TERM stay trapped as `final=N; exit` while the handler runs.
    - A signal that lands inside the handler runs that `exit` from within the EXIT trap. bash does not run the EXIT trap again, so the shell ends at once.
    - Nothing after that point runs: no runs.log line, no `rm -rf "$lock"` if it had not run yet, and no `exit "$final"`.
    - The process then exits with the `$?` the handler was entered with. That is 0 on every path that reaches the handler through a bare `exit` after a command that succeeded:
      - the HUP, INT and TERM traps (`final=N` is an assignment, status 0);
      - `qa` after its stderr `echo`;
      - the server-version branch;
      - the `max_lines` branch.
  - **Measured at HEAD** with the slow-`rm` stub, one TERM sent while the handler's `rm` of the `.ssn` ran:
    | first exit | rc | runs.log | lock | `nechako.ssn` |
    |---|---|---|---|---|
    | a site check returns false | **0** | no line | left | absent |
    | server below the floor (`STUB_V=140000`) | **0** | no line | left | absent |
    | INT to the script while R runs (`final=130`) | **0** | no line | left | absent |
    | TERM while line 100's `rm` ran, then the handler (`final=143`) | **0** | no line | left | absent |
    | R writes the `.ssn` and exits 1 (line 146's `exit`, `$?`=1) | 1 | no line | left | absent |
    | control: a site check returns false, no second signal | 1 | `exit=1 stage=sites` | gone | absent |
  - **Header claims this breaks:**
    - "Every other run appends one line" is false on these paths.
    - "exits 0 when the SSN object is built and every check passed" fails toward pass: a failed or signalled run exits 0 with no object. A caller's `./ssn_build.sh && …` proceeds.
  - **df3e4ed's sentence:** "A run that does not exit 0 leaves no nechako.ssn" also breaks when the signal lands before line 71. Before that line the handler has only builtins, so the window is microseconds. With a `sleep 2` put before line 71 in an instrumented copy (`STUB_R=1`), TERM during the sleep gave rc 1, no line, the lock left, and **`nechako.ssn` present**.
  - **How wide the window is:** the handler took 33-39 ms per run (timed in an instrumented copy; perl timestamps at its first and last line). df3e4ed's `rm -rf` of the object is one child in that window. A real `rm -rf` of 30 files of 200 kB took 8 ms. Before df3e4ed the window already held `rm -rf "$lock"` and the five `$( )`. So df3e4ed widened it and did not open it.
  - **When it happens:** a second Ctrl-C, or a HUP followed by a TERM as a terminal closes, that lands in those tens of milliseconds. That is rare. The outcome is the one the exit handling was built to prevent, and no log line records it.
  - **Fix:**
    - Make the handler's first line `trap '' PIPE HUP INT TERM`.
    - Measured in a copy with the same `sleep` before line 71:
      - TERM during the handler gives rc 1, `exit=1 stage=done r_exit=1`, the lock gone and the `.ssn` absent.
      - On a clean run, two TERMs in the handler give rc 0 and the `.ssn` present.
    - The cost: a handler blocked on `echo "$summary"` to a stopped reader could then only be killed with `kill -9`. The other way round:
      - write each trap's status into the `exit` (`trap 'final=143; exit 143' TERM`);
      - make every failure branch `exit 1` rather than a bare `exit`.
      A cut-short handler then still exits non-zero, though without a line.
    - `../ssnbler_check.sh` carries the same trap shape (`trap 'final=129; exit' HUP` and so on, lines 100-102). Its handler stops R before it returns, so its window is probably longer. Not measured here, and that script is not changed on this branch.
  - **Rule:** code-check.md "A guard that fails toward pass" (an interrupted, failed run exits 0). Also code-check-shell.md "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN": a signal that cuts the cleanup handler itself short, which is round 5's shape arriving through HUP, INT and TERM instead of PIPE.

## Primary task: df3e4ed itself

- **Can the new `rm -rf` remove an object a successful run built?**
  - `final=0` is set only on line 145, and `exit` follows on line 146 with nothing between them.
  - A signal landing between 145 and the handler sets `final` to 129, 130 or 143 and removes the object. The header covers that ("a run that does not exit 0 leaves no nechako.ssn"), and the brief accepts it.
  - A failed `cat build.log` (a lost reader) after a good R run also removes a good object, through `final=1`. That is the same accepted direction.
  - No path removes it while the run goes on to exit 0. Measured: a clean run gives rc 0 and the object present; R writing the object and exiting 1 gives rc 1 and the object absent.
- **Can it run when this process does not hold the lock?**
  - The EXIT trap is armed on line 81, after `mkdir` (44) and the pid write (52), so every path into `on_exit` came through the lock block.
  - Another run can be inside the lock at the same time only through a non-atomic acquire:
    - #63's empty-pid window (accepted);
    - a second case #63 does not name: two runs that both find a **dead** holder's lock both "take over". Measured: a lock holding a dead pid and two copies started together, with a 1 s pause injected before the pid write (the window #63's round 5 used). Both printed `taking over the lock of a run that is gone (pid 99999)` and both ran to `exit=0 stage=done`.
  - In either case one run's handler removes the other's object. Line 100 already removed it at start, so the consequence is not new.
  - #63's suggested fixes (a pid written by `mv`, an empty pid file treated as held) do not close the takeover case. Its body could name it. Accepted here under #63's class, not a finding against df3e4ed.
- **Is each statement in the reworded header (lines 16-25) true as measured?**
  - "Exits 2, logging nothing, when DATABASE_URL is unset or …": holds (`DATABASE_URL=` gave rc 2 and no line).
  - "Every other run appends one line …": holds when the handler completes. It fails when a signal lands in the handler (finding 2).
  - "exits 0 when the SSN object is built and every check passed": the forward direction holds. A failed or signalled run whose handler is cut short also exits 0 (finding 2).
  - "1 when anything failed …", and "129, 130 or 143": hold when the handler completes.
  - "1 or 141 when a reader of its output has gone (a closed tee, head)": holds. Row 16 at HEAD gave 141, and round 7 measured 1 through a child.
  - "so 1 alone does not say a check failed": true.
  - "the line's stage does": false (finding 1).
  - "A run that does not exit 0 leaves no nechako.ssn":
    - holds on every path whose handler gets past line 71 (B, D, row 15, row 16, the server and check rows measured);
    - fails only in finding 2's builtin window.
    - Read literally, it is also false for the exit-2 runs. `DATABASE_URL=` with an earlier good object in place gave rc 2 and the object present, because those runs exit before the trap is armed and leave whatever an earlier exit-0 run built.
    - That object is a good one, so this is not a finding. "A run that reaches the lock and does not exit 0 …" would be exact.
  - "a kill -9 leaves no line and a lock": true. It now also leaves this run's `nechako.ssn` if it lands after `ssn_assemble`, until the next run's line 100 removes it. That is accepted as outside the script, but the clause no longer lists everything a kill -9 leaves.

## The enumeration (review-enumeration.md) at HEAD

Re-run at df3e4ed:

| row | at HEAD |
|---|---|
| 11 | holds: rc 0, `exit=0 stage=done r_exit=0`, `.ssn` present, lock gone |
| R writes the `.ssn`, exits 1 | holds: rc 1, `stage=done r_exit=1`, `.ssn` absent |
| 15 | holds: rc 143, `stage=ssnbler r_exit=0`, `.ssn` absent |
| 16 (`\| head -1`) | rc 141 and `.ssn` absent hold. The stage reads `sites` here, against `subset` in the table, because this stub's `ssn_sites.R` prints the first line `head` reads, so the next write is qa's `echo` at `stage=sites`. This depends on the stub and is not a defect. |
| 4 (server below the floor) | holds: rc 1, `stage=server`; the `.ssn` of the earlier clean run is removed |
| 6 (a check fails) | holds: rc 1, `stage=sites`, and the line is the same as for a lost reader and for a failed `ssn_sites.R` (finding 1) |

Missing rows, measured:
- a signal inside the handler (finding 2's table);
- two runs taking over a dead holder's lock (above).

The Round 7 section's claim that the stage says whether a check failed is false (finding 1). The header claim the file opens with, "every exit the header names … matches the header", does not hold on finding 2's paths.

## The mechanism, and every place it reaches

Round 6 named it: a value read from a channel the code does not own alone, joined to its meaning by position. Round 7 added the exit status as a channel that carries two causes.

| # | place | channel shared with | verdict |
|---|---|---|---|
| 1 | the `$( )` in `on_exit` (lines 75-76) | bash 3.2's pending stdout buffer | holds: flushed on line 67; the new `rm` (line 71) is a child and writes nothing to the shell's stdout |
| 2 | `$( )` in the body (lines 58, 90, 104, 118) | the same buffer | holds (round 7) |
| 3 | `r_exit:` in build.log | R's output | holds by construction (`printf '\nr_exit: …'`) |
| 4 | `lines:`, `afv:`, `ssnbler:` | R's output | holds: printed once each |
| 5 | fixed paths under data/ from earlier runs | earlier runs | holds: line 100 |
| 6 | this run's `data/nechako.ssn` | this run's later failure | holds when the handler gets past line 71 (measured). It fails in a builtin-only window when a signal lands in the handler (finding 2). A good object removed on a signalled run is accepted. |
| 7 | the exit status | a lost reader against a failed check | accepted, and the header now says the status alone does not separate them |
| 8 | the runs.log `stage` field | the same two causes, plus a failed `ssn_sites.R` | **defect** (finding 1): at `stage=sites` three causes give one line, and the header says the stage separates them |
| 9 | the `$?` the EXIT trap is entered with | whatever ran before a bare `exit` (an `echo`, an assignment) | **defect** (finding 2): it reaches the process's exit status whenever a signal cuts the handler short, and it is 0 on the check, server, `max_lines` and signal paths |
| 10 | `runs.log`, appended | every run, by design | holds when the handler completes; no line on finding 2's paths |
| 11 | the lock's pid file | a run between `mkdir` and the pid write; two runs taking over one dead holder | accepted (fwapg#63). The takeover case is not named in #63 (measured above). |
| 12 | `data/sites.csv` left by a failed run, read by `ssn_data.R` | a failed run | holds: its rows come from wet's registry alone (`ssn_sites.R` reads no database), so a failed run's copy equals a good run's |
| 13 | `../ssnbler_check.sh`'s handler | the same buffer (round 6), and the same HUP/INT/TERM traps | the buffer holds (round 6). The trap shape matches finding 2, and was not measured there or changed on this branch. |

## Rest of the diff

`ssn_build.R` was re-read in full to place the handler's `rm`: `ssn_assemble` writes on line 116, `ssn_check` runs on line 128, `ssn_create_distmat` on line 129, and `result: ok` follows. Its `fail()` exits 1 after the object exists, which is the path df3e4ed now covers. `README.md`'s run order and data list were re-read: `ssn_data.R` reads `data/sites.csv` (row 12 above) and `ssn_compare.R` reads `data/nechako.ssn`. Nothing found beyond rounds 1-7 and the two findings above.

No defect was found in df3e4ed's code as such. The `rm` does what its comment says on every path where the handler runs to completion. Both findings are in what df3e4ed claims or sits inside: finding 1 is a false sentence df3e4ed wrote, and finding 2 is a pre-existing gap in the handler that df3e4ed's new promise depends on.
