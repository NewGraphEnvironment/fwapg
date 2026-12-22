## Checklist read

- `code-check-infra.md`: in full.
- `code-check-python.md`: in full.
- `code-check-shell.md`: 26 headings read (evidence blocks skipped), 51 not. Read: "Two bash 3.2 traps under `set -u`", "Quoting", "Heredoc precedence in pipelines", "Paths", "Parallel writers sharing one output file interleave mid-record", "`mktemp` template needs enough X's, and a failed `mktemp` leaves an empty var", "BSD vs GNU sed/grep portability (macOS hits this constantly)", "On this Mac `stat` and `date` are GNU, so the same flag letter means something else", "`&` binds to the whole `&&` list, so assignments never reach the parent", "A value validated with one numeric grammar and consumed with another", "`wait` with no argument waits for every background job in the shell", "`if ! cmd; then rc=$?` captures the negation, not the command", "A `pgrep -f` waiter matches a waiter's command line, so it never exits", "`timeout` is GNU coreutils — a portable deadline", "A verification command can be shadowed by a shell function or alias", "A second `trap … EXIT` replaces the first", "A `local` statement cannot read a variable it is assigning in the same statement", "`grep -c` prints the count AND exits 1 when it is zero", "`exit` inside a loop condition ends the shell, not the test", "A failed `cd` lets every later command run in the directory you were already in", "An apostrophe in a comment inside a single-quoted program closes the program", "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN", "`for x in $(cmd | grep … || true)` hides a failing `cmd`", "A sed/awk range can run to EOF", "`a && b || c` runs `c` when any step before the `||` fails", "`pipefail` fails `cmd | head -N | grep -q` on SIGPIPE".
- `code-check.md`: 18 headings read, 21 not. Read: the prose of the 14 under "Mechanisms" (table rows and evidence blocks skipped), "Do not edit files a long test run is reading", "Documentation Staleness", "An ordered dispatch makes severity ordering load-bearing, and nothing enforces it", "An assertion that matches an interpolated value cannot see the claim around it".
- `code-check-r.md`: 0 headings read, 137 not. The branch changes no R.
- `code-check-spatial.md`: 0 headings read, 101 not.

index, diff and changed files read from file

## Findings

Round 5's fixes hold in every run below. The walk from the line that starts R found one older way to record a result R never gave.

- **[severity: fragile]** extras/mainflow_tree/ssnbler_check.sh:179, read at 278-281 — When an earlier run's `<name>.log` is there and cannot be written (a run under another account, or a copy with read-only files), the redirect fails, R never starts, and the background job ends with status 1. That is also R's status for node errors, and the old log still holds a result line, so `final` becomes 1 and the old numbers go into `runs.log` as this run's.
  - Run on 3.2 and 5.3 with a read-only `n1.log` from an earlier run: no R, "Permission denied" on stderr, exit 1, and a line with today's date, this GeoPackage's md5 and the old `node errors: 7  outlets: 3`. The header gives 5 for "no result", and lines 43-45 say an unforeseen failure "reads as 5, never as a plausible 0 or 1".
  - The sweep's own `last_exit` reads that line as exit 1, so the name counts as done and is not run again.
  - `rm -f "$log"` just before line 179 closes it: on both shells the same start then runs R and exits 0 with R's own result. `ssn_build.sh` already removes its `build.log` this way (line 114).
  - It needs an unwritable log. With no log there, or a directory in its place, the run exits 5 as it should. The code is older than the branch; round 3 reworded the comment at 43-45, and no round changed line 179.
  - **Rule:** code-check.md "A wrapper's exit is not the work"

## Round 5's fixes

- **Suite, unmodified:** 183 of 183 on `/bin/bash` 3.2 and with every script under bash 5.3.9, run side by side.
- **Each fix undone alone** (the suite's stand-ins, helpers and its last three sections, 10 cases, both shells):

| undone | 3.2 | 5.3 |
|---|---|---|
| nothing | 10 of 10 | 10 of 10 |
| `\|\| true` after the summary | the log line after a failed `date` | the same |
| `\|\| echo '? ?'` | the same case, for the name in field 3 | the same |
| `\|\| true` after `sleep 3` | exit 5, and no line | the same |
| `\|\| true` after both `sleep 1` | nothing | nothing |
| `\|\| true` after `uname` | nothing | nothing |

  The last two have no case in the suite. The runs in table 1 cover them.
- **A signal to the group while R runs** (one run each per shell): HUP, INT, QUIT and TERM still end it with 129, 130, 131 and 143, no line, R gone, the lock free. The added `|| true` does not swallow the traps.
- **The stand-in's INT trap:** its loop, INT to its group once the trap is set, survived 0 of 300 on 3.2 and 0 of 100 on 5.3; without the trap, 5 of 100 on 3.2.

## Table 1: every command from the line that starts R to the end (46 rows)

"Run" means made to fail (exit 1, and for most also killed) on 3.2 and 5.3, with stand-ins. Where a run went on, R was gone and the lock free at the end. "Read" is by reading only.

| # | line | command | when it fails |
|---|---|---|---|
| 1 | 179 | `Rscript … > "$log" &` | R missing: 5, one line (run). The log cannot be opened: **the finding**, else 5, one line (run) |
| 2 | 180 | `pid=$!` | cannot fail |
| 3 | 188 | `uname` | guarded (run). On macOS the sampler then takes the Linux way and finds nothing: 4, one line |
| 4 | 189, 203, 214 | three function definitions | cannot fail |
| 5 | 190, 204 | tests of `$os` | in an `if` |
| 6 | 191 | `top` | status unused; no sample, three in a row give 4, one line (run) |
| 7 | 193-197 | `cat`, `awk` over `/proc` | the same (run, as row 3) |
| 8 | 205 | `sysctl` | guarded: 100 (run) |
| 9 | 207-208 | `awk` over `/proc/meminfo` | guarded: 100 (read) |
| 10 | 215-231 | `awk` in `sample` | guarded at 240: `ERR` (run) |
| 11 | 232 | `ps` in `sample` | status unused; `ERR` (run) |
| 12 | 235 | `cap_kb` | cannot fail: the cap is checked at 68 |
| 13 | 236-238 | three assignments | cannot fail |
| 14 | 239 | `kill -0` | the loop's condition |
| 15 | 240 | `kb=$(sample \|\| echo ERR)` | guarded (run); see the note on `$( )` |
| 16 | 241 | the tests of `$kb` | in an `if` |
| 17 | 243 | `kill -0 … \|\| break` | guarded |
| 18 | 244-247 | count, test, assignment, `break` | cannot fail, or in an `if` |
| 19 | 249 | `sleep 1` | guarded (run, as part of rows 6 and 11, and undone in round 5) |
| 20 | 250, 252 | `continue`, assignment | cannot fail |
| 21 | 253 | `[ … ] && peak=$kb` | a false test in an `&&` list does not end the run |
| 22 | 254-256 | the cap: test, assignment, `break` | cannot fail, or in an `if` |
| 23 | 259 | `level=$(memory_available)` | always 0 (run); see the note on `$( )` |
| 24 | 260-262 | the floor: test, assignment, `break` | in an `if`; not a number reads as false |
| 25 | 264 | `sleep 3` | guarded (run) |
| 26 | 266-267 | test, `case` | cannot fail |
| 27 | 268 | `echo "$killed" >> "$log"` | guarded |
| 28 | 116 | `stop_run`: `echo > /dev/null` | ends the run only where `/dev/null` cannot be opened (read) |
| 29 | 117 | `jobs -p` | not reached from 269, where `pid` is set; guarded in the handler |
| 30 | 118, 105 | `set -- $pid $(workers)`, its `ps` and `awk` | status unused (run) |
| 31 | 119 | test | guarded |
| 32 | 120 | `kill` | guarded |
| 33 | 122 | tests, `kill -0`, `workers` | an `\|\|` list |
| 34 | 123 | `sleep 1` | guarded; R that ignores TERM is then killed after about a second, not 10: 3, one line (run) |
| 35 | 125 | `kill -9` | guarded |
| 36 | 271-273 | `r_rc=0`, `wait`, `pid=""` | `wait` guarded |
| 37 | 277-278 | tests, `grep -q` for the result | in an `if`: 5, one line (run) |
| 38 | 280-281 | tests, `grep -q` for the area line, `final=$r_rc` | in an `if`: 5 (read) |
| 39 | 283-284 | test, `grep -q` for the area failure, `final=6` | in an `if`: 5 (read) |
| 40 | 288, 290, 292 | `grep` | guarded: its field reads `?` (run) |
| 41 | 289, 291, 293 | `grep`, `head`, `sed` or `tr` | the same (run) |
| 42 | 297 | the first `date` | guarded: `? ?` (run) |
| 43 | 297 | `awk`, the second `date` | guarded: an empty `peak_gb=`, a negative `minutes=` (run) |
| 44 | 299 | the append | guarded: no line, a message, the status kept (run) |
| 45 | 300 | `echo "$summary"` | guarded (suite) |
| 46 | 301, 136, 130-132, `ssnbler_lock.sh` 75-79 and 23 | `exit`, the handler, `cleanup`, `lock_release`, `perl` | guarded by `cleanup \|\| true`; `perl` failing: 0, one line, the lock free (run) |

No command that fails ends the run without its line. But for row 1, the header sentence on `runs.log` and the exit statuses hold in all of them.

**Note on `$( )`.** The guards at 240 and 288-293 are inside the `$( )`, so they do not cover its own shell being killed, or not starting. No user is likely to meet either, and neither loses a run or leaves R loose, so this is not a finding:

- Its shell killed at 240 or 259 (run): 5, no line, which "on a signal while R runs" describes. PIPE to the group does this when it lands during a sample (1 of 10 runs; in the other 9 it landed in the sleep, and the run exits 5 with a line). Killed at 288, 289 or 293 (run), a moment after R has ended: R's status, no line.
- No process can be started (run, with a limit of one): bash itself ends the script with 127, 128, 129 or 254, and no line. In one of the four runs R outlived the script and held the lock, as the lock is meant to work.

## Table 2: claims round 5's fixes wrote or changed (16)

| # | file:line | claim | how checked | verdict |
|---|---|---|---|---|
| 1 | ssnbler_check.sh:24-25 | the result goes on one line in `runs.log` | run: table 1 | holds; the finding is about what the line says |
| 2 | ssnbler_check.sh:25-26 | a run that ends before R starts, or on a signal while R runs, writes none | run: four signals to the group, both shells; suite | holds |
| 3 | README.md:290-292 | it puts the result on one line, with the fields named | run | holds |
| 4 | ssnbler_check.sh:294 | the line is written even where a tool in it fails | run: each `date`, both, and `awk` | holds |
| 5 | ssnbler_check.sh:294-295 | `? ?` keeps the name in field 3 | run | holds |
| 6 | ssnbler_check.sh:295 | the sweep reads the name there | read: ssnbler_sweep.sh:173, 227, 236, 265 | holds |
| 7 | ssnbler_lock_test.sh:37 | bash can outlive INT when a child ends in the same moment | run: 5 of 100 | holds |
| 8 | ssnbler_lock_test.sh:468 | the case checks the name in field 3 | the fix undone: it fails | holds |
| 9 | ssnbler_lock_test.sh:472 | a tool that fails while R runs does not end the run without its line | run; the `sleep 3` fix undone: it fails | holds |
| 10 | findings.md, "Each fix undone alone" | 21 changes | counted: 21 rows | holds |
| 11 | the same | 183 of 183, and under bash 5.3 | suite on 3.2 and 5.3 | holds; Linux not re-run |
| 12 | the same, the `? ?` row | the name is not in field 3 | the fix undone, both shells | holds |
| 13 | the same, the `sleep` row | exit 5 and no line | the fix undone, both shells | holds |
| 14 | the same, the `\|\| true` row (older, its line changed) | a `date` that fails after R: no line | the fix undone, both shells | holds |
| 15 | progress.md, "Review" | round 5: 3 findings, 330 cells, R gone and the lock free in each | read against `review-round5.md` | holds |
| 16 | the same | 183 cases; 21 changes undone on both platforms | suite; 3 of the 21 run here | consistent; Linux not re-run |

None is false: 15 hold, and 1 (row 16) is consistent but was checked only in part.

Not run in this round: Linux, real R, SSNbler or a database.

## Checked, no finding

- A line that starts `? ?` sorts after every dated line in the C locale and before them in a UTF-8 one, so the sweep's `report`, which takes the last by date, can prefer it to a later run or pass it over. It needs a failed `date` and a second run of the same name.
- The machine's real lock file had the same time and size after this round's runs as before them.
- The lines round 5's commit added, searched by kind: home paths, addresses, ports, host names, credentials, machine sizes, issue references to other repositories. Nothing found.
