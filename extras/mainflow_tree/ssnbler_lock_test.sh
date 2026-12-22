#!/bin/bash
set -euo pipefail

# Tests for the lock and the exit handling that ssnbler_check.sh and
# ssn/ssn_build.sh share (NewGraphEnvironment/fwapg#63).
#
#   ./ssnbler_lock_test.sh
#
# Runs copies of the scripts in temporary "checkouts", with HOME a temporary
# directory and stand-ins for Rscript, psql, ogr2ogr and ogrinfo, so it needs no
# database, R or SSNbler, and never touches this machine's own lock. It starts and
# kills real processes and takes a few minutes. Needs perl. Exits 1 when a case
# fails.

src=$(cd "$(dirname "$0")" && pwd -P)
T=$(mktemp -d -t ssnbler_lock_test.XXXXXX)
T=$(cd "$T" && pwd -P)
export HOME=$T/home STUB=$T/stub DATABASE_URL=stub
real_perl=$(command -v perl)
fails=0
cases=0

# --- the stand-ins ---------------------------------------------------------------
# Rscript appends its pid to $STUB/started and lives while $STUB/hold exists.
# STUB_STUBBORN: it notes a TERM in $STUB/termed and carries on. STUB_LEFTOVER: it
# leaves a child behind, holding whatever descriptors R had. STUB_CRASH: it starts
# a worker, named as SSNbler's are, and dies by kill -9.
mkdir -p "$HOME" "$STUB" "$T/bin" "$T/noperl"
cat > "$T/bin/Rscript" <<'STUB_END'
#!/bin/bash
case $1 in
  -e) echo 1c49549; exit ;;
  ssn_sites.R) echo station_number > "$2"; exit ;;
esac
# R dies on QUIT unless it was started with QUIT ignored; bash 5 would ignore it
trap 'exit 131' QUIT
# and on INT, which bash can outlive when a child ends in the same moment
trap 'exit 130' INT
[ -z "${STUB_STUBBORN:-}" ] || trap 'touch "$STUB/termed"' TERM
if [ -n "${STUB_LEFTOVER:-}" ]; then
  sleep 30 > /dev/null 2>&1 &
  echo $! > "$STUB/leftover"
fi
if [ -n "${STUB_CRASH:-}" ]; then
  perl -e 'sleep 30' "OUT=$(pwd -P)/$3.workers.log" > /dev/null 2>&1 &
  echo $! > "$STUB/leftover"
  sleep 1
  kill -9 $$
fi
case $1 in ssn_build.R) mkdir -p "$5" ;; esac
echo $$ >> "$STUB/started"
while [ -e "$STUB/hold" ]; do sleep 0.2; done
printf 'lines: 5\npath: serial\nnode errors: 0  outlets: 1\nssnbler: stub\nresult: ok\n'
STUB_END
cat > "$T/bin/psql" <<'STUB_END'
#!/bin/bash
case "$*" in
  *server_version_num*) echo 170000 ;;
  *"SELECT count"*) echo 5 ;;
  *" -f "*) echo "check|t" ;;
esac
STUB_END
printf '#!/bin/bash\necho stub > "$3"\n' > "$T/bin/ogr2ogr"
printf '#!/bin/bash\necho "  n (Integer64) = 5"\n' > "$T/bin/ogrinfo"
# rm, slow on the one removal ssn_build.sh's exit handler makes, while $STUB/slow_rm exists
cat > "$T/bin/rm" <<'STUB_END'
#!/bin/bash
if [ "$*" = "-rf data/nechako.ssn" ] && [ -e "$STUB/slow_rm" ]; then
  touch "$STUB/in_handler"
  sleep 3
fi
exec /bin/rm "$@"
STUB_END
printf '#!/bin/bash\nexit 127\n' > "$T/noperl/perl"
chmod +x "$T"/bin/* "$T/noperl/perl"
export PATH=$T/bin:$PATH

for c in a b slow late; do
  mkdir -p "$T/$c/ssn/data" "$T/$c/data/ssnbler"
  cp "$src"/ssnbler_{check,lock,sweep}.sh "$T/$c/"
  cp "$src"/ssn/*.sh "$T/$c/ssn/"
  for n in n1 n2 n3 n4 n5; do echo stub > "$T/$c/data/ssnbler/$n.gpkg"; done
done
# "slow" pauses for 1 s just before the holder's pid is written
perl -pi -e 's/^(\s*)(\(?echo "\$\$ .*> "\$lock_file")/$1sleep 1; $2/' "$T/slow/ssnbler_lock.sh"
[ "$(grep -c 'sleep 1; (*echo "\$\$ ' "$T/slow/ssnbler_lock.sh")" -eq 1 ] || { echo "no pid write found to slow down" >&2; exit 1; }

# "late" pauses for 2 s between starting R and noting its pid
perl -pi -e 's/^pid=\$!$/sleep 2; pid=\$!/' "$T/late/ssnbler_check.sh"
[ "$(grep -c '^sleep 2; pid=' "$T/late/ssnbler_check.sh")" -eq 1 ] || { echo "no pid=\$! found to slow down" >&2; exit 1; }

# --- helpers ---------------------------------------------------------------------
ok() { # <name> <condition as a command...>
  local name=$1
  shift
  cases=$((cases + 1))
  if "$@"; then echo "ok    $name"; else echo "FAIL  $name"; fails=$((fails + 1)); fi
}
is() { # <name> <got> <wanted>
  cases=$((cases + 1))
  if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "FAIL  $1: got $2, wanted $3"; fails=$((fails + 1)); fi
}
alive() { kill -0 "$1" 2> /dev/null; }
gone() { ! alive "$1"; }
# <seconds> <command...>: until it succeeds
within() {
  local end=$((SECONDS + $1))
  shift
  while ! "$@"; do
    [ "$SECONDS" -lt "$end" ] || return 1
    sleep 0.1
  done
}
started() { if [ -f "$STUB/started" ]; then wc -l < "$STUB/started" | tr -d ' '; else echo 0; fi; }
started_is() { [ "$(started)" -ge "$1" ]; }
# "none" when no R started, which no kill takes for a process
r_pid() { tail -1 "$STUB/started" 2> /dev/null || echo none; }
# start a script as the leader of its own process group with the default signal
# actions (a script started in the background would otherwise ignore INT and QUIT,
# and bash cannot trap a signal that was ignored when it started): sets $job
start() { # <checkout> <output> <command...>
  local dir=$T/$1 out=$2
  shift 2
  (cd "$dir" && exec "$real_perl" -e 'setpgrp(0, 0); $SIG{$_} = "DEFAULT" for qw(HUP INT QUIT TERM PIPE); exec @ARGV or die' "$@") \
    > "$out" 2>&1 < /dev/null &
  job=$!
}
check() { # <checkout> <output> <name>
  SSNBLER_EXPORT=0 start "$1" "$2" ./ssnbler_check.sh 4 "$3" 100
}
build() { start "$1" "$2" ./ssn/ssn_build.sh; }
run() { # check or build, by name
  case $1 in check) check "$2" "$3" n1 ;; build) build "$2" "$3" ;; esac
}
# the job's exit status in $rc, "timeout" when it has not ended in 40 s
finish() {
  rc=0
  if within 40 gone "$1"; then wait "$1" 2> /dev/null || rc=$?; else rc=timeout; fi
}
# stops the runs and stand-ins of the last case and removes its locks. The outputs
# go too: what a script killed with -9 was running can still write to them after the
# next case has started.
reset() {
  local p
  rm -f "$STUB/hold" "$STUB/slow_rm"
  for p in $(jobs -p) $(cat "$STUB/started" "$STUB/leftover" 2> /dev/null); do kill -9 "$p" 2> /dev/null || true; done
  wait 2> /dev/null || true
  /bin/rm -rf "$STUB"/* "$HOME/.cache" "$T"/*/data/ssnbler/.lock "$T"/*.out
}
trap 'reset; /bin/rm -rf "$T"' EXIT
# the lock is free: the next run in the same checkout gets it, without having to
# take it over
lock_free() {
  # first, as the next line lets a stand-in R that is still running end
  unlocked || return 1
  /bin/rm -f "$STUB/hold" "$STUB/slow_rm"
  check a "$T/free.out" n5
  finish "$job"
  [ "$rc" = 0 ] && ! grep -q 'taking over' "$T/free.out"
}

# no process holds the lock file. After a kill -9 what the script was running (a
# sleep, top) holds it for a few seconds longer.
unlocked() {
  [ ! -e "$HOME/.cache/fwapg/ssnbler.lock" ] \
    || "$real_perl" -MFcntl=:flock -e 'open(my $f, ">>", $ARGV[0]) or exit 1; exit !flock($f, LOCK_EX | LOCK_NB)' "$HOME/.cache/fwapg/ssnbler.lock"
}
# a run in checkout b, started now, is refused and starts no second R
refused_now() { # <case name>
  check b "$T/two.out" n1
  within 10 gone "$job" || true
  is "$1: no second R" "$(started)" 1
  rc=0
  if gone "$job"; then wait "$job" 2> /dev/null || rc=$?; else rc="still running"; fi
  is "$1: the second run's exit" "$rc" 2
}

# --- the lock --------------------------------------------------------------------
five_at_once() { # <case name>
  local i jobs_=() refused=0
  touch "$STUB/hold"
  : > "$STUB/started"
  for i in 1 2 3 4 5; do
    check slow "$T/five$i.out" "n$i"
    jobs_+=("$job")
  done
  # every run is past the lock or refused within 15 s
  settled() {
    local j n=0
    for j in "${jobs_[@]}"; do alive "$j" || n=$((n + 1)); done
    [ $((n + $(started))) -ge 5 ]
  }
  within 15 settled || true
  is "$1: one of five starts gets the lock" "$(started)" 1
  rm -f "$STUB/hold"
  for i in 0 1 2 3 4; do
    finish "${jobs_[$i]}"
    [ "$rc" != 2 ] || refused=$((refused + 1))
  done
  is "$1: the other four exit 2" "$refused" 4
}
five_at_once "nobody holds it"
reset
touch "$STUB/hold"
check slow "$T/out" n1
within 15 started_is 1 || true
kill -9 "$job" "$(r_pid)" 2> /dev/null || true
within 5 gone "$job" || true
within 10 unlocked || true
five_at_once "after a killed run"
reset

for pair in "check a check b" "check a build a" "build a check a" "build a build b"; do
  read -r one in_one two in_two <<< "$pair"
  touch "$STUB/hold"
  run "$one" "$in_one" "$T/one.out"
  first=$job
  within 15 started_is 1 || true
  run "$two" "$in_two" "$T/two.out"
  within 10 gone "$job" || true
  is "$two in checkout $in_two, while $one runs in $in_one: no second R" "$(started)" 1
  rm -f "$STUB/hold"
  finish "$job"
  is "$two in checkout $in_two, while $one runs in $in_one: exit" "$rc" 2
  ok "$two in checkout $in_two, while $one runs in $in_one: names the holder" grep -q "pid $first" "$T/two.out"
  finish "$first"
  is "$one in checkout $in_one is not disturbed: exit" "$rc" 0
  reset
done

touch "$STUB/hold"
check a "$T/one.out" n1
within 15 started_is 1 || true
SSNBLER_EXPORT=only start a "$T/two.out" ./ssnbler_check.sh 4 n2 100
finish "$job"
is "SSNBLER_EXPORT=only runs beside a held lock: exit" "$rc" 0
reset

for what in check build; do
  touch "$STUB/hold"
  run $what a "$T/one.out"
  within 15 started_is 1 || true
  r=$(r_pid)
  kill -9 "$job" 2> /dev/null || true
  within 5 gone "$job" || true
  ok "$what killed with -9: its R lives on" alive "$r"
  refused_now "$what killed with -9, its R alive"
  ok "$what killed with -9, its R alive: says the run is gone" grep -q "is gone, but something it started" "$T/two.out"
  rm -f "$STUB/hold"
  within 5 gone "$r" || true
  within 10 unlocked || true
  ok "$what killed with -9, its R gone: the next run gets the lock" lock_free
  reset
done

STUB_LEFTOVER=1 check a "$T/one.out" n1
finish "$job"
is "a run that leaves a child behind: exit" "$rc" 0
ok "a run that leaves a child behind: the child is there" alive "$(cat "$STUB/leftover")"
ok "a run that leaves a child behind: the next run gets the lock" lock_free
reset

STUB_CRASH=1 check a "$T/one.out" n1
finish "$job"
is "check, R dies and leaves a worker: exit" "$rc" 5
ok "check, R dies and leaves a worker: the worker is stopped" gone "$(cat "$STUB/leftover")"
ok "check, R dies and leaves a worker: the lock is free" lock_free
reset

for what in check build; do
  PATH=$T/noperl:$PATH run $what a "$T/one.out"
  finish "$job"
  is "$what without perl: exit" "$rc" 2
  is "$what without perl: no R" "$(started)" 0
  ok "$what without perl: says so, not that a run is going" grep -q "cannot take the lock" "$T/one.out"
  reset
done

# the next holder has the lock but has not written its line yet, and the file still
# names a run killed with -9: the message is about the new one
mkdir -p "$HOME/.cache/fwapg"
(exit 0) &
dead=$!
wait "$dead"
echo "$dead ./old.sh in /gone" > "$HOME/.cache/fwapg/ssnbler.lock"
touch "$STUB/hold"
check slow "$T/one.out" n1
first=$job
within 10 eval '! unlocked' || true
check b "$T/two.out" n1
finish "$job"
is "refused before the holder has written its line: exit" "$rc" 2
ok "refused before the holder has written its line: names the holder" grep -q "pid $first" "$T/two.out"
reset

# HOME unset, and a lock file that cannot be opened (its name taken by a directory)
for what in check build; do
  for h in unset blocked; do
    if [ $h = unset ]; then
      (unset HOME; run $what a "$T/one.out"; finish "$job"; echo "$rc" > "$T/rc")
    else
      mkdir -p "$HOME/.cache/fwapg/ssnbler.lock"
      run $what a "$T/one.out"
      finish "$job"
      echo "$rc" > "$T/rc"
    fi
    is "$what, HOME $h: exit" "$(cat "$T/rc")" 2
    is "$what, HOME $h: no R" "$(started)" 0
    ok "$what, HOME $h: says so" grep -q "cannot take the lock" "$T/one.out"
    reset
  done
done

# --- the exit handling -----------------------------------------------------------
for what in check build; do
  for s in HUP:129 INT:130 QUIT:131 TERM:143; do
    touch "$STUB/hold"
    /bin/rm -f "$T/a/ssn/data/runs.log"
    run $what a "$T/one.out"
    within 15 started_is 1 || true
    r=$(r_pid)
    kill "-${s%:*}" "-$job" 2> /dev/null || true
    finish "$job"
    is "$what, ${s%:*} to its group: exit" "$rc" "${s#*:}"
    ok "$what, ${s%:*} to its group: R is stopped" within 3 gone "$r"
    [ $what = check ] || ok "$what, ${s%:*} to its group: its log line" grep -q "exit=${s#*:} " "$T/a/ssn/data/runs.log"
    ok "$what, ${s%:*} to its group: the lock is free" lock_free
    reset
  done
done

# a signal between starting R and noting its pid
for s in HUP:129 INT:130 QUIT:131 TERM:143; do
  touch "$STUB/hold"
  check late "$T/one.out" n1
  within 15 started_is 1 || true
  r=$(r_pid)
  kill "-${s%:*}" "$job" 2> /dev/null || true
  finish "$job"
  is "check, ${s%:*} before R's pid is noted: exit" "$rc" "${s#*:}"
  ok "check, ${s%:*} before R's pid is noted: R is stopped" gone "$r"
  ok "check, ${s%:*} before R's pid is noted: the lock is free" lock_free
  reset
done

# a second signal, once the handler is waiting for R to stop
for s in HUP INT QUIT TERM; do
  touch "$STUB/hold"
  STUB_STUBBORN=1 check a "$T/one.out" n1
  first=$job
  within 15 started_is 1 || true
  r=$(r_pid)
  kill -TERM "$job" 2> /dev/null || true
  within 15 test -e "$STUB/termed" || true
  kill "-$s" "$job" 2> /dev/null || true
  [ "$s" != TERM ] || refused_now "check, while the handler waits for R to stop"
  finish "$first"
  is "check, $s inside the handler: exit" "$rc" 143
  ok "check, $s inside the handler: R is stopped" gone "$r"
  ok "check, $s inside the handler: the lock is free" lock_free
  reset
done
for s in HUP INT QUIT TERM; do
  touch "$STUB/hold" "$STUB/slow_rm"
  /bin/rm -f "$T/a/ssn/data/runs.log"
  build a "$T/one.out"
  first=$job
  within 15 started_is 1 || true
  kill -TERM "-$job" 2> /dev/null || true
  within 15 test -e "$STUB/in_handler" || true
  kill "-$s" "$job" 2> /dev/null || true
  [ "$s" != TERM ] || refused_now "build, while the handler removes nechako.ssn"
  finish "$first"
  is "build, $s inside the handler: exit" "$rc" 143
  ok "build, $s inside the handler: its log line" grep -q 'exit=143' "$T/a/ssn/data/runs.log"
  ok "build, $s inside the handler: the lock is free" lock_free
  reset
done

# a reader that has gone (true, a second before the script starts); the alarm
# ends a run the lock should have refused. UNREAD_LANG sets the script's LANG.
unread_script=./ssnbler_check.sh
unread() { # <case name> <wanted exit> <SSNBLER_EXPORT> <arguments of $unread_script...>
  local name=$1 wanted=$2 export_run=$3
  shift 3
  (
    cd "$T/a"
    sleep 1
    rc=0
    SSNBLER_EXPORT=$export_run "$real_perl" -e 'setpgrp(0, 0); $SIG{PIPE} = "DEFAULT"; alarm 30;
      if ($ENV{UNREAD_LANG}) { $ENV{LANG} = $ENV{UNREAD_LANG}; delete $ENV{LC_ALL} } exec @ARGV' $unread_script "$@" 2>&1 || rc=$?
    echo "$rc" > "$T/rc"
  ) | true
  is "$unread_script, output closed, $name: exit" "$(cat "$T/rc")" "$wanted"
}
/bin/rm -f "$T/a/data/ssnbler/runs.log"
unread "a clean run" 0 0 4 n1 100
ok "check, output closed, a clean run: its log line" grep -q ' exit=0 ' "$T/a/data/ssnbler/runs.log"
ok "check, output closed, a clean run: the lock is free" lock_free
reset
UNREAD_LANG=xx_XX.UTF-8 unread "a locale the machine lacks" 0 0 4 n1 100
unread "SSNBLER_EXPORT=only" 0 only 4 n1 100
unread "a bad argument" 2 0 4
/bin/rm -f "$T/a/data/ssnbler/runs.log"
STUB_CRASH=1 unread "R killed from outside" 5 0 4 n1 100
ok "check, output closed, R killed from outside: its log line" grep -q ' exit=5 ' "$T/a/data/ssnbler/runs.log"
reset
/bin/rm -f "$T/a/data/ssnbler/runs.log"
mkdir "$T/a/data/ssnbler/runs.log"
unread "runs.log cannot be written" 0 0 4 n1 100
rmdir "$T/a/data/ssnbler/runs.log"
reset
mkdir -p "$HOME/.cache/fwapg/ssnbler.lock"
unread "the lock file cannot be opened" 2 0 4 n1 100
reset
touch "$STUB/hold"
check b "$T/one.out" n1
within 15 started_is 1 || true
unread "refused by the lock" 2 0 4 n1 100
unread_script=./ssn/ssn_build.sh
unread "refused by the lock" 2 0
DATABASE_URL="" unread "no DATABASE_URL" 2 0
reset
mkdir -p "$HOME/.cache/fwapg/ssnbler.lock"
unread "the lock file cannot be opened" 2 0
reset
/bin/rm -f "$T/a/ssn/data/runs.log"
unread "a run past the lock" 141 0
ok "build, output closed, a run past the lock: its log line" grep -q "exit=141 " "$T/a/ssn/data/runs.log"
reset

# a signal to the group while R runs, once the reader of both outputs has gone
mkfifo "$T/fifo"
for what in check build; do
  for s in HUP:129 INT:130 QUIT:131 TERM:143; do
    touch "$STUB/hold"
    /bin/rm -f "$T/a/ssn/data/runs.log"
    cat "$T/fifo" > /dev/null &
    reader=$!
    run $what a "$T/fifo"
    within 15 started_is 1 || true
    kill -9 "$reader" 2> /dev/null || true
    wait "$reader" 2> /dev/null || true
    r=$(r_pid)
    kill "-${s%:*}" "-$job" 2> /dev/null || true
    finish "$job"
    want=${s#*:}
    # bash reports the step TERM ended, that write raises PIPE, and PIPE (13) is
    # handled before TERM (15): the build exits 141, the status for a reader that has gone
    [ "$what $s $rc" != "build TERM:143 141" ] || want=141
    is "$what, output closed, ${s%:*} to its group: exit" "$rc" "$want"
    ok "$what, output closed, ${s%:*} to its group: R is stopped" within 3 gone "$r"
    [ $what = check ] || ok "$what, output closed, ${s%:*} to its group: its log line" grep -q "exit=$want " "$T/a/ssn/data/runs.log"
    [ $what = check ] || ok "$what, output closed, ${s%:*} to its group: nechako.ssn is removed" test ! -e "$T/a/ssn/data/nechako.ssn"
    ok "$what, output closed, ${s%:*} to its group: the lock is free" lock_free
    reset
  done
done

# a tool that fails once R's result is in: the line is still written (the check asks
# date for the time three times: the start, then twice for the line)
printf '#!/bin/bash\n[ ! -e "$STUB/started" ] || exit 1\nexec /bin/date "$@"\n' > "$T/bin/date"
chmod +x "$T/bin/date"
/bin/rm -f "$T/a/data/ssnbler/runs.log"
check a "$T/one.out" n1
finish "$job"
is "check, date fails after R: exit" "$rc" 0
ok "check, date fails after R: its log line, the name in field 3" grep -q '^? ? n1 .* exit=0 ' "$T/a/data/ssnbler/runs.log"
/bin/rm -f "$T/bin/date"
reset

# an earlier run's log, which this one may not write, is not read as this one's
printf 'node errors: 7  outlets: 1\n' > "$T/a/data/ssnbler/n1.log"
chmod 444 "$T/a/data/ssnbler/n1.log"
check a "$T/one.out" n1
finish "$job"
is "check, a read-only log of an earlier run: exit" "$rc" 0
is "check, a read-only log of an earlier run: R started" "$(started)" 1
reset

# a tool that fails while R runs does not end the run without its line
real_sleep=$(command -v sleep)
printf '#!/bin/bash\n[ "$1" != 3 ] || { touch "$STUB/slept"; exit 1; }\nexec %s "$@"\n' "$real_sleep" > "$T/bin/sleep"
chmod +x "$T/bin/sleep"
/bin/rm -f "$T/a/data/ssnbler/runs.log" "$STUB/slept"
touch "$STUB/hold"
check a "$T/one.out" n1
ok "check, sleep fails while R runs: it did" within 15 test -e "$STUB/slept"
/bin/rm -f "$STUB/hold"
finish "$job"
is "check, sleep fails while R runs: exit" "$rc" 0
ok "check, sleep fails while R runs: its log line" grep -q ' exit=0 ' "$T/a/data/ssnbler/runs.log"
/bin/rm -f "$T/bin/sleep" "$STUB/slept"
reset

# the sweep stops when its check was signalled, and goes on after a plain failure
md5=$(if command -v md5sum > /dev/null; then md5sum < "$T/a/data/ssnbler/n1.gpkg" | cut -c1-32; else md5 -q "$T/a/data/ssnbler/n1.gpkg"; fi)
for n in n1 n2; do echo "$n,group,-,ABCD,5,$md5,1,,,,,,,,serial,1,1,1,0"; done > "$T/b/data/ssnbler/sweep_manifest.csv"
printf 'n1\nn2\n' > "$T/list"
printf '#!/bin/bash\necho "$2" >> "$STUB/calls"\nexit "$STUB_RC"\n' > "$T/b/ssnbler_check.sh"
for s in 5:2 129:1 130:1 131:1 143:1; do
  STUB_RC=${s%:*} start b "$T/one.out" ./ssnbler_sweep.sh run "$T/list" 4
  finish "$job"
  is "sweep of two, checks exit ${s%:*}: checks started" "$(wc -l < "$STUB/calls" | tr -d ' ')" "${s#*:}"
  reset
done

echo "$((cases - fails)) of $cases passed"
[ "$fails" -eq 0 ]
