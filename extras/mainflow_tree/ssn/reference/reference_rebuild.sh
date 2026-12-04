#!/bin/bash
set -euo pipefail

# Rebuild the reference Nechako network and site matrices from
# NewGraphEnvironment/fish-passage-22b at e141e05 (SSN-distances-temp.R), with its
# data access pointed at a local fwapg database (NewGraphEnvironment/fwapg#62).
#
#   ./reference_rebuild.sh
#
# Needs DATABASE_URL, git, and wet's cached copy of Zenodo 6426024 (any
# wet::wet_temp_daily() call on an NHG site fetches it). Clones the reference into
# a temporary directory, cuts the lines it reruns (6-606: sites, network,
# connectivity, distances; 712-719: euclidean distance) and runs
# reference_rebuild.R on them, which writes the outputs beside this script.
# Nothing of the reference's code is kept here. See README.md.

ref=https://github.com/NewGraphEnvironment/fish-passage-22b.git
sha=e141e05
cd "$(dirname "$0")"
[ -n "${DATABASE_URL:-}" ] || { echo "DATABASE_URL is not set" >&2; exit 2; }

tmp=$(mktemp -d "${TMPDIR:-/tmp}/reference_rebuild.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
git clone -q "$ref" "$tmp/ref"
git -C "$tmp/ref" checkout -q "$sha"
src=$tmp/ref/SSN-distances-temp.R
# the cut lines must be the ones read for this script: the first and last of each
grep -q '^points <- *$' <(sed -n 6p "$src") || { echo "line 6 of SSN-distances-temp.R moved" >&2; exit 1; }
grep -q 'downstream_hydrologic_distance + t(downstream_hydrologic_distance)' <(sed -n 606p "$src") || { echo "line 606 moved" >&2; exit 1; }
grep -q '^# Calculate euclidean distances' <(sed -n 712p "$src") || { echo "line 712 moved" >&2; exit 1; }
grep -q '^colnames(euclidean_distance)' <(sed -n 719p "$src") || { echo "line 719 moved" >&2; exit 1; }
sed -n 6,606p "$src" > "$tmp/ref_body.R"
sed -n 712,719p "$src" > "$tmp/ref_euclid.R"

Rscript reference_rebuild.R . "$tmp" 2>&1 | tee "$tmp/run.log" | grep -E '^(fwa_|sites:)' || true
grep -q '^sites: ' "$tmp/run.log" || { echo "the rebuild failed:" >&2; tail -20 "$tmp/run.log" >&2; exit 1; }
