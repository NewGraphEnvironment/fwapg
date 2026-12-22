#!/bin/bash
set -euo pipefail

# Run ssnbler_check.R on one subset of the main-flow tree, one run at a time,
# killed above a memory cap. See README.md.
#
#   ./ssnbler_check.sh <cap_gb> <name> <wscode|-> [group|-] [expected outlets]
#
# Exports the tree segments under <wscode> (within watershed group [group], or
# in every group; "-" for none) to data/ssnbler/<name>.gpkg and builds the
# landscape network in data/ssnbler/lsn_<name>. A wscode of "-" takes the whole
# group, whatever watershed codes it holds, and then needs a group. With
# SSNBLER_EXPORT=0 in the environment there is no export and no database: the
# run reads the data/ssnbler/<name>.gpkg already there (written by an earlier
# run or by ssnbler_sweep.sh export, possibly on another machine). With
# SSNBLER_EXPORT=only it exports, prints the segment count and stops, with no
# lock and no runs.log line. With SSNBLER_PARALLEL=1 SSNbler takes its parallel
# path below 46,340 lines too, on SSNBLER_CORES workers (default 4).
#
# Memory is the summed footprint of R, everything under it and this run's
# SSNbler workers, sampled every 3 s: on macOS resident plus compressed, as top
# reports it; on Linux resident plus swapped, from /proc. At 46,340 lines or
# more (or with SSNBLER_PARALLEL=1) SSNbler starts a PSOCK cluster: separate R processes, reparented away from R, found by
# the worker log path ssnbler_check.R puts on their command lines. The result
# goes on one line in data/ssnbler/runs.log; a run that ends before R starts, or
# on a signal while R runs, writes none. With SSNBLER_AREA=1 in the
# environment the export carries the tree's upstream area and ssnbler_check.R
# goes on, after a clean topology check, to additive function values from it.
# Exit status: 0 clean; 1 node errors,
# edge relationships that split or miss edges, or an outlet count other than
# expected; 2 bad arguments, a run already going anywhere on this machine
# (ssnbler_lock.sh), or a lock that cannot be taken;
# 3 killed at the cap or by low system memory; 4 the memory could not be sampled;
# 5 no result (the export failed, the subset is empty, R failed, or anything else
# went wrong); 6 the topology is clean and the area step failed; 129, 130, 131 or
# 143 when the script itself got HUP, INT, QUIT or TERM: it then stops R and the
# workers, frees the lock and writes no runs.log line, unless it already had. What
# the script itself writes to a reader that has gone does not change the status; a
# tool that writes to one (ogr2ogr or ogrinfo, with a warning) can die of it, and
# the run exits 5. Bash 5 can die of it too, before the first line here, warning of
# an LC_ALL the machine lacks (141).

# The exit status is $final: the EXIT trap exits with it, so until R's result is in,
# a failure no line here anticipated (set -e, set -u, a tool's own status) reads as
# 5, never as a plausible 0 or 1.
final=5
trap 'exit "$final"' EXIT
# A write to a reader that has gone fails instead of ending the script, bash's own
# messages included (it reports an R killed from outside). A command, not '', which
# R and the tools would inherit: they keep the default.
trap : PIPE
die() {
  final=$1
  echo "$2" >&2 || true
  exit
}

cd "$(dirname "$0")"

usage="usage: ./ssnbler_check.sh <cap_gb> <name> <wscode|-> [group|-] [expected outlets]"
[ $# -ge 3 ] && [ $# -le 5 ] || die 2 "$usage"
cap_gb=$1
name=$2
wscode=$3
group=${4:--}
outlets=${5:-}
# the values go into SQL and file names
[[ $cap_gb =~ ^[1-9][0-9]{0,3}$ ]] || die 2 "cap_gb must be a whole number of GB"
[[ $name =~ ^[A-Za-z0-9_]+$ ]] || die 2 "name: letters, digits and _ only"
[[ $wscode == - || $wscode =~ ^[0-9]+(\.[0-9]+)*$ ]] || die 2 "wscode must look like 100.567134, or - for a whole group"
[[ $group == - || $group =~ ^[A-Z]{4}$ ]] || die 2 "group must be a watershed group code or -"
[[ $wscode != - || $group != - ]] || die 2 "a wscode of - (the whole group) needs a group"
[[ -z $outlets || $outlets =~ ^[0-9]{1,6}$ ]] || die 2 "expected outlets must be a whole number"
[[ ${SSNBLER_AREA:-0} =~ ^[01]$ ]] || die 2 "SSNBLER_AREA must be 0 or 1"
[[ ${SSNBLER_EXPORT:-1} =~ ^(0|1|only)$ ]] || die 2 "SSNBLER_EXPORT must be 0, 1 or only"
[[ ${SSNBLER_PARALLEL:-0} =~ ^[01]$ ]] || die 2 "SSNBLER_PARALLEL must be 0 or 1"
[[ ${SSNBLER_CORES:-4} =~ ^[1-9][0-9]{0,2}$ ]] || die 2 "SSNBLER_CORES must be a whole number from 1"
[ "${SSNBLER_EXPORT:-1}" = 0 ] || [ -n "${DATABASE_URL:-}" ] || die 2 "DATABASE_URL is not set"
# the area column only when asked for, so a tree built before it has one still exports
columns="s.linear_feature_id"
[ "${SSNBLER_AREA:-0}" = 1 ] && columns="$columns, t.upstream_area_ha"
export SSNBLER_AREA=${SSNBLER_AREA:-0} SSNBLER_PARALLEL=${SSNBLER_PARALLEL:-0} SSNBLER_CORES=${SSNBLER_CORES:-4}
export_run=${SSNBLER_EXPORT:-1}

dir=data/ssnbler
mkdir -p "$dir"
log=$dir/$name.log
# the worker log ssnbler_check.R sets, as it appears on each worker's command line
# (passed to awk through the environment, so awk's own command line cannot match it)
export WORKER_TAG="OUT=$(pwd -P)/$dir/lsn_$name.workers.log"

# one run at a time on this machine, shared with ssn/ssn_build.sh. An export alone
# (SSNBLER_EXPORT=only) builds no network and takes no lock, so the sweep's export
# can run beside a check.
. ./ssnbler_lock.sh
if [ "$export_run" != only ]; then
  final=2
  lock_take || exit
  final=5
fi

pid=""
# ps -A lists every process on macOS and on Linux (procps reads -ax differently)
workers() {
  ps -Ao pid=,command= | awk 'index($0, ENVIRON["WORKER_TAG"]) { print $1 }'
}
# TERM to R and this run's workers, then KILL whatever is left after 10 s. pid is
# empty once R has ended, and its workers can outlive it (R killed from outside).
# It is empty too when a signal lands between starting R and pid=$!; the shell's own
# job list has R by then.
stop_run() {
  local i
  # bash 3.2 keeps the text of a write that failed (a reader that has gone, a full
  # disk) and puts it at the head of the next $( ), where kill would take a number
  # in it for a pid, and 0 for its whole process group; a write that works drops it
  echo > /dev/null
  [ -n "$pid" ] || pid=$(jobs -p)
  set -- $pid $(workers)
  [ $# -gt 0 ] || return 0
  kill "$@" 2> /dev/null || true
  for i in 1 2 3 4 5 6 7 8 9 10; do
    { [ -n "$pid" ] && kill -0 "$pid" 2> /dev/null; } || [ -n "$(workers)" ] || return 0
    sleep 1 || true
  done
  kill -9 $pid $(workers) 2> /dev/null || true
}
# the lock last, so the next run starts with this one's memory free. Without the
# lock there is nothing to stop: a worker found then is another run's of this name.
cleanup() {
  [ -n "$lock_held" ] || return 0
  stop_run
  lock_release
}
# the signals ignored first, so a second one cannot end the handler before R is
# stopped; "|| true": a failure inside the trap must not replace $final
trap 'trap "" PIPE HUP INT QUIT TERM; cleanup || true; exit "$final"' EXIT
trap 'final=129; exit' HUP
trap 'final=130; exit' INT
trap 'final=131; exit' QUIT
trap 'final=143; exit' TERM

if [ "$export_run" != 0 ]; then
  if [ "$wscode" = - ]; then
    where="s.watershed_group_code = '$group'"
  else
    where="s.wscode_ltree <@ '$wscode'::ltree"
    [ "$group" = - ] || where="$where AND s.watershed_group_code = '$group'"
  fi
  rm -f "$dir/$name.gpkg"
  ogr2ogr -f GPKG "$dir/$name.gpkg" PG:"$DATABASE_URL" -nln streams -sql \
    "SELECT $columns, s.geom FROM whse_basemapping.fwa_stream_networks_sp s
     INNER JOIN whse_basemapping.fwa_stream_networks_mainflow_tree t ON t.linear_feature_id = s.linear_feature_id
     WHERE $where" || die 5 "export of $name failed"
else
  [ -s "$dir/$name.gpkg" ] || die 5 "SSNBLER_EXPORT=0 and there is no $dir/$name.gpkg"
  if [ "$SSNBLER_AREA" = 1 ]; then
    ogrinfo -ro -q -sql "SELECT upstream_area_ha FROM streams LIMIT 1" "$dir/$name.gpkg" > /dev/null 2>&1 \
      || die 5 "SSNBLER_AREA=1 and $dir/$name.gpkg has no upstream_area_ha column"
  fi
fi
n=$(ogrinfo -ro -q -sql "SELECT count(*) AS n FROM streams" "$dir/$name.gpkg" | awk '/n \(Integer/ { print $NF }') \
  || die 5 "cannot count the segments in $dir/$name.gpkg"
[ "${n:-0}" -gt 0 ] || die 5 "no tree segments for $name"
if [ "$export_run" = only ]; then
  final=0
  echo "exported $n segments to $dir/$name.gpkg" || true
  exit
fi
# the md5 of the file this run reads goes into runs.log, so a line can be matched
# to the exact file (ssnbler_sweep.sh takes only lines whose md5 is the manifest's)
if command -v md5sum > /dev/null; then
  gpkg_md5=$(md5sum "$dir/$name.gpkg" | awk '{ print $1 }')
else
  gpkg_md5=$(md5 -q "$dir/$name.gpkg")
fi

start=$(date +%s)
# an earlier run's log must not be read as this one's where this one cannot write it
rm -f "$log"
# $outlets unquoted: an empty value passes no argument
Rscript ssnbler_check.R "$dir/$name.gpkg" "$dir/lsn_$name" $outlets > "$log" 2>&1 &
pid=$!

# Every process's memory, one "pid size" line each. top prints sizes as 6224K,
# 3295M, 112G, sometimes with a trailing + or -. On Linux the same shape is
# written from each /proc/<pid>/status (VmRSS plus VmSwap, in kB); cat, not awk
# on the files, because a process can exit between the glob and the read, and
# mawk stops at a file it cannot open. Kernel threads have no VmRSS and are left
# out.
os=$(uname -s || true)
memory_listing() {
  if [ "$os" = Darwin ]; then
    top -l 1 -stats pid,mem
  else
    cat /proc/[0-9]*/status 2> /dev/null | awk '
      /^Pid:/ { p = $2 }
      /^VmRSS:/ { r[p] = $2 }
      /^VmSwap:/ { w[p] = $2 }
      END { for (q in r) printf "%s %dK\n", q, r[q] + w[q] }'
  fi
}
# The share of memory still available, in percent: macOS's own measure, or
# MemAvailable over MemTotal on Linux. 100 when it cannot be read, so a missing
# reading never stops a run (the cap still does).
memory_available() {
  if [ "$os" = Darwin ]; then
    sysctl -n kern.memorystatus_level 2> /dev/null || echo 100
  else
    awk '/^MemTotal:/ { t = $2 } /^MemAvailable:/ { a = $2 }
      END { if (t > 0 && a != "") printf "%d\n", 100 * a / t; else print 100 }' /proc/meminfo 2> /dev/null || echo 100
  fi
}

# Footprint in KB of R, its descendants and this run's workers, or ERR when R is
# not in both listings.
sample() {
  awk -v root="$pid" '
    FNR == NR {
      if ($1 ~ /^[0-9]+$/ && $2 ~ /^[0-9.]+[BKMG][+-]?$/) {
        v = $2; u = v; sub(/[+-]$/, "", u); u = substr(u, length(u), 1); sub(/[BKMG][+-]?$/, "", v)
        mem[$1] = v * (u == "G" ? 1048576 : u == "M" ? 1024 : u == "K" ? 1 : 1 / 1024)
      }
      next
    }
    { p[$1] = $2; if (index($0, ENVIRON["WORKER_TAG"])) w[$1] = 1 }
    END {
      if (!(root in p) || !(root in mem)) { print "ERR"; exit }
      for (q in p) {
        x = q
        while ((x in p) && x != 0 && x != 1 && x != root) x = p[x]
        if (x == root || q in w) t += mem[q]
      }
      printf "%d\n", t
    }' <(memory_listing) <(ps -Ao pid=,ppid=,command=)
}

cap_kb=$((cap_gb * 1024 * 1024))
peak=0
killed=""
failures=0
while kill -0 "$pid" 2> /dev/null; do
  kb=$(sample || echo ERR)
  if ! [[ $kb =~ ^[0-9]+$ ]] || [ "$kb" -eq 0 ]; then
    # R may have just exited; otherwise three failed samples in a row stop the run
    kill -0 "$pid" 2> /dev/null || break
    failures=$((failures + 1))
    if [ "$failures" -ge 3 ]; then
      killed="memory could not be sampled ($kb), stopped"
      break
    fi
    sleep 1 || true
    continue
  fi
  failures=0
  [ "$kb" -gt "$peak" ] && peak=$kb
  if [ "$kb" -gt "$cap_kb" ]; then
    killed="over the ${cap_gb} GB cap ($((kb / 1048576)) GB), killed"
    break
  fi
  # the system-wide floor: the percentage of memory still available
  level=$(memory_available)
  if [ "$level" -lt 10 ]; then
    killed="system memory available at ${level}%, killed"
    break
  fi
  sleep 3 || true
done
if [ -n "$killed" ]; then
  case $killed in memory*) final=4 ;; *) final=3 ;; esac
  echo "$killed" >> "$log" || true
  stop_run
fi
r_rc=0
wait "$pid" || r_rc=$?
pid=""
# R exits 0 clean and 1 for node errors or an outlet mismatch, printing the result
# line either way, and 6 when the area step failed after a clean check, printing
# its own line; any other status, or no result line, is a failure (5)
if [ -z "$killed" ]; then
  if [ "$r_rc" -le 1 ] && grep -q 'node errors: [0-9]' "$log"; then
    # with the area step on, a clean exit must carry the step's line too
    if [ "$r_rc" -eq 1 ] || [ "$SSNBLER_AREA" = 0 ] || grep -q '^area: ok' "$log"; then
      final=$r_rc
    fi
  elif [ "$r_rc" -eq 6 ] && grep -q '^area: failed' "$log"; then
    final=6
  fi
fi

lines=$(grep -o 'lines: [0-9]*' "$log" || true)
path=$(grep -o '^path: [a-z]*' "$log" | head -1 | sed 's/^path: //' || true)
result=$(grep -o 'node errors: [0-9]*  outlets: [0-9]*' "$log" || true)
build=$(grep -o '^ssnbler: .*[^ ]' "$log" | head -1 | tr -d '\n' || true)
rels=$(grep -o 'relationships: [0-9]*  expected: [0-9]*  edges into two: [0-9]*' "$log" || true)
area=$(grep -o '^area: .*[^ ]' "$log" | head -1 | tr -d '\n' || true)
# "|| true": the line is written even where a tool in it fails, and "? ?" keeps the
# name in field 3, where the sweep reads it.
# The time in UTC, so lines from machines in different zones sort together
summary="$(date -u '+%F %TZ' || echo '? ?') $name wscode=$wscode group=$group path=${path:-?} expected=${outlets:--} area_step=$SSNBLER_AREA gpkg_md5=$gpkg_md5 exit=$final r_exit=$r_rc peak_gb=$(awk -v k="$peak" 'BEGIN { printf "%.1f", k / 1048576 }') minutes=$((($(date +%s) - start + 59) / 60)) ${lines:-lines: ?} ${result:-node errors: ?} ${rels:-relationships: ?} ${area:-area: not run} ${build:-ssnbler: ?}" || true
# the log first, so a closed stdout cannot lose the line
echo "$summary" >> "$dir/runs.log" || echo "could not append to $dir/runs.log" >&2 || true
echo "$summary" || true
exit
