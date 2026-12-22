# The machine's SSNbler run lock, sourced by ssnbler_check.sh and ssn/ssn_build.sh
# (NewGraphEnvironment/fwapg#63; tests in ssnbler_lock_test.sh). One run at a time:
# several large networks in memory at once crashed a machine (fwapg#2).
#
# It is a kernel lock (flock) on descriptor 9, taken through perl because macOS has
# no flock command. What a run starts inherits the descriptor, so the lock is held
# until the run releases it or the last of those processes is gone: a run killed
# with -9 leaves nothing to clean up, and its R, if that lives on, still keeps the
# next run out. The pid in the file is for the message only. The file is never
# removed: a second run could then lock a new one beside it.
#
# One file per HOME, whichever checkout a run starts from. Not covered: runs by
# another user, in a container with its own HOME, from a checkout older than this
# file, or of ssnbler_check.R or ssn/ssn_build.R by hand, without these scripts.

lock_file=${HOME:-}/.cache/fwapg/ssnbler.lock
lock_held=""

# <LOCK_EX|LOCK_UN>: 0 done, 75 another process holds it, anything else an error
lock_flock() {
  # LC_ALL: a locale the machine lacks makes perl warn, and a warning to a reader that
  # has gone would end it
  LC_ALL=C perl -e 'use Fcntl ":flock"; use Errno "EWOULDBLOCK";
    open(my $f, ">>&=", 9) or die "descriptor 9: $!\n";
    exit 0 if flock($f, $ARGV[0] eq "LOCK_UN" ? LOCK_UN : LOCK_EX | LOCK_NB);
    exit 75 if $! == EWOULDBLOCK;
    die "flock: $!\n"' "$1"
}

# to stderr, whether or not anyone still reads it
lock_say() {
  (trap '' PIPE; echo "$1" >&3) 3>&2 2> /dev/null || true
}

# Take the lock, or say why not and return 1
lock_take() {
  local rc=0 pid="" what=""
  [ -n "${HOME:-}" ] || { lock_say "cannot take the lock: HOME is not set"; return 1; }
  # >> because > would empty the holder's line before the lock is tried
  { mkdir -p "$(dirname "$lock_file")" && exec 9>> "$lock_file"; } \
    || { lock_say "cannot take the lock: cannot open $lock_file"; return 1; }
  lock_flock LOCK_EX || rc=$?
  if [ "$rc" -eq 0 ]; then
    lock_held=1
    # in a subshell: bash 3.2 puts the text of a write that failed (a full disk) at
    # the head of the shell's next $( )
    (echo "$$ $0 in $(pwd -P)" > "$lock_file") || true
    return 0
  fi
  exec 9>&-
  if [ "$rc" -ne 75 ]; then
    lock_say "cannot take the lock: perl's flock on $lock_file failed (status $rc)"
    return 1
  fi
  read -r pid what < "$lock_file" || true
  # a dead pid can be an earlier run's, killed with -9, in the moment before the
  # run that now holds the lock writes its own: look again
  if [ -n "$pid" ] && ! kill -0 "$pid" 2> /dev/null; then
    sleep 1
    pid=""
    read -r pid what < "$lock_file" || true
  fi
  if [ -z "$pid" ]; then
    lock_say "an SSNbler run is already going, just starting or ending"
  elif kill -0 "$pid" 2> /dev/null; then
    lock_say "an SSNbler run is already going (pid $pid, $what)"
  else
    lock_say "the SSNbler run with pid $pid ($what) is gone, but something it started, R most likely, is still running and holds the lock; to find it: lsof $lock_file"
  fi
  return 1
}

# Free the lock, even where a process this run started still has the descriptor
lock_release() {
  [ -n "$lock_held" ] || return 0
  : > "$lock_file" || true
  lock_flock LOCK_UN || true
  exec 9>&-
  lock_held=""
}
