# Findings — SSNbler run lock and exit handler: an empty pid file reads as free, takeover races, per-checkout lock, signals in the handler (#63)

## Issue context

The SSNbler run lock that `extras/mainflow_tree/ssnbler_check.sh` takes, and that `extras/mainflow_tree/ssn/ssn_build.sh` shares (#62), has three limits, measured in #62's code review (rounds 5 and 8). Its exit handling has two more, which #62 fixed in `ssn_build.sh` only.

- **An empty pid file reads as a dead holder.** A run is in that state between its `mkdir` of the lock and its pid write. With a 1 s pause injected there, two runs started together both got past the lock. In the reverse timing (the holder exits between the second run's `mkdir` and its pid write) the second run's `echo $$ > pid` fails before its exit handler is armed. The window is milliseconds.
- **Two runs can both take over a dead holder's lock.** Each one reads the dead pid, removes the lock and recreates it. With a 1 s pause injected before the pid write, both runs completed (round 8). A fix written only for the empty-pid case does not close this one.
- **The lock is per checkout.** It lives under the untracked `extras/mainflow_tree/data/ssnbler/`, so runs in two worktrees do not exclude each other, though the reason for the lock (several large SSNbler networks in memory at once) is machine-wide.
- **The HUP, INT and TERM traps stay armed inside the EXIT handler.** A signal that lands in the handler runs its trap's `exit` there, and bash ends at once: no `runs.log` line, the lock left, and the exit status the handler was entered with, which is 0 after a bare `exit`. Measured in `ssn_build.sh` (round 8), and fixed there by starting the handler with `trap '' PIPE HUP INT TERM`. `ssnbler_check.sh`'s `cleanup` has the same trap shape and was not measured. Its window is wider, because `stop_run` can wait up to 10 s for R and the workers to stop.
- **QUIT is not trapped.** Ctrl-\\ (QUIT) to the process group while R runs kills the shell without running the EXIT handler: no line, and the lock left. Measured in `ssn_build.sh` (round 9), and fixed there with `trap 'final=131; exit' QUIT` and QUIT in the handler's ignore list. `ssnbler_check.sh` traps the same signals and was not measured.

Both scripts carry the same lock block, so a fix belongs in both at once: for example, write the pid to a temporary file and `mv` it into the lock directory (or treat an empty pid file younger than a few seconds as held), make the takeover itself atomic (rename the dead lock away and take it only when the rename succeeds), keep the lock in a path every checkout shares, trap QUIT, and ignore the signals at the top of `ssnbler_check.sh`'s exit trap.

Found while reviewing #62; not blocking it.

