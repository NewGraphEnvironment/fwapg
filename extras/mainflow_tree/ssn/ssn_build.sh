#!/bin/bash
set -euo pipefail

# Build the SSN object for the Nechako from the main-flow tree, with the sites of
# the reference stream-temperature model (NewGraphEnvironment/fwapg#62). See
# README.md.
#
#   ./ssn_build.sh
#
# Needs DATABASE_URL, a database with the tree and its upstream area built
# (../mainflow_tree.sh), wet 0.7.3 or later, and the SSNbler fork ../README.md
# names, on PostgreSQL 15 or later. Writes fwapg.mainflow_tree_ssn_sites and
# fwapg.mainflow_tree_ssn_edges, and under data/: sites.csv, edges.gpkg,
# sites.gpkg, lsn/, nechako.ssn and build.log.
#
# Exits 2, logging nothing, when DATABASE_URL is unset or another SSNbler run
# holds the lock. Every other run appends one line to data/runs.log, from the EXIT
# handler, with the stage it reached, and exits 0 when the SSN object is built and
# every check passed, 1 when anything failed (a check, the server version, psql,
# ogr2ogr, R), 129, 130, 131 or 143 on HUP, INT, QUIT or TERM, and 1 or 141 when
# a reader of its output has gone (a closed tee, head). Neither the status nor the
# line says why a run stopped. Every run that logs a line and does not exit 0
# removes nechako.ssn. A signal to the script alone waits for the step running
# (R included) to end, so the lock is held until then. Not covered by any of this:
# a kill -9 (no line, a lock the next run takes over, perhaps this run's
# nechako.ssn), any other signal, a fault before the traps are armed, a second
# signal before the handler's first command, a runs.log that cannot be written
# (the handler says so on stderr), and a nechako.ssn that cannot be removed.

name=nechako
wscode=100.567134
# SSNbler's serial path needs memory growing as the square of the lines (17 GB at
# 21,700, ../README.md); this subset is about 5,500
max_lines=20000

cd "$(dirname "$0")"
[ -n "${DATABASE_URL:-}" ] || { echo "DATABASE_URL is not set" >&2; exit 2; }
PSQL="psql $DATABASE_URL -v ON_ERROR_STOP=1 -v wscode=$wscode"
dir=data
mkdir -p "$dir"

# The handler, armed as soon as the lock is held: from then every exit, set -e's
# included, goes through it, but for those the header puts outside, and it exits
# with $final and nothing else: 1 unless the run reached its end clean (0) or a
# signal trap set it.
final=1
stage=start
start=$(date +%s)
# a line R never printed (it failed first, or never ran) is left out
logline() { [ -f "$dir/build.log" ] && grep -o "^$1: .*" "$dir/build.log" | head -1 || true; }
on_exit() {
  # first, a signal must not stop the handler, nor a reader of stdout that has
  # gone (a closed tee, head): a trap's exit, run in here, would end it with no
  # line, the lock held, and the status the handler came in with
  trap '' PIPE HUP INT QUIT TERM
  local summary r
  # a command that fails in here (rm of the lock, the stderr fallback) must not
  # end the handler before its line and exit "$final", as set -e would
  set +e
  # bash 3.2 keeps the text of a stdout write that failed and puts it at the head
  # of the next $( ), here r and summary; a write to /dev/null empties it first
  echo > /dev/null 2>&1 || true
  # ssn_assemble writes the object before its check and distance matrices, so a
  # run that stops after it would leave one for ssn_compare.R to read; removed
  # while the lock is held, so no other run's object is
  [ "$final" -eq 0 ] || rm -rf "$dir/$name.ssn" || true
  rm -rf "$lock"
  # R's own status, which the subshell around it writes when R ends, whatever
  # happened to this script meanwhile; none when the subshell did not live to
  # write it
  r=$(logline r_exit); r=${r#r_exit: }
  summary="$(date -u '+%FT%TZ') $name wscode=$wscode exit=$final stage=$stage r_exit=${r:-none} minutes=$((($(date +%s) - start + 59) / 60)) $(logline lines) $(logline afv) $(logline ssnbler)"
  echo "$summary" >> "$dir/runs.log" || echo "could not append to $dir/runs.log" >&2
  echo "$summary" 2> /dev/null || true
  exit "$final"
}

# one SSNbler run at a time, shared with ../ssnbler_check.sh: several large
# networks in memory at once crashed a machine (fwapg#2). The lock is per
# checkout (it lives under data/), as ../ssnbler_check.sh's is.
lock=../data/ssnbler/.lock
mkdir -p ../data/ssnbler
if ! mkdir "$lock" 2> /dev/null; then
  holder=$(cat "$lock/pid" 2> /dev/null || true)
  if [ -n "$holder" ] && kill -0 "$holder" 2> /dev/null; then
    echo "an SSNbler run holds $lock (pid $holder)" >&2
    exit 2
  fi
  echo "taking over the lock of a run that is gone (pid ${holder:-unknown})" >&2
fi
echo $$ > "$lock/pid"
trap 'on_exit' EXIT
trap 'final=129; exit' HUP
trap 'final=130; exit' INT
trap 'final=131; exit' QUIT
trap 'final=143; exit' TERM
trap 'final=141; exit' PIPE

# a NULL result (a test over no rows) prints "name|" and fails too
qa() {
  local out
  out=$("$@")
  echo "$out"
  if [ -z "$out" ] || grep -qv '|t$' <<< "$out"; then
    echo "a check failed (above); no SSN object built" >&2
    exit
  fi
}

# an earlier run's outputs must not be read as this one's: build.log by the log
# line, sites.csv and nechako.ssn by ssn_data.R and ssn_compare.R
rm -rf "$dir/build.log" "$dir/sites.csv" "$dir/edges.gpkg" "$dir/sites.gpkg" "$dir/lsn" "$dir/$name.ssn"

# HEADER MATCH below needs PostgreSQL 15; checked before the database is written
stage=server
v=$($PSQL -tXAc "SHOW server_version_num")
[ "$v" -ge 150000 ] || { echo "PostgreSQL 15 or later is needed (server_version_num $v)" >&2; exit; }

stage=sites
Rscript ssn_sites.R "$dir/sites.csv"
$PSQL -qX -c "DROP TABLE IF EXISTS fwapg.mainflow_tree_ssn_sites" \
  -c "CREATE TABLE fwapg.mainflow_tree_ssn_sites (station_number text PRIMARY KEY, prior_code text NOT NULL, name text, lon double precision NOT NULL, lat double precision NOT NULL, linear_feature_id bigint, reason text)"
# HEADER MATCH refuses a CSV whose columns are not the table's, in its order
$PSQL -qX -c "\copy fwapg.mainflow_tree_ssn_sites FROM '$dir/sites.csv' WITH (FORMAT csv, HEADER MATCH)"
qa $PSQL -qtXA -f sql/ssn_sites.sql

# the subset and its tests in one session: the tests read its node table
stage=subset
qa $PSQL -qtXA -f sql/ssn_subset.sql -f sql/ssn_subset_qa.sql
n=$($PSQL -tXA -c "SELECT count(*) FROM fwapg.mainflow_tree_ssn_edges")
[ "$n" -le "$max_lines" ] || { echo "$n lines, more than the $max_lines this script runs serially" >&2; exit; }

stage=export
rm -f "$dir/edges.gpkg" "$dir/sites.gpkg"
ogr2ogr -f GPKG "$dir/edges.gpkg" PG:"$DATABASE_URL" -nln edges -sql \
  "SELECT e.linear_feature_id, e.role, e.upstream_area_ha, e.afv_tree, s.geom
   FROM fwapg.mainflow_tree_ssn_edges e
   INNER JOIN whse_basemapping.fwa_stream_networks_sp s ON s.linear_feature_id = e.linear_feature_id
   ORDER BY e.linear_feature_id"
# each site snapped onto the segment wet placed it on, kept off both ends, so it
# lies on that segment and no other
ogr2ogr -f GPKG "$dir/sites.gpkg" PG:"$DATABASE_URL" -nln sites -sql \
  "SELECT s.station_number, s.prior_code, s.name, s.linear_feature_id,
     ST_LineInterpolatePoint(g.geom, least(greatest(ST_LineLocatePoint(g.geom,
       ST_Transform(ST_SetSRID(ST_MakePoint(s.lon, s.lat), 4326), 3005)), 0.01), 0.99)) AS geom
   FROM fwapg.mainflow_tree_ssn_sites s
   INNER JOIN (SELECT linear_feature_id, ST_Force2D(geom) AS geom FROM whse_basemapping.fwa_stream_networks_sp) g
     ON g.linear_feature_id = s.linear_feature_id
   ORDER BY s.prior_code"

stage=ssnbler
# R's status is written into build.log by the subshell when R ends, so the log
# line reports it even when this script was signalled while R ran
( r=0; Rscript ssn_build.R "$dir/edges.gpkg" "$dir/sites.gpkg" "$dir/lsn" "$dir/$name.ssn" || r=$?; printf '\nr_exit: %s\n' "$r" ) > "$dir/build.log" 2>&1
cat "$dir/build.log"
stage=done
grep -qx 'r_exit: 0' "$dir/build.log" && grep -q '^result: ok' "$dir/build.log" && final=0
exit
