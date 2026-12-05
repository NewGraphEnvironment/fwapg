# Code-check round 9 (#62): 360cafa's fix, the claim table, and the exit paths at HEAD

## Checklist read

- `code-check-infra.md`: in full.
- `code-check-python.md`: in full.
- `code-check.md`: the prose of all fourteen H3s under `## Mechanisms`, with table rows and evidence blocks left out. Nothing outside Mechanisms was read (25 headings not read).
- `code-check-shell.md`: by heading. Read: "Two bash 3.2 traps under `set -u`", "A second `trap … EXIT` replaces the first", "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN", "`a && b || c` runs `c` when any step before the `||` fails", "`pipefail` fails `cmd | head -N | grep -q` on SIGPIPE", and the sections that follow the RETURN rule in the file. About 110 other headings not read.
- `code-check-r.md`, `code-check-spatial.md`: index only. 360cafa changes no R, SQL or spatial code.

index, diff and changed files read from file. For the files 360cafa does not touch, only `ssn_sites.R`, the head of `ssn_build.R`, `sql/ssn_subset.sql`'s temp table, and the README and findings passages the comments cite were re-read.

## How this round tested

I made a detached worktree at 360cafa (`git worktree add --detach`) and removed it afterwards. The real `ssn_build.sh` ran under `/bin/bash` 3.2.57 with a dummy `DATABASE_URL`. These stubs were on `PATH`, all in my own scratch directory:

- `psql`: prints server version 170000 (or `STUB_V`), one `check|t` per `-f` (or `check|f`), and 5455 for the count.
- `ogr2ogr`: touches its output.
- `Rscript`: `ssn_sites.R` writes the CSV header and prints `sites: 23`. `ssn_build.R` prints `ssnbler:`, `lines:` and `afv:`, creates argument 5 (the `.ssn`) with a file in it, writes its pid, sleeps `STUB_SLEEP`, prints `result: ok` when `STUB_R` is 0, and exits `STUB_R`.
- Some runs also had:
  - a slow `rm` that touches a marker and sleeps 3 s, only when called as `rm -rf data/nechako.ssn` (the handler's call);
  - a `date` that fails, or sleeps 2 s once, on `+%s` only (line 60's call).
- Group signals were sent from a Python launcher that starts the script in its own session (`start_new_session=True`).

No database was touched. The checkout was not edited apart from this file.

## Findings

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:55-60 and 86. The claim table's row 55-57 is not true as written.
  - **The claim:** line 55 says "From here every exit, set -e's included, goes through the EXIT handler". The claim table's evidence cell for 55-57 reads "the EXIT trap armed at 86 with only definitions between".
  - **What sits between:** line 60, `start=$(date +%s)`, is a command and not a definition. More to the point, the lock is held from line 45 (or the takeover at 51-53), and no trap of any kind is armed until lines 86-90.
  - **Measured at HEAD:**
    | fault | rc | runs.log | lock |
    |---|---|---|---|
    | `date +%s` fails at line 60 | 1 | no line | held, pid of the dead run |
    | TERM to the script during line 60 (window widened by a 2 s `date`) | 143 | no line | held |
  - **Header claim this breaks:** lines 17-18 say "Every other run appends one line". A signal between the lock and line 86 is not in the accepted list, which names only `kill -9` and a filesystem fault before the trap is armed. The outcome is the `kill -9` one: no line, and a lock the next run takes over.
  - **How wide the window is:** the real window is one `date` fork plus a few builtins, a few milliseconds at the start of a run that takes minutes, so it is very unlikely to be hit. This is a finding because the claim table is what ends the loop, and the evidence cell says something the script does not do.
  - **Fix, either of:**
    - Arm the EXIT, HUP, INT, TERM and PIPE traps before `mkdir "$lock"`, behind a flag (`held=1` after line 53). The handler then exits 2 with no line and leaves the lock alone while `held` is unset. That is the shell rule's own prescription.
    - Or narrow the comment to "Once the trap below is armed, every exit …", move `start=$(date +%s)` below line 90, name the window beside `kill -9` in the header, and correct the table cell.
  - **Rule:** code-check-shell.md "A second `trap … EXIT` replaces the first" (its "Arm it before the thing it cleans up exists": the lock is created at 45 and the trap armed at 86). Also code-check.md "A guard that fails toward pass", whose "Where the guard sits" paragraph says to execute a comment's property over the population it quantifies over.

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:77-79. 360cafa added the parenthetical "(137 when R was killed)".
  - **What was measured:** 137 is what SIGKILL gives (128 + 9). Round 6 measured only SIGKILL.
    - R killed with TERM alone, while the script waits on it: rc 1, `exit=1 stage=done r_exit=143`, `.ssn` absent.
    - R killed with SIGKILL: `r_exit=137`.
  - **Why it matters:** "killed" in general does not give 137. A reader who takes 137 as the sign that R was killed will read `r_exit=143` (R killed by TERM) as something else.
  - **Fix:** "(128 + the signal when R was killed: 137 for SIGKILL, 143 for TERM)", or "(137 when R was killed with SIGKILL, as an out-of-memory kill is)".
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies" ("Compression runs both ways": a measurement of one signal widened to every kill).

- **[severity: fragile]** extras/mainflow_tree/ssn/ssn_build.sh:17-20 and 86-90. Signals other than HUP, INT, TERM and PIPE are not trapped. This was there before 360cafa. It is the mechanism round 4 found for HUP, one signal over.
  - **Measured at HEAD,** with the process group signalled while R runs:
    | signal | process status | runs.log | lock |
    |---|---|---|---|
    | QUIT (Ctrl-\ at a terminal) | killed by signal 3 | **no line** | **held** |
    | USR1 | killed by signal 30 | `exit=1 stage=ssnbler` | released |
    | ALRM | killed by signal 14 | `exit=1 stage=ssnbler` | released |
  - **What each case shows:**
    - QUIT never reaches the EXIT handler. Non-interactive bash dies on it with the default action.
    - The terminating signals bash does handle run the handler, which logs `exit=1`, and bash then re-raises the signal. So the status is 128+n, which the header does not list, and the line disagrees with it. That is round 4's HUP finding.
    - Round 4 also measured that with the signal untrapped, a signal sent to the shell alone does not wait for R, so the handler removes the lock while R runs. That follows here for USR1 and the rest. It was not re-measured for them, because they are not sent by accident.
  - **The realistic one is QUIT,** a keystroke next to Ctrl-C. It leaves no line and a lock the next run takes over. "Every other run appends one line" is false for it, and the accepted list names only `kill -9`.
  - **Fix, either of:**
    - Add `trap 'final=131; exit' QUIT`, and QUIT to the handler's `trap ''` list, and name 131 in the header.
    - Or narrow the header to say that any other signal, like `kill -9`, may leave no line or a status not listed here.
  - `../ssnbler_check.sh` (lines 100-102) has the same trap list. Not measured there, and out of scope on this branch.
  - **Rule:** code-check.md "A guard's scope, escape hatches, and remedies" ("Every other run" is a universal quantifier; executed over the signals, it fails for QUIT). The fact that QUIT skips the EXIT trap in a non-interactive bash is not in code-check-shell.md "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN", which names SIGTERM, SIGHUP and SIGINT. It is a candidate addition there.

## Primary task 1: 360cafa itself

**No defect was found inside 360cafa's code change.** `trap '' PIPE HUP INT TERM` at the head of `on_exit` does what its comment says on every path tried.

| case | rc | runs.log | lock | `nechako.ssn` |
|---|---|---|---|---|
| failed site check, TERM to the script while the handler's `rm` of the `.ssn` runs | 1 | `exit=1 stage=sites r_exit=none` | released | absent |
| R writes the `.ssn` and exits 1, then TERM and HUP to the script in the handler | 1 | `exit=1 stage=done r_exit=1` | released | absent |
| R writes the `.ssn` and exits 1, then INT, TERM and HUP **to the process group** in the handler | 1 | `exit=1 stage=done r_exit=1` | released | absent |
| TERM, HUP and INT all sent to the script alone while R runs, so all are pending when R returns | 129 | `exit=129 stage=ssnbler r_exit=0` | released | absent |
| TERM alone to the script while R runs (row 15) | 143 | `exit=143 stage=ssnbler r_exit=0` | released | absent |

What these runs answer:

- **Children the handler starts.** The handler's children (`rm`, `grep`, `head`, `date`) inherit the ignored dispositions. In the process-group row, the slow `rm` and its `sleep` were not killed, and the handler ran to the end in 2.7 s. Before 360cafa the same group signal would also have killed the handler's `rm`. So inheriting the ignore helps here.
- **What the ignore costs.** Once in the handler, the run can be stopped only by `kill -9`. The only places it can block are the two `echo "$summary"` writes, which come after the lock is removed (line 76). Line 83's write blocks only on a live reader that has stopped reading with a full pipe buffer, and closing that reader (quitting `less`) unblocks it through the ignored PIPE. A hung `rm -rf` on a stuck filesystem is the only other case. Round 8 named this cost. It is not a defect.
- **Signals still armed when the handler starts.** Before line 68 the handler runs only `local summary r` (line 64), a builtin. Signals already pending when the handler is entered are handled by the first trap that runs. The rest are discarded once line 68 ignores them: three pending signals gave one line and rc 129. A second signal landing within the microseconds between a signal trap's `exit` and line 68 could still run its own trap. That window could not be timed and is not reported.
- **"the status the handler came in with" (line 67).** Round 8 measured both directions (0 and 1). The handler has no `exit` without an argument left that could reach it.

360cafa's comments, checked:

| line | verdict |
|---|---|
| 21-22 | holds |
| 22-23 | holds |
| 25-26 | holds |
| 55-57 | the added "(0) or a signal trap below set it" holds; "From here" does not (finding 1) |
| 65-67 | holds. "the lock held" is the worst case: true for a signal before line 76, and after it the lock is already gone |
| 77-79 | "(137 when R was killed)" holds for SIGKILL only (finding 2) |
| 107 | holds |

## Primary task 2: the claim table ("Every claim in ssn_build.sh's comments, at round 8's fix")

Every line number in the table matches HEAD. Verdict per row:

| line | verdict | note |
|---|---|---|
| 10-14 | holds | wet floor at `ssn_sites.R:16`; fork pinned in `../README.md`; PG 15 check at line 110; `ssn_edges` from `sql/ssn_subset.sql:40`; the data/ list matches the stub run. runs.log is named at line 17, not here. |
| 16-17 | holds | |
| 17-18 | **false at the edges** | not true for a signal or a failed `date` between the lock and line 86 (finding 1), or for QUIT (finding 3). True for every other path measured. |
| 18-20 | holds | |
| 20 | holds | re-run: group HUP 129, INT 130, TERM 143 |
| 20-21 | holds, with a gap | re-run: `\| head -1` gives 141. Another terminating signal gives 128+n, which is not listed (finding 3). |
| 21-22 | holds | |
| 22-23 | holds | line 75 runs before line 82 on every path that logs a line |
| 23-24 | holds | the pending-signal runs logged `r_exit=0`, so R finished first |
| 25-26 | holds | by reading. The orphaned R keeps running after the shell is killed, which "a lock the next run takes over" implies (accepted). |
| 30-31 | holds | `../README.md:337` "on the fork, 17-18 GB at 21,700"; 5,455 lines in README:34 and findings:55 |
| 40-42 | holds | `../ssnbler_check.sh` exists at HEAD and takes the same lock path |
| 55-57 | **false** | the evidence cell's "only definitions between" is wrong: line 60 runs `date`, and nothing traps lines 53-85 (finding 1). The rest of the cell (the handler ignores signals, so its `exit "$final"` is reached) holds. |
| 61 | holds | |
| 65-67 | holds | measured above |
| 69-70 | holds | round 6's repro; not re-run |
| 72-74 | holds | `ssn_build.R:116` assembles, 128 checks, 129 builds the distance matrices; line 75 runs before line 76 |
| 77-79 | **partly false** | 137 only for SIGKILL; TERM gives 143 (finding 2) |
| 92 | holds | `name\|` fails `grep -qv '\|t$'` |
| 103-104 | holds | |
| 107 | holds | |
| 116 | holds | round 2's test |
| 120 | holds | `ssn_subset.sql:21` creates the temp `ssn_tree_nodes`, which `ssn_subset_qa.sql:23` reads, in one `psql` |
| 133-134 | holds | findings:65 |
| 145-146 | holds | re-run (pending-signal and row-15 runs) |

**Comment lines the table misses:** 4-6 (what the script builds, and "See README.md") and 8 (the usage line `./ssn_build.sh`). Both hold: the script takes no arguments, and README.md exists. Every other comment line (10-26, 30-31, 40-42, 55-57, 61, 65-67, 69-70, 72-74, 77-79, 92, 103-104, 107, 116, 120, 133-134, 145-146) is covered.

**So not every row holds.** Rows 17-18, 55-57 and 77-79 need the fixes above. The loop does not end on this table as it stands.

## Primary task 3: exit-path rows at HEAD

| row | at HEAD |
|---|---|
| 11 (clean) | holds: rc 0, `exit=0 stage=done r_exit=0`, lock released, `.ssn` present |
| R writes the `.ssn` and exits 1 | holds: rc 1, `stage=done r_exit=1`, `.ssn` absent |
| 4 (server below the floor) | holds: rc 1, `stage=server`, the earlier clean run's `.ssn` removed |
| 6 (a check fails) | holds: rc 1, `stage=sites` |
| 13 (group HUP while R runs) | holds: rc 129. `r_exit=none`, because the stub R is a bash script and dies of the signal. |
| 14 (group INT while R runs) | rc 130. `r_exit=none`, against the table's `r_exit=1`: the real R catches INT and returns 1, and the stub does not. This depends on the stub. |
| 15 (TERM to the script alone while R runs) | holds: rc 143, `r_exit=0`, `.ssn` absent |
| 16 (`\| head -1`) | holds: rc 141, lock released. The stage reads `sites` here, because of the stub, as round 8 found. |
| round 8's "TERM in the handler" rows | hold (task 1's table) |

New rows measured: pending signals at the handler's entry, a group signal in the handler, R killed by TERM, the pre-trap window (finding 1), and QUIT, USR1 and ALRM (finding 3).

## Primary task 4: the rest of the diff

- `ssn_sites.R` and the head of `ssn_build.R` were re-read.
- `ssn_build.R` takes four trailing arguments (edges, sites, lsn, ssn), and line 147 passes them in that order.
- Nothing new was found beyond the three findings. The R, SQL and reference files were not re-read in full this round. Rounds 1-8 covered them.
