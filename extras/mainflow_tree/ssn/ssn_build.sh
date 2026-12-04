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
# names. Writes fwapg.mainflow_tree_ssn_sites and fwapg.mainflow_tree_ssn_edges,
# and under data/: sites.csv, edges.gpkg, sites.gpkg, lsn/, nechako.ssn and
# build.log, and appends one line to runs.log. Exits 0 when the SSN object is
# built and every check passed, 1 when a check failed, 2 when another SSNbler run
# holds the lock or DATABASE_URL is unset.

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

# one SSNbler run at a time, shared with ../ssnbler_check.sh: several large
# networks in memory at once crashed a machine (fwapg#2)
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
trap 'rm -rf "$lock"' EXIT

# a NULL result (a test over no rows) prints "name|" and fails too
qa() {
  local out
  out=$("$@")
  echo "$out"
  if [ -z "$out" ] || grep -qv '|t$' <<< "$out"; then
    echo "a check failed (above); no SSN object built" >&2
    exit 1
  fi
}

start=$(date +%s)
Rscript ssn_sites.R "$dir/sites.csv"
$PSQL -qX -c "DROP TABLE IF EXISTS fwapg.mainflow_tree_ssn_sites" \
  -c "CREATE TABLE fwapg.mainflow_tree_ssn_sites (station_number text PRIMARY KEY, prior_code text NOT NULL, name text, lon double precision NOT NULL, lat double precision NOT NULL, linear_feature_id bigint, reason text)"
# HEADER MATCH refuses a CSV whose columns are not the table's, in its order
$PSQL -qX -c "\copy fwapg.mainflow_tree_ssn_sites FROM '$dir/sites.csv' WITH (FORMAT csv, HEADER MATCH)"
qa $PSQL -qtXA -f sql/ssn_sites.sql

# the subset and its tests in one session: the tests read its node table
qa $PSQL -qtXA -f sql/ssn_subset.sql -f sql/ssn_subset_qa.sql
n=$($PSQL -tXA -c "SELECT count(*) FROM fwapg.mainflow_tree_ssn_edges")
[ "$n" -le "$max_lines" ] || { echo "$n lines, more than the $max_lines this script runs serially" >&2; exit 1; }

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

r_rc=0
Rscript ssn_build.R "$dir/edges.gpkg" "$dir/sites.gpkg" "$dir/lsn" "$dir/$name.ssn" > "$dir/build.log" 2>&1 || r_rc=$?
cat "$dir/build.log"
final=1
[ "$r_rc" -eq 0 ] && grep -q '^result: ok' "$dir/build.log" && final=0
# a line R never printed (it failed first) is left out, not a reason to exit
# before the run is logged: grep finding nothing exits 1, and set -e would stop here
logline() { grep -o "^$1: .*" "$dir/build.log" | head -1 || true; }
summary="$(date -u '+%FT%TZ') $name wscode=$wscode exit=$final r_exit=$r_rc minutes=$((($(date +%s) - start + 59) / 60)) $(logline lines) $(logline afv) $(logline ssnbler)"
echo "$summary" >> "$dir/runs.log"
echo "$summary"
exit "$final"
