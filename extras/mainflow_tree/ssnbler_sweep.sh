#!/bin/bash
set -euo pipefail

# Check every watershed group of the main-flow tree, and the big river basins,
# with ssnbler_check.sh, across several machines. See README.md ("Every watershed
# group").
#
#   ./ssnbler_sweep.sh export
#       On a machine with the database (DATABASE_URL): writes one GeoPackage per
#       group (sw_<group>) and per basin (sw_basin_<code>) to data/ssnbler/, with
#       the tree's upstream area, and data/ssnbler/sweep_manifest.csv: each
#       subset's lines, the GeoPackage's md5, the outlets SSNbler should find
#       (sql/ssnbler_outlets.sql) and estimates of memory and time. Copy
#       data/ssnbler/sw_*.gpkg and the manifest to the other machines.
#
#   ./ssnbler_sweep.sh run <list> <cap_gb>
#       On any machine with R, sf, GDAL and the pinned SSNbler fork, no database:
#       runs each name in <list> (one a line, # for comments) through
#       ssnbler_check.sh with SSNBLER_EXPORT=0 and the expected outlets, one at a
#       time. A name whose last matching runs.log line is exit 0, 1 or 6 is done
#       and skipped; any other result is run again. A line matches when it is on
#       the fork and its GeoPackage md5, expected outlets and area flag are the
#       manifest's, so a line from another export or a hand run never counts. A name estimated over
#       <cap_gb> is skipped and listed in data/ssnbler/sweep_skipped.log. Passes
#       SSNBLER_PARALLEL and SSNBLER_CORES through. Stops when another SSNbler run
#       on this machine, from any checkout, has the lock between two names; run the
#       list again to go on.
#
#   ./ssnbler_sweep.sh report <kind>:<runs.log> [<kind>:<runs.log> ...]
#       Joins the manifest with each name's last matching line across the logs
#       (<kind> is mac or cloud, what machine the log came from) into
#       ssnbler_sweep.csv. Refuses while a name has no fork line, unless
#       REPORT_PARTIAL=1 (then writes data/ssnbler/sweep_status.csv instead).

cd "$(dirname "$0")"
dir=data/ssnbler
manifest=$dir/sweep_manifest.csv
fork_sha=1c49549
fork="NewGraphEnvironment/SSNbler@$fork_sha"
# SWEEP_GROUPS (group codes) and SWEEP_BASINS (top-level codes) narrow an export,
# to re-export a subset or to try the sweep small: with either set, the other one
# unset means none, and the rows exported replace theirs in an existing manifest
# of the same tree build, leaving the others (and their files) as they were. With
# neither set, export takes every group and the seven basins and writes a new
# manifest.
narrowed=""
[ -z "${SWEEP_GROUPS+x}${SWEEP_BASINS+x}" ] || narrowed=1
if [ -n "$narrowed" ]; then
  basins=${SWEEP_BASINS:-}
  groups_only=${SWEEP_GROUPS:-}
  [ -n "$basins$groups_only" ] || { echo "SWEEP_GROUPS and SWEEP_BASINS name nothing to export" >&2; exit 1; }
else
  basins="100 200 300 500 600 700 800"
  groups_only=""
fi

die() {
  echo "$*" >&2
  exit 1
}

md5_of() {
  if command -v md5sum > /dev/null; then md5sum "$1" | awk '{ print $1 }'; else md5 -q "$1"; fi
}

# Estimates, used only to route and balance the work (the sweep measures the
# real values). Serial memory grows with the square of the lines (the fork: 17-18
# GB at 21,700, 24-28 GB at 24,700), parallel memory linearly from the Skeena's 10.9 GB
# at 261,764 lines (above every peak the sweep measured on that path, by 1.05x to 2.9x); parallel time about as lines^1.8 (3 min at 52,293, 54 min at
# 261,764); afv_edges with the square of the edges (3.5 min at 24,732).
estimates() {
  awk -v n="$1" -v par="${SSNBLER_PARALLEL:-0}" 'BEGIN {
    k = n / 1000
    parallel = (n >= 46340 || par == 1)
    gb = parallel ? 2 + 0.042 * k : 0.5 + 0.046 * k * k
    topo = parallel ? 54 * (n / 261764) ^ 1.8 : 2 * (n / 22000) ^ 2
    area = 3.5 * (n / 24732) ^ 2
    printf "%s,%.1f,%.0f,%.0f\n", parallel ? "parallel" : "serial", gb, topo + 1, area
  }'
}

export_all() {
  [ -n "${DATABASE_URL:-}" ] || die "DATABASE_URL is not set"
  mkdir -p "$dir"
  local subsets=$dir/sweep_subsets.txt psqlin=$dir/sweep_outlets.psql outlets=$dir/sweep_outlets.tsv
  psql "$DATABASE_URL" -X -q -A -t -v ON_ERROR_STOP=1 -c \
    "SELECT DISTINCT watershed_group_code FROM whse_basemapping.fwa_stream_networks_mainflow_tree ORDER BY 1" \
    | awk -v narrowed="$narrowed" -v only="$groups_only" 'NF && (!narrowed || index(" " only " ", " " $1 " ")) { printf "sw_%s group - %s\n", tolower($1), $1 }' > "$subsets"
  for b in $basins; do
    [[ $b =~ ^[0-9]+$ ]] || die "SWEEP_BASINS: $b is not a top-level watershed code"
    echo "sw_basin_$b basin $b -"
  done >> "$subsets"
  # every narrowing code must name a subset, and there must be one: an empty list
  # would otherwise merge into nothing and empty the manifest
  local c
  for c in $groups_only; do
    grep -q "^sw_[a-z]* group - $c\$" "$subsets" || die "SWEEP_GROUPS: $c is no watershed group in the tree (codes are upper case, space-separated)"
  done
  [ -s "$subsets" ] || die "nothing to export"
  # a subset named twice (a basin given twice) is exported once
  awk '!seen[$1]++' "$subsets" > "$subsets.u" && mv "$subsets.u" "$subsets"
  echo "$(wc -l < "$subsets" | tr -d ' ') subsets"

  # the tree build these files come from, recorded in the manifest's first line;
  # a narrowed export merges only into a manifest of the same build. (What ties a
  # copied file to the manifest on another machine is its md5.)
  local build
  build=$(psql "$DATABASE_URL" -X -q -A -t -v ON_ERROR_STOP=1 -c \
    "SELECT count(*) || ' ' || md5(string_agg(linear_feature_id || ':' || upstream_area_ha, ',' ORDER BY linear_feature_id))
     FROM whse_basemapping.fwa_stream_networks_mainflow_tree")

  {
    echo '\pset format unaligned'
    echo '\pset fieldsep '"'\t'"
    echo '\pset tuples_only on'
    while read -r name kind wscode grp; do
      printf '\\set name %s\n\\set wscode %s\n\\set grp %s\n\\i sql/ssnbler_outlets.sql\n' "$name" "$wscode" "$grp"
    done < "$subsets"
  } > "$psqlin"
  psql "$DATABASE_URL" -X -q -v ON_ERROR_STOP=1 -f "$psqlin" 2> "$dir/sweep_outlets.err" | awk -F'\t' 'NF == 10' > "$outlets"
  [ "$(wc -l < "$outlets")" -eq "$(wc -l < "$subsets")" ] || die "the outlet counts did not come back for every subset ($outlets)"
  # a subset with no tree lines (a basin code that names none) is refused before any
  # file is rewritten
  local empty
  empty=$(awk -F'\t' '$2 == 0 { printf "%s ", $1 }' "$outlets")
  [ -z "$empty" ] || die "no tree lines in: $empty"

  local tmp=$manifest.tmp
  if [ -n "$narrowed" ] && [ -f "$manifest" ]; then
    [ "$(head -1 "$manifest" | sed 's/^# tree: \(.*\)  exported: .*/\1/')" = "$build" ] \
      || die "$manifest is from another tree build; export everything (unset SWEEP_GROUPS and SWEEP_BASINS)"
    # keep every row this export does not replace
    # FILENAME, not NR == FNR, which an empty first file would turn true for the manifest
    awk 'FILENAME == ARGV[1] { redo[$1] = 1; next } /^#/ || /^name,/ || !(substr($0, 1, index($0, ",") - 1) in redo)' \
      "$subsets" "$manifest" > "$tmp"
  else
    {
      echo "# tree: $build  exported: $(date -u +%FT%TZ)"
      echo "name,kind,wscode,grp,lines,md5,outlets,outlet_segments,onward,edge,dead_end,cut_off,no_parent,near_1m,path,est_gb,est_topology_min,est_area_min,area"
    } > "$tmp"
  fi
  while read -r name kind wscode grp; do
    SSNBLER_EXPORT=only SSNBLER_AREA=1 ./ssnbler_check.sh 1 "$name" "$wscode" "$grp" > /dev/null \
      || die "export of $name failed"
    local o lines est area
    o=$(awk -F'\t' -v n="$name" '$1 == n { print; exit }' "$outlets")
    lines=$(echo "$o" | cut -f2)
    [ "$(ogrinfo -ro -q -sql "SELECT count(*) AS n FROM streams" "$dir/$name.gpkg" | awk '/n \(Integer/ { print $NF }')" = "$lines" ] \
      || die "$name: the GeoPackage does not hold the $lines lines the outlet count saw"
    est=$(estimates "$lines")
    area=1
    # a basin gets the area step only where afv_edges should take two hours or less
    [ "$kind" = group ] || [ "$(echo "$est" | cut -d, -f4)" -le 120 ] || area=0
    echo "$name,$kind,$wscode,$grp,$lines,$(md5_of "$dir/$name.gpkg"),$(echo "$o" | cut -f3- | tr '\t' ','),$est,$area" >> "$tmp"
    echo "$name $lines lines"
  done < "$subsets"
  mv "$tmp" "$manifest"
  echo "wrote $manifest"
}

# one manifest row as shell assignments
row() {
  awk -F, -v n="$1" '!/^#/ && $1 == n {
    printf "kind=%s wscode=%s grp=%s lines=%s md5=%s outlets=%s area=%s\n", $2, $3, $4, $5, $6, $7, $19; found = 1 }
    END { exit !found }' "$manifest"
}

# the exit status of a name's last matching line in runs.log, or nothing: on the
# fork, with the manifest's GeoPackage md5, expected outlets and area flag
last_exit() {
  [ -f "$dir/runs.log" ] || return 0
  awk -v n="$1" -v fork="$fork" -v md5="gpkg_md5=$2" -v ex="expected=$3" -v ar="area_step=$4" '
    $3 == n && index($0, fork) && index(" " $0 " ", " " md5 " ") && index(" " $0 " ", " " ex " ") && index(" " $0 " ", " " ar " ") {
      for (i = 4; i <= NF; i++) if ($i ~ /^exit=/) e = substr($i, 6) }
    END { print e }' "$dir/runs.log"
}

run_list() {
  local list=$1 cap=$2
  [ -f "$list" ] || die "no list $list"
  [[ $cap =~ ^[1-9][0-9]{0,3}$ ]] || die "cap_gb must be a whole number of GB"
  [ -f "$manifest" ] || die "no $manifest: run export on the database machine and copy data/ssnbler here"
  local sha
  sha=$(Rscript -e 'cat(substr(packageDescription("SSNbler")$RemoteSha, 1, 7))' 2> /dev/null || true)
  [ "$sha" = "$fork_sha" ] \
    || die "SSNbler here is not the pinned fork ($fork); install it: Rscript -e 'pak::pak(\"$fork\")'"
  local name kind wscode grp lines md5 outlets area e est gb n rc r
  grep -v '^[[:space:]]*\(#\|$\)' "$list" | while read -r name; do
    r=$(row "$name") || { echo "$name: not in the manifest" | tee -a "$dir/sweep_skipped.log"; continue; }
    eval "$r"
    e=$(last_exit "$name" "$md5" "$outlets" "$area")
    case $e in 0 | 1 | 6) echo "$name: done (exit $e)"; continue ;; esac
    est=$(estimates "$lines")
    gb=$(echo "$est" | cut -d, -f2)
    if awk -v g="$gb" -v c="$cap" 'BEGIN { exit !(g > c) }'; then
      echo "$(date '+%F %T') $name needs a larger machine: estimated $gb GB, cap $cap GB" | tee -a "$dir/sweep_skipped.log"
      continue
    fi
    # the copied file is the exported one
    [ "$(md5_of "$dir/$name.gpkg" 2> /dev/null || true)" = "$md5" ] \
      || { echo "$name: $dir/$name.gpkg is missing or not the exported file (md5)" | tee -a "$dir/sweep_skipped.log"; continue; }
    n=$(ogrinfo -ro -q -sql "SELECT count(*) AS n FROM streams" "$dir/$name.gpkg" | awk '/n \(Integer/ { print $NF }') || n=""
    [ "$n" = "$lines" ] || { echo "$name: $n lines, the manifest says $lines" | tee -a "$dir/sweep_skipped.log"; continue; }
    rc=0
    SSNBLER_EXPORT=0 SSNBLER_AREA=$area ./ssnbler_check.sh "$cap" "$name" "$wscode" "$grp" "$outlets" < /dev/null || rc=$?
    # 2: another run holds the lock (or it cannot be taken), or the arguments are wrong; going on would skip the rest
    [ "$rc" -ne 2 ] || die "$name: ssnbler_check.sh exited 2; stopping"
    case $rc in 129 | 130 | 131 | 143) die "stopped by a signal" ;; esac
  done
}

report() {
  [ $# -ge 1 ] || die "usage: ./ssnbler_sweep.sh report <mac|cloud>:<runs.log> ..."
  [ -f "$manifest" ] || die "no $manifest"
  # a manifest with no rows would give a report of no rows that reads as complete
  [ "$(grep -vc '^#\|^name,' "$manifest")" -gt 0 ] || die "$manifest has no rows"
  local arg kind file lines
  # global, not local: the EXIT trap runs after this function has returned
  report_tmp=$(mktemp "${TMPDIR:-/tmp}/sweep_runs.XXXXXX")
  trap 'rm -f "$report_tmp"' EXIT
  local tmp=$report_tmp
  for arg in "$@"; do
    kind=${arg%%:*}
    file=${arg#*:}
    [[ $kind == mac || $kind == cloud ]] || die "$arg: say mac:<file> or cloud:<file>"
    [ -r "$file" ] || die "cannot read $file"
    awk -v k="$kind" -v fork="$fork" '$3 ~ /^sw_/ && index($0, fork) { print k "\t" $0 }' "$file" >> "$tmp"
  done
  # only lines that match the manifest: its GeoPackage md5, expected outlets and
  # area flag (a line from another export or a hand run never counts)
  awk 'FILENAME == ARGV[1] {
      if ($0 !~ /^#/ && $0 !~ /^name,/) { split($0, m, ","); want[m[1]] = " gpkg_md5=" m[6] " expected=" m[7] " area_step=" m[19] " " }
      next
    }
    {
      split($0, t, "\t"); split(t[2], w, " "); n = w[3]; ok = (n in want)
      if (ok) { split(want[n], k, " "); for (i = 1; i <= 3; i++) if (!index(" " t[2] " ", " " k[i] " ")) ok = 0 }
      if (ok) print; else dropped++
    }
    END { if (dropped) print dropped " lines on the fork do not match the manifest (another export, a hand run or an older line format) and are left out" > "/dev/stderr" }' \
    "$manifest" "$tmp" > "$tmp.m" && mv "$tmp.m" "$tmp"
  [ -s "$tmp" ] || die "no sweep line on the fork that matches the manifest in any of these logs"
  local out=ssnbler_sweep.csv
  [ "${REPORT_PARTIAL:-0}" = 0 ] || out=$dir/sweep_status.csv
  # the temperature stations in each group, where data/ssnbler/station_groups.csv
  # (group,count; it lists only groups that hold one, so a group absent from it
  # holds none) is there. Without it the column is empty, never 0, and says so.
  local stations=$dir/station_groups.csv
  if [ ! -e "$stations" ]; then
    echo "no $stations: the stations column is left empty" >&2
    stations=""
  else
    # present, so it must be what it says: CODE,count lines and nothing else (an
    # empty, header-only or tab-separated file would key no group and read 0 for all)
    [ -r "$stations" ] && [ -s "$stations" ] || die "$stations is unreadable or empty; remove it to leave the column empty"
    ! grep -qvE '^[A-Z]+,[0-9]+$' "$stations" \
      || die "$stations has a line that is not CODE,count: $(grep -vE '^[A-Z]+,[0-9]+$' "$stations" | head -1)"
  fi
  # last line per name by its date and time; the manifest's rows in its order
  sort -t$'\t' -k2,2 -s "$tmp" | awk -F'\t' -v partial="${REPORT_PARTIAL:-0}" -v out="$out" -v stfile="$stations" '
    function grab(re, s,    m) { if (match(s, re)) return substr(s, RSTART, RLENGTH); return "" }
    function num(re, s,    t) { t = grab(re, s); sub(/^[^0-9]*/, "", t); return t }
    function q(s) { if (s ~ /[,"]/) { gsub(/"/, "\"\"", s); return "\"" s "\"" } return s }
    FNR == NR {
      split($2, w, " "); name = w[3]; line[name] = $2; machine[name] = $1; next
    }
    /^#/ || /^name,/ { next }
    {
      split($0, m, ","); name = m[1]; order[++nn] = name; mrow[name] = $0
    }
    END {
      if (stfile != "") {
        while ((getline st < stfile) > 0) { split(st, sv, ","); nst[sv[1]] = sv[2] }
        for (i = 1; i <= nn; i++) { split(mrow[order[i]], m, ","); if (m[2] == "group" && (m[4] in nst)) hit++ }
        if (!hit) { print stfile " names none of the manifest'"'"'s groups" > "/dev/stderr"; exit 1 }
      }
      print "name,kind,wscode,grp,lines,stations,sql_outlets,onward,edge,dead_end,cut_off,no_parent,near_1m,exit,r_exit,path,ssnbler_outlets,node_errors,relationships,peak_gb,minutes,area,ssnbler,machine,date" > out
      missing = 0
      for (i = 1; i <= nn; i++) {
        name = order[i]; split(mrow[name], m, ",")
        s = line[name]
        if (s == "") { missing++; print name ": no fork line" > "/dev/stderr" }
        split(s, w, " ")
        area = grab("area: .* ssnbler: ", s); sub(/ ssnbler: $/, "", area); sub(/^area: /, "", area); sub(/ +$/, "", area)
        build = grab("ssnbler: .*$", s); sub(/^ssnbler: /, "", build)
        printf "%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n",
          name, m[2], m[3], m[4], m[5], (m[2] == "group" && stfile != "" ? nst[m[4]] + 0 : ""), m[7], m[9], m[10], m[11], m[12], m[13], m[14],
          num("exit=[0-9]+", s), num("r_exit=[0-9]+", s), substr(grab("path=[a-z?]+", s), 6),
          num("outlets: [0-9]+", s), num("node errors: [0-9]+", s), num("relationships: [0-9]+", s),
          substr(grab("peak_gb=[0-9.]+", s), 9), num("minutes=[0-9]+", s), q(area), q(build),
          (s == "" ? "" : machine[name]), w[1] >> out
      }
      if (missing && !partial) { print missing " names have no fork line; REPORT_PARTIAL=1 writes a status file instead" > "/dev/stderr"; exit 1 }
    }' - "$manifest" || { [ "${REPORT_PARTIAL:-0}" = 1 ] || rm -f "$out"; die "report not written"; }
  lines=$(($(wc -l < "$out") - 1))
  echo "wrote $out ($lines rows)"
}

case ${1:-} in
  export) [ $# -eq 1 ] || die "usage: ./ssnbler_sweep.sh export"; export_all ;;
  run) [ $# -eq 3 ] || die "usage: ./ssnbler_sweep.sh run <list> <cap_gb>"; run_list "$2" "$3" ;;
  report) shift; report "$@" ;;
  *) die "usage: ./ssnbler_sweep.sh export | run <list> <cap_gb> | report <mac|cloud>:<runs.log> ..." ;;
esac
