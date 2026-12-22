# Task: SSNbler run lock and exit handler: an empty pid file reads as free, takeover races, per-checkout lock, signals in the handler (#63)


`extras/mainflow_tree/ssnbler_check.sh` and `extras/mainflow_tree/ssn/ssn_build.sh` carry the same `mkdir` + pid-file
lock, which exists because several large SSNbler networks in memory at once crashed a machine. The issue lists three
faults in it (an empty pid file reads as free; two runs can both take over a dead lock; it is per checkout) and two in
`ssnbler_check.sh`'s exit handling that `ssn_build.sh` already has fixed (signals inside the handler; QUIT untrapped).
Outcome: one machine-wide lock that cannot be taken twice or left behind, in one shared file, and the same exit handling
in both scripts. No comments on the issue; no other session holds it.

## Approach

**Replace the pid-file lock with a kernel lock** (`flock(2)`, through `perl`, which macOS and Debian/Ubuntu both have;
macOS has no `flock` command). A script opens the lock file on descriptor 9 and `perl` locks that descriptor. This
removes the faults rather than narrowing them:

| issue item | why it goes |
|---|---|
| empty pid file reads as free | the kernel decides; the pid in the file is only for the message |
| two runs take over a dead lock | there is no takeover: the kernel frees the lock when its last holder exits |
| per checkout | the file is `~/.cache/fwapg/ssnbler.lock` |

Probed while planning, under `/bin/bash` 3.2 on this Mac: the lock outlives the `perl` that took it, a second process is
refused, a child that inherited descriptor 9 keeps it held after the shell lets go, and an explicit unlock frees it even
with such a child alive.

## Decided at the gate

Mechanism, decided in the plan (Claude, 2026-12-22):

- **R and its workers inherit the lock.** After a `kill -9` of the script, a new run is refused until the orphaned R
  ends. Today it takes the lock over while that R still holds its memory.
- **The exit handler unlocks explicitly**, after `stop_run`, so a leftover `top` or `ps` cannot make the sweep's next run
  exit 2 and stop the sweep.
- **`$HOME/.cache`, not `$TMPDIR` or `/tmp`**: `TMPDIR` can differ between shells, and a cleaner that deletes the file in
  `/tmp` would let a second run lock a new one. Not covered, and said in the header: two users on one machine,
  containers, and checkouts still on the old scripts.
- **The lock file is never deleted**, for the same reason.
- **A lock that cannot be taken for any other reason** (no `perl`, no `HOME`, unwritable path) exits 2 with its own
  message, never "already running".
- **Two neighbours of the listed faults are included:** `ssnbler_sweep.sh:206` stops on 129, 130 and 143 and must also stop
  on the new 131; and `ssnbler_check.sh` exits 141, not `$final`, when its stdout reader has gone (probed on a toy with the
  same shape).
- **Not included:** a `runs.log` line from `ssnbler_check.sh` on a signal. It writes none today by design; its header will
  say so.

Nothing here needs an owner decision.

## Changed by the Plan review (`review-plan.md`)

- The handler stops this run's workers even when R has already died, before it frees the lock.
- Export-only and refused runs keep their status when the reader has gone, as a finished run does.
- A refusal after a `kill -9` says that the run is gone and something it started holds the lock.
- Cases added: the lock is still held while the handler works; no `HOME`; a lock file that cannot be opened.
- The real run takes the parallel path, to show with `lsof` that real R and its workers hold the lock, and the refused
  second start comes from a copy of the new scripts (the other checkout has the old ones).
- The sweep's header and README say that a run from any checkout can now stop a sweep between two names.

## Phase 1: Tests that show the faults

- [x] Add `extras/mainflow_tree/ssnbler_lock_test.sh`, in the style of `extras/pcic_crosswalk/review_test.sh`: copies the
      scripts into two temporary "checkouts", sets `HOME` to a temporary directory, puts stub `Rscript`, `ogrinfo`,
      `ogr2ogr` and `psql` first on `PATH`; no database, no SSNbler
- [x] Lock cases: simultaneous starts with a pause injected before the pid write (exactly one runs, the rest exit 2); two
      checkouts exclude each other; check and build exclude each other, both ways; after `kill -9` of the script a new
      run is refused while the stub R lives and runs once it is gone; a leftover child does not block the next run; no
      `perl` gives its own message and exit 2; `SSNBLER_EXPORT=only` still runs beside a held lock
- [x] Exit cases for both scripts: HUP, INT, QUIT, TERM give 129, 130, 131, 143, with R stopped and the lock free; a second
      signal while `stop_run` waits on an R that ignores TERM keeps the first status and still kills R; a closed stdout
      gives `$final`; the sweep stops on 131
- [x] Run it against the scripts as they are; record in `findings.md` which cases fail, including the two the issue says
      were not measured in `ssnbler_check.sh`

## Phase 2: The shared lock and the handlers

- [x] Add `extras/mainflow_tree/ssnbler_lock.sh`, sourced by both: `lock_take` (0 taken, 1 not, with the reason on stderr; writes pid, script
      and checkout for the message) and `lock_release`
- [x] `ssnbler_check.sh`: use it in place of lines 81-97; start the EXIT trap with `trap '' PIPE HUP INT QUIT TERM`; add
      `trap 'final=131; exit' QUIT`; `trap : PIPE` from the start; correct the header (131, machine-wide lock, no
      line on a signal)
- [x] `ssn_build.sh`: use it in place of lines 77-90; `lock_release` where the handler removes the lock, still after the
      `nechako.ssn` removal; correct the header (`kill -9` no longer leaves a lock to take over)
- [x] `ssnbler_sweep.sh`: stop on 131
- [x] All Phase 1 cases pass under `/bin/bash` 3.2

## Phase 3: Prove it

- [x] Mutation table in `findings.md`: undo each fix alone (the lock call, the explicit unlock, the signal ignore, the QUIT
      trap, the PIPE ignore, 131 in the sweep) and show its case fails
- [x] The same tests on Linux, in a container (the GDAL Ubuntu image, which has `perl` and `ps` and is native here)
- [x] One real run: `ssnbler_check.sh` with `SSNBLER_EXPORT=0 SSNBLER_PARALLEL=1` on a small group's existing GeoPackage and the pinned SSNbler
      fork, same result line as before; `lsof` shows R and its
      workers on the lock file; a second start from a copy of the scripts is refused, naming the holder
- [x] One real `ssn_build.sh` run, if the local database holds the tree and area (it rewrites its two `fwapg.mainflow_tree_ssn_*`
      tables); if it does not, say so in the PR

## Phase 4: Documentation

- [x] `extras/mainflow_tree/README.md` (exit statuses, one run at a time per machine, needs `perl`, how to run the tests) and
      `extras/mainflow_tree/ssn/README.md` (the shared lock)
- [x] Re-read every changed header claim against a measured case

## Owed at the end (reported, done after merge)

- [ ] Mark issue 63 done by hand once the pull request is merged, with a comment naming it (a merge into `newgraph` does not do it)

## Validation

- [x] `ssnbler_lock_test.sh` passes on macOS and Linux
- [x] `/code-check branch`, three rounds at least: six run, ended on an enumeration (`review-verdict.md`)
- [x] PWF checkboxes match landed work
- [x] `/planning-archive`, then `/gh-pr-push` with `--base newgraph`

Branch: `63-ssnbler-run-lock-and-exit-handler-an-emp`, from `origin/newgraph`. A Plan-agent review runs beside Phase 1.

