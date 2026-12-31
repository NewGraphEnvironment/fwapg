## PCIC routed streamflow on FWA streams

The [Pacific Climate Impacts Consortium](https://www.pacificclimate.org) (PCIC) publishes daily streamflow
routed by Raven (driven by VIC-GL runoff) for about 48,700 sub-basin outlets covering the Fraser, Peace,
Columbia, Kettle, Okanagan and BC coast domains (no Liard). It is served through PCIC's hydromosaic API, on
PCIC's own river network (`subid` / `dowsubid`), which shares no key with the FWA.

This job crosswalks PCIC's outlets onto FWA streams and derives a flow climatology (per calendar day,
month and, optionally, week) for every FWA stream segment below or within PCIC's network, for one PCIC run
at a time: a model, a scenario and the years averaged. With `DAYS=1` it also keeps every day of every
year of the model's series, per sub-basin, as one parquet file a year, so that flow on any segment can be
read for one year, or each year of a window. Unlike `extras/discharge` (annual, three basins, unrouted
gridded runoff accumulated on the FWA), flow here is PCIC's routed flow at placed outlets wherever PCIC's
network and the FWA agree, with only the flow generated between outlets distributed by FWA drainage area.


## Requirements

- `curl`, `jq`
- `ogr2ogr` (GDAL)
- `cdo` and `ncdump` (netCDF)
- `uv`, for `DAYS=1` and `pcic_test.sh` (`pcic_days.py` declares its Python dependencies inline:
  netCDF4, numpy, pyarrow)
- an fwapg database with `fwa_streams_watersheds_lut` and `fwa_watersheds_upstream_area` loaded


## Processing

    ./pcic_crosswalk.sh                                   # PNWNAmet, historical, 1951-2012, monthly
    YEARS=1981/2010 WEEKLY=1 ./pcic_crosswalk.sh          # 1981-2010, monthly and weekly
    MODEL=CNRM-ESM2-1 SCENARIO="historical, ssp245" YEARS=2041/2070 ./pcic_crosswalk.sh
    DAYS=1 ./pcic_crosswalk.sh                            # also the per-year days, 1950-2012
    FETCH_ONLY=1 ./pcic_crosswalk.sh                      # fetch and keep the series only

The run is set by the environment:

| variable   | default      | |
|------------|--------------|---|
| `MODEL`    | `PNWNAmet`   | hydromosaic model: `PNWNAmet` (observed weather, 1950-2012), or one of 9 CMIP6 GCMs (`CNRM-ESM2-1`, `FGOALS-g3`, `IPSL-CM6A-LR`, `MIROC-ES2L`, `MPI-ESM1-2-HR`, `MRI-ESM2-0`, `NorESM2-LM`, `TaiESM1`, `UKESM1-0-LL`; 1950-2100) |
| `SCENARIO` | `historical` | `historical` for PNWNAmet; `historical, ssp245` or `historical, ssp585` for a GCM |
| `YEARS`    | `1951/2012`  | the years averaged, first/last. Day 1 of a run is a model start-up artefact, so avoid 1950 |
| `WEEKLY`   | `0`          | `1` also builds weekly flow. Monthly flow is always built, and is what the QA tests |
| `DAYS`     | `0`          | `1` also writes the per-year sub-basin days of every year of the model's series, and their catalogue `pcic.series` (step 8). Needs a committed tree: the catalogue names the commit |
| `FETCH_ONLY` | `0`        | `1` stops once every batch's series is fetched and kept, building nothing |

The job checks that hydromosaic lists the model and scenario before fetching. Runs share the `fwapg.pcic_*`
staging tables and `fwapg.blk_paths`: run them one at a time.

A monthly run took 1 h 15 min (2026-10-17, local Docker PostgreSQL 17.5 on a 128 GB machine): 4 min paging the network,
19 min fetching the series, 32 min from the blue line paths to monthly flow, and 21 min for QA, the swap into `pcic` and the
`.csv.gz` files. `WEEKLY=1` took 2 h 53 min, most of the difference being the swap of 175.6M weekly rows (79 min) and the
fetch (27 min, network-bound). `DAYS=1` took 3 h 15 min (2026-10-27, same machine, from the kept NetCDF, with
another job sharing the database server): about 1 h for the monthly run, 2 h 8 min for the 63 years four at once
(a year's steps took 4.9 to 10.6 min, median 7.6), and 7 min for their QA and catalogue. The job:

1. **Network.** Pages PCIC's `rivers` and `lakes` collections from `bbox-server` (BC Albers) into
   `data/`, and loads them. Each river segment's outlet is the end that touches its downstream feature
   (`dowsubid`); segments carry no direction otherwise. A lake's outlet is the upstream end of the river
   that drains it.
2. **Series.** Downloads the run's daily streamflow for every outlet through the hydromosaic bulk
   endpoint (NetCDF, 500 outlets per request, one domain per request; batches are halved on a
   mixed-domain 422, or on repeated failure while above 50 outlets). Each batch is reduced to the mean
   flow of each calendar day over `YEARS` with `cdo ydaymean`, which bins by month and day (Feb 29 is a
   bin of its own). Each batch's NetCDF (every day of the model's series, about 180 KB per outlet) is
   kept in `data/nc/<model>_<scenario>/` (e.g. `data/nc/PNWNAmet_historical/`), so another period, or
   the per-year days (`DAYS=1`), derive from it without fetching again. The climatology is cached per
   run in `data/daily/<run>/` (`<run>` is e.g. `pnwnamet_historical_1981-2010`), and the batch lists,
   with their split and missing-outlet markers, in `data/series/<model>_<scenario>/`, so a run resumes
   where it stopped. A series with a missing day in `YEARS` stops the job, as do more than 100 outlets
   with no series (28 for PNWNAmet, listed in `data/series/<model>_<scenario>/missing.txt`).
   `FETCH_ONLY=1` stops the job once every batch is fetched. Months and
   weeks are averages of the calendar days, each day weighted by how often it occurs in `YEARS`
   (`sql/pcic_crosswalk01_days.sql`), which reproduces `cdo ymonmean` to float precision.
3. **Snapping.** Up to 5 FWA candidates per outlet within 150 m, one per blue line: `FWA_IndexPoint`'s
   search, with unusable segments excluded *before* the nearest segment of each blue line is picked.
   About 1% of outlets sit on a vertex two segments of one blue line share; they take the segment starting
   there (FWA measures run from a segment's downstream end up to, not including, its upstream end), which
   at a tributary junction is the segment above it. That is right where the tributary is the outlet's PCIC
   sibling. Where it carries the outlet's own PCIC child (or a descendant anchored to it through unplaced
   children; 6 outlets in the 2026-10 build), the outlet's flow includes the tributary, so after placement
   (step 5) it moves to the nearest usable segment below the junction on its blue line, 1 mm inside the
   segment's upper end: the next segment, or up to 100 m down where that one has no fundamental watershed.
   Excluded: subsurface flow edges (`1425`), streams off the network (watershed codes under `999`) or
   with no local code, and segments with no fundamental watershed. (`FWA_IndexPoint` keeps one segment
   per stream, so filtering its output loses the whole stream when its nearest segment is unusable:
   651 streams with a usable segment in reach. Since migration `202612311002` it has options to leave
   out the `999` and no-local-code segments first, but not `1425` or segments with no fundamental
   watershed.) A candidate on a side
   channel also gets its main stem (within 1 km) as a candidate, which the outlets above choose between
   in placement: PCIC's network is single-threaded, and a point on a side channel receives only that
   channel's water, but FWA often codes a tributary's last reach as a side channel of the river it joins. Outlets sit at confluences, so the point snapped is
   up to 100 m back up the PCIC segment rather than the junction itself.

   Every position comparison in the job ("is b on or upstream of a?") uses the downstream path of each FWA
   blue line (`fwapg.blk_paths`, rebuilt at this step by `extras/blue_line_paths`, which the main-flow tree job
   also rebuilds: do not run the two jobs at the same time): the chain of blue lines its water passes to the sea, with the
   measure at which it joins each. A main stem joins the main stem of its parent watershed code at the
   segment whose local code equals its watershed code, unless its mouth enters a side channel of that
   main stem, in which case it joins where the side channel rejoins. Otherwise (and for side channels) a
   line joins the line its mouth touches, within 1 m, including a braid that rejoins its main stem
   through a sibling braid; a side channel that touches nothing joins its own main stem (at the segment
   with its lowest local code, or the nearest point within 1 km). Other lines whose mouths touch nothing
   at or below their own code have no path.
   `FWA_Upstream` is not used: it orders positions by comparing local codes, and local codes nest more than one level deep, run
   out of order along blue lines, and are compared across main and side channels, each of which put
   outlets on the wrong side of tributaries.
4. **Placement.** Outlets are placed from each tree's root upward so that every outlet lies on or upstream
   of the nearest placed outlet below it, keeping PCIC's routing chain intact on the FWA. Among valid
   candidates an outlet takes the one most of the PCIC network above it agrees with (outlets up to three
   levels above whose near candidates lie on or upstream of it), then the nearest. An outlet with no series is not placed (`no_series`). An outlet with no valid candidate is
   left unplaced (`broken_chain`); where the outlet that broke carries most of its parent's network and
   fits once the parent is skipped, the parent is `demoted` instead and placement reruns, until stable.
   Where PCIC's water leaves a lake by another route than the FWA's, no outlet above the lake's outlet can
   hold the chain. Such an outlet is listed by hand in `sql/pcic_crosswalk03_diversions.sql`, and placed at
   the FWA's exit from the lake (its lowest segment on the line that drains it) whatever its anchor, and
   never demoted. The outlets above then place against the FWA as usual. The job refuses a listing that
   is not a PCIC lake outlet with a series, whose exit placement could not use or has another line joining
   at its vertex, whose two routes reach the same placed outlet first (its exit must drain to one placed
   outlet on the FWA, and its water reach another in PCIC's tree), or whose receiving outlet is not the
   highest placed outlet on its segment. One is listed: the Nechako Reservoir (below).
5. **Flow at outlets.** Per calendar day. PCIC's network and the FWA do not always join streams at the same place, so
   PCIC's outflows are not used as they stand. Each PCIC outlet's local runoff (its outflow minus its PCIC
   children's) is given to the sub-basin of the outlet, or of its nearest placed PCIC ancestor if it is
   unplaced, and accumulated down the FWA tree of placed outlets (`fwa_parent_subid`, the nearest placed
   outlet downstream on the FWA). Where the networks agree, the accumulated flow at an outlet is PCIC's
   outflow; where they do not, flow follows the FWA. A listed diversion is the exception: its flow goes
   to its nearest placed PCIC ancestor, where PCIC sends it, so its `fwa_parent_subid` is that outlet.
6. **Segments.** Each FWA segment belongs to the sub-basin of the nearest placed outlet on or below it.
   Its weights (`pcic.segment_weights`) are that sub-basin (`subid`), the outlets directly above the
   sub-basin whose water passes the segment (`upstream_subids`) and the share of the sub-basin's local
   runoff that passes it. For any period (a month, a week, a day or a window),

       q = greatest(sum(q_acc of upstream_subids) + q_local(subid) * share, 0)
       share = (A - sum(A of upstream_subids)) / A_local

   where `q_acc` is accumulated flow, `q_local` the runoff given to the sub-basin, `A` FWA upstream area
   and `A_local` the sub-basin's own FWA area. At the segment an outlet is placed on, `q` is the outlet's
   accumulated flow. Water from another blue line passes a segment only if it joins above the segment's
   start: a tributary's junction is the start of the main-stem segment above it, so its flow steps up on
   the segment below the junction. In the same way, a tributary's segments belong to the nearest placed
   outlet whose segment starts below its junction. Local runoff can be negative over a period (routing
   losses, and water in transit between outlets), so `q` is clamped at zero, per period, after the
   period's flows are averaged. A diversion's area belongs to the sub-basin its exit drains to on the
   FWA, whose segments below the exit lose the diversion's area from their share and do not carry its flow;
   its flow joins at its PCIC ancestor's own segment. The job builds monthly flow and, with `WEEKLY=1`,
   weekly flow this way (`sql/pcic_crosswalk08_periods.sql`, `sql/pcic_crosswalk09_discharge.sql`).
7. **QA and export.** Runs the tests in `sql/qa.sql` (and `sql/qa_weekly.sql` with `WEEKLY=1`) and
   stops, keeping the staging tables, if any fails; then prints `sql/qa_report.sql` and the clamped rows
   per period (`sql/qa_report_clamped.sql`), swaps the run into the `pcic` schema in one transaction
   (`sql/pcic_export.sql`, below), writes each table to `.csv.gz`, and drops the `fwapg.pcic_*` staging
   tables (after step 8). Kept for review: the QA tables `fwapg.pcic_qa_drainage` and `fwapg.pcic_qa_following`
   (the drainage and line-following checks below), `fwapg.pcic_qa_flow` (mean annual flow at each placed
   outlet, PCIC's and accumulated on the FWA) and `fwapg.pcic_qa_gauges` (`qa_gauges.sh`), and the
   staging tables `fwapg.pcic_qa_outlets` and `fwapg.pcic_qa_candidates` (outlet and probe points, every
   FWA candidate), which `review_build.sh` reads, and `fwapg.pcic_qa_diversions` (the listed diversions
   with their exits and position parents, which `pcic.fwa_crosswalk` does not hold: a sub-basin's local
   area takes a diversion's off its position parent, not its `fwa_parent_subid`). `fwapg.pcic_qa_build` holds the md5 of the crosswalk
   they were built with, and the run their flows are from; the job drops it and `pcic_qa_gauges` when it
   starts. Build the reference run (the defaults) last before a review: the review's strata use flow.
8. **Per-year days** (`DAYS=1`). For each year of the model's series (1950-2012 for PNWNAmet; 1950 is
   the model's start-up year, kept so the series is whole, and best left out of an analysis),
   `days_build.sh` reads the year from the kept NetCDF (`pcic_days.py rows`), runs it through the
   climatology's own steps (`sql/pcic_crosswalk06_daily.sql`: local runoff, then accumulation down the FWA
   tree) and writes `data/days/<model>_<scenario>/pcic.subbasin_days.<model>_<scenario>.<year>.parquet`
   (`pcic_days.py parquet`), with the md5 of the crosswalk and the fwapg commit in the file's metadata.
   Four years are built at once, each in tables of its own. A year's file is kept, so a rerun resumes,
   only while it was routed on this crosswalk by the same per-year code and is newer than every NetCDF;
   otherwise it is rebuilt. The job runs a copy of its SQL and scripts taken at the start, so an edit
   during a run does not reach it. `sql/qa_days.sql` then reads the files back and checks that
   their mean over `YEARS` is the run's climatology, `fwapg.pcic_subbasins_daily`, within float32
   rounding (`2^-23` of the bin's mean magnitude, plus 1e-9 m³/s), and, when every year was built in the
   run, that the years' float64 monthly means average to the run's monthly sub-basin flow at 1e-9; a
   failure stops the job before the catalogue is written. `sql/qa_report_days.sql` prints the closeness
   and, per year, the mid-network segment-months clamped at zero. The catalogue, `pcic.series`, lists each
   file with its fingerprint (`sql/pcic_export_days.sql`), refusing a year with no file, a file of another
   year, and a crosswalk unlike the runs'.

`./pcic_test.sh` tests the steps from the sub-basin daily flow and the weights on, on a fixture of four
sub-basins and seven segments, in about 35 seconds and with no download: the day bins and weeks, monthly
and weekly flow against the mean of every day's routed flow, the window query below, what the export
writes, and the refusals in the export and the loads. On a second fixture (five outlets in two synthetic
NetCDF files in hydromosaic's layout, 2001-2003) it tests the per-year days: the job's own NetCDF
reduction against `pcic_days.py rows`, accumulation (`06_daily`) against flows computed by hand on a PCIC
and an FWA tree that disagree, each year's file against its flows by hand at float32, the catalogue line,
`sql/qa_days.sql` passing and failing, `sql/qa_report_days.sql`'s clamp count against
`pcic_crosswalk09_discharge.sql`'s formula, and the refusals of `pcic_days.py` and
`sql/pcic_export_days.sql`. Placement and the weights are not tested here; `sql/qa.sql` checks them on a
build. It needs `uv`, `cdo`, `ncdump` and a PostgreSQL 15+ server in `PGSERVER`, a URL with no database
(e.g. `postgresql://postgres:postgres@localhost:5432`), and creates and drops the scratch databases
`pcic_test`, `pcic_test_load` and `pcic_test_days` on it. Run it after changing
`sql/pcic_crosswalk01_days.sql`, `06_daily`, `08`, `09`, `sql/pcic_export.sql`,
`sql/pcic_export_days.sql`, `sql/qa_days.sql`, `sql/qa_report_days.sql`, `pcic_days.py`, `days_build.sh`,
`../../load/pcic_schema.sql`, `pcic.sql` or `pcic_run.sql`, or the window query.

To check against every Water Survey of Canada gauge in BC with discharge in the run's years (needs the
run in `pcic.discharge_monthly` and the job's `data/` cache; writes `data/qa_gauges.csv`; the run is set
as for the job, and gauge pages are cached per period in `data/wsc/<period>/`):

    ./qa_gauges.sh
    YEARS=1981/2010 ./qa_gauges.sh

At each gauge it compares PCIC's own flow at the nearest PCIC segment (no crosswalk involved) with
the flow on the FWA segment at the gauge, which isolates crosswalk error from PCIC's model error, and
both with the gauge. In the 2026-10 build, at 538 gauges: FWA flow within 10% of PCIC's at 497
(207 of 210 gauges of 100-1,000 km², 135 of 139 of 1,000-10,000 km²); 11 more where another PCIC
branch at the confluence matches; 30 disagree, 25 of them under 100 km². The FWA stream picked by
drainage area matched the gauge's area within 10% at 559 of 603 gauges. Those are 1951-2012; over 1981-2010, at 431
gauges: FWA within 10% of PCIC at 404, 9 more on another branch, 18 disagree (16 under 100 km²), and PCIC over observed
has a median of 0.988 (0.949 over 1951-2012). One gauge in detail:

    ./qa_gauge.sh 08EE003

The job's QA step also checks drainage size at every placed outlet (`sql/qa_drainage.sql`, written to
`data/qa_drainage.csv`), which flow agreement cannot: a chain of outlets shifted onto a neighbouring
stream still adds up. PCIC publishes no sub-basin areas, so PCIC's drainage is measured as its upstream
river length and its mean flow, each per FWA km² at the placed segment and normalised by the watershed
group's median (the province's, for groups with fewer than 20 main-stem placements). An outlet is flagged `small` (both < 0.2: a small PCIC outlet on a much bigger FWA
stream) or `big` (both > 5). Side channels are not checked: the watershed lookup gives them their main
river's area. In the 2026-10 build: 218 `small` and 127 `big` of 37,517 main-stem placements, with 85
of the 88 outlets carrying more than 10 times PCIC's flow among the `small`. Seeded errors (the Nicola
main stem on Clapperton Creek; outlets moved onto streams with 10 times, or a tenth of, the area) are
flagged; a wrong stream of similar size (within about 5 times) is not. Flags are a review list
(NewGraphEnvironment/fwapg#8): lake connector lines, double-line river construction lines and regulated
flow (the Cheslatta River) trip it too.

The drainage check cannot see a wrong stream of similar size; the line-following check
(`sql/qa_following.sql`, written to `data/qa_following.csv`) can. For each placed river outlet, the part
of its PCIC segment between 100 m and 1 km from the outlet (the first 100 m runs through the confluence,
where both branches are near) is compared with the FWA line of each candidate: the share of it within
50 m of the line. A side channel and its main stem count as one river. An outlet is flagged
`follows_other` where another river's line follows the segment better by more than half its length, and
`follows_none` where no candidate's line follows more than a fifth of it (the right stream may be beyond
the candidates, or the networks differ there); with under 100 m of segment it is `unmeasured`. Lake
outlets are not checked: they have no segment of their own. In the 2026-10 build: of 37,752 placed river
outlets, 248 `follows_other` and 188 `follows_none`, and 773 unmeasured. The placed river's share has a
median of 1.0 and a 5th percentile of 0.91. The gap between the other river's share and the placed
river's is bimodal, and the 0.5 margin falls in the gap (31 outlets between 0.2 and 0.6). 178 of the 248 are
in no other flag list (drainage, or a gauge where FWA and PCIC differ by more than 10%). Seeded errors (every outlet that passes, moved onto another river's candidate)
are flagged at 99.6% of 12,848 seeds within 5 times the placed stream's area, and 99.5% of 32,765 others.
That covers the case where the right line is among the candidates; the review below measures the rest.


## Visual review

Automatic checks find outlets that look wrong; they do not say how often a placement is wrong. That
comes from a person looking at a random sample on a map (NewGraphEnvironment/fwapg#8). After the job and
`qa_gauges.sh`:

    ./review_build.sh

draws 60 random placed outlets and 12 from each of five strata, each drawn separately (2026-10 build:
119 outlets, population in brackets):

- `random`: placed outlets (37,667), the only stratum the network's error rate comes from
- `following`: flagged by the line-following check (434)
- `rank_gt1`: placed on a candidate other than the nearest (608)
- `unplaced`: left unplaced with a candidate, `broken_chain` or `demoted` (1,028)
- `confluence`: placed within 200 m, along the stream, of a junction with a tributary of at least the
  same stream order, or of its own line's mouth (7,001). Any junction would take 74% of placements
- `flagged`: drainage `small` or `big`, more than 10 times PCIC's flow, or the PCIC outlet at a gauge
  where the FWA and PCIC disagree (380)

The draw is an md5 order of a fixed seed, so the same build draws the same sample. It writes:

- `data/review/review.gpkg`: the `review` layer, one point per outlet at its PCIC outlet, with
  `review_id` (also the working order) and the form: `verdict` (`right`, `wrong_stream`,
  `wrong_position`, `should_not_be_placed`, `should_be_placed`), `confidence` (`low`, or blank for
  high) and `note`. Context: the outlet's PCIC segment and probe point, PCIC rivers and lakes, every FWA
  candidate (unranked), the placed position and the FWA streams within 2 km. Nothing in it says why an
  outlet was drawn: no `subid`, stratum, rank or flag. For an unplaced outlet, `right` means it was
  rightly left unplaced.
- `data/review/flags.csv`: the strata and automatic flags per `review_id`, for after the review. Each
  row carries the `sample_id`: `review_id` is reassigned by every draw.
- `review/sample_design.csv` (committed, and copied beside the GeoPackage): `review_id`, `subid` and each
  stratum the outlet is in, `drawn` where that stratum drew it. The GeoPackage's `sample` table holds
  its md5. A new draw stops rather than replace it.

It refuses to run unless the crosswalk is the one the kept `pcic_qa_*` tables were built with (its md5
matches `pcic_qa_build`, so not after `load.sh` or a run that did not finish) and `qa_gauges.sh` has run
on this build. It refuses to replace a GeoPackage that holds any answer, is open, or has a `-wal`,
`-shm` or `-journal` beside it, and writes its outputs beside their live names, moving them into place
only once its checks pass.

The QGIS project is built outside this repo from the GeoPackage. Score the filled-in GeoPackage with

    ./review_score.sh data/review/review.gpkg

It reports per stratum the outlets drawn and reviewed, errors (any verdict but `right`), the rate and
its 95% Wilson interval, counting an outlet toward each stratum that drew it and nothing else. A
blank verdict is unreviewed, not an error. It also reports errors in the random stratum that no
automatic check flagged. It refuses a GeoPackage from another sample, a review layer that has lost,
gained or repeated a `review_id`, and values outside the form's. With 12 per stratum an interval is
about ±25 points wide: a flagged stratum shows what kinds of error it holds, not a precise rate.
`./review_test.sh` tests the scoring.

## Output tables

The job writes to the `pcic` schema (`../../load/pcic_schema.sql`), not `whse_basemapping`: these are
derived tables, rebuilt whenever placement changes (NewGraphEnvironment/fwapg#23). Tables every run
shares:

- `pcic.fwa_crosswalk`: the placed outlets, below.
- `pcic.segment_weights`: `linear_feature_id`, `watershed_group_code`, `subid`, `share`,
  `upstream_subids` (step 6).
- `pcic.day_bins`: `month`, `day`, `week` for each of the 366 calendar days.
- `pcic.runs`: one row per run (`model`, `scenario`, `period`), with the md5 of the crosswalk it was built
  on and the rows, keys and flow sum of each of its tables, which the loads check.
- `pcic.series`: one row per year of a model and scenario's per-year days (`DAYS=1`, below): `model`,
  `scenario`, `year`, `crosswalk_md5`, `rows`, `subbasins`, `q_local_sum`, `q_acc_sum`, `bytes`, `commit`
  (the fwapg commit that built the files) and `built_at`. Empty until a `DAYS=1` run.

Per run, keyed by `model`, `scenario` and `period` (e.g. `PNWNAmet`, `historical`, `1981-2010`):

- `pcic.subbasin_daily`: `subid`, `month`, `day`, `n_days` (the days of the period on that calendar
  day), `q_local`, `q_acc`. About 13.4M rows a run.
- `pcic.discharge_monthly`: `linear_feature_id`, `watershed_group_code`, `month`, `q_m3s`.
- `pcic.discharge_weekly`: the same with `week`. A week is a fixed run of calendar days, the same every
  year: week 1 is Jan 1-7, then 7-day steps of a 365-day year, with week 52 taking Dec 24-31 (8 days) and
  Feb 29 falling in week 9 (Feb 26 - Mar 4). It is not an ISO week, which shifts by up to 3 days from year
  to year and has a week 53 in some years.

A run replaces only its own rows, in one transaction. The crosswalk and weights are shared, so a run whose
crosswalk or weights differ from those another run in `pcic.runs` was built on is refused (rebuild that
run as well, or delete its rows from `pcic.runs`, `pcic.subbasin_daily` and `pcic.discharge_*` first), as
are rows of a run `pcic.runs` does not list. Placement depends on the series only through which
outlets have one, so PNWNAmet runs over any years share a crosswalk. The CMIP6 runs' outlets are
unmeasured: 3 of PNWNAmet's 28 missing outlets were also missing for CNRM-ESM2-1.

Flow for any window, from the weights and the daily climatology: average each sub-basin's flow over
the window's days, weighted by `n_days`, then apply the weights. For Chinook fry migration (Jul 15 - Sep 7)
on one watershed group:

```sql
WITH window_flow AS (
  SELECT subid,
    sum(q_local * n_days) / sum(n_days) AS q_local,
    sum(q_acc * n_days) / sum(n_days) AS q_acc
  FROM pcic.subbasin_daily
  WHERE (model, scenario, period) = ('PNWNAmet', 'historical', '1981-2010')
  AND make_date(2001, month, least(day, CASE WHEN month = 2 THEN 28 ELSE 31 END)) BETWEEN '2001-07-15' AND '2001-09-07'
  GROUP BY subid
)
SELECT w.linear_feature_id,
  greatest(coalesce((SELECT sum(u.q_acc) FROM window_flow u WHERE u.subid = ANY(w.upstream_subids)), 0)
    + s.q_local * w.share, 0) AS q_m3s
FROM pcic.segment_weights w
INNER JOIN window_flow s ON s.subid = w.subid
WHERE w.watershed_group_code = 'BULK';
```

(Feb 29 is put on Feb 28, so a window that includes Feb 28 includes it too.)

### Per-year days

A `DAYS=1` run keeps every day of every year of the model's series, per placed sub-basin, as one parquet
file a year: `pcic.subbasin_days.<model>_<scenario>.<year>.parquet` (e.g.
`pcic.subbasin_days.PNWNAmet_historical.1983.parquet`), with columns `subid` (int32), `date` (date32),
`q_local` and `q_acc` (float32, m³/s, as in `pcic.subbasin_daily`), sorted by `subid` and `date`, zstd,
in row groups of 1,000 sub-basins so that a reader filtering on `subid` reads only the groups it needs.
The file's metadata names the crosswalk it was routed on (`fwapg.crosswalk_md5`) and the fwapg commit
that built it (`fwapg.commit`). For PNWNAmet that is 63 files, 1950-2012 (1950 is the model's start-up
year: kept so the series is whole, best left out), of 144.7 to 146.6 MB each and 9.2 GB in all (37,667
sub-basins × 365 or 366 days, about 10.6 bytes a row). The files are published beside the other outputs and
never loaded into Postgres.

`pcic.series` lists each file with its fingerprint: `rows`, `subbasins`, `bytes` (the file's size, so a
truncated download is caught before it is parsed) and two sums, each `sum(floor(double(v) * 1000 + 0.5))`
as a 64-bit integer over the file's float32 values `v`. `double(v) * 1000` is exact for a float32, so
every reader reproduces the sums bit for bit: in Postgres `q::real::double precision`, in duckdb
`CAST(q AS DOUBLE)`, in R `as.double(q)`.

A segment's flow on any day, window or year is the weights applied to the days, as for the climatology
(step 6), clamped at zero after averaging. With duckdb (1.1 or later) over HTTP, the mean flow of each
segment of one watershed group over Jul 15 - Sep 7 of each year, 1951-2012:

```sql duckdb
INSTALL httpfs; LOAD httpfs;
SET VARIABLE base = 'https://fresh-bc.s3.us-west-2.amazonaws.com/fwapg/extras/';
SET VARIABLE files = (
  SELECT list(getvariable('base') || 'pcic.subbasin_days.PNWNAmet_historical.' || y || '.parquet')
  FROM range(1951, 2013) t(y)
);
CREATE OR REPLACE TEMP TABLE weights AS
SELECT linear_feature_id, subid, share,
  list_transform(list_filter(string_split(trim(upstream_subids, '{}'), ','), x -> x != ''), x -> x::INTEGER) AS upstream_subids
FROM read_csv(getvariable('base') || 'pcic.segment_weights.csv.gz', header = true,
  columns = {'linear_feature_id': 'BIGINT', 'watershed_group_code': 'VARCHAR', 'subid': 'INTEGER', 'share': 'DOUBLE', 'upstream_subids': 'VARCHAR'})
WHERE watershed_group_code = 'BULK';
WITH needed AS (
  SELECT subid FROM weights UNION SELECT unnest(upstream_subids) FROM weights
),
days AS (
  SELECT subid, year(date) AS year, avg(q_local) AS q_local, avg(q_acc) AS q_acc
  FROM read_parquet(getvariable('files'))
  WHERE subid IN (SELECT subid FROM needed)
  AND strftime(date, '%m-%d') BETWEEN '07-15' AND '09-07'
  GROUP BY subid, year
),
up AS (
  SELECT u.linear_feature_id, d.year, sum(d.q_acc) AS q_acc
  FROM (SELECT linear_feature_id, unnest(upstream_subids) AS subid FROM weights) u
  INNER JOIN days d ON d.subid = u.subid
  GROUP BY u.linear_feature_id, d.year
)
SELECT w.linear_feature_id, s.year,
  greatest(coalesce(up.q_acc, 0) + s.q_local * w.share, 0) AS q_m3s
FROM weights w
INNER JOIN days s ON s.subid = w.subid
LEFT JOIN up ON up.linear_feature_id = w.linear_feature_id AND up.year = s.year
ORDER BY w.linear_feature_id, s.year;
```

For one year, list one file; for one segment, filter `weights` by `linear_feature_id`. From R, run the
same statements through `DBI::dbExecute()` (all but the last) and `DBI::dbGetQuery()` (the last) on
`DBI::dbConnect(duckdb::duckdb())`. Each day counts once, Feb 29 included in a leap year. On the 1951-2012
climatology this query and the Postgres window query above agree within float32 rounding (1.1e-8
relative on all 30,037 BULK segments). Averaging the files over a run's years reproduces
`pcic.subbasin_daily` to within float32 rounding, which `sql/qa_days.sql` checks on every build, and so
`pcic.discharge_monthly` to about 1e-7 relative, not at 5 decimals row for row.

The clamp comes last, so a mean over years of clamped per-year flows is not the clamped climatology: on a
reach where some years' local flow is negative it is larger. To reproduce a climatology, average the days
over the years and clamp once. Averaged that way over 1951-2012 and routed by month for BULK, the files
give `pcic.discharge_monthly` at 5 decimals on 360,424 of 360,444 segment-months; the other 20 are a
rounding flip in the 5th decimal. Single years clamp more often than the climatology: in mid-network
segment-months (`sql/qa_report_days.sql`, printed by every `DAYS=1` build), 1,568 for the 1951-2012
climatology, and from 1,174 (1968) to 2,011 (1974) for single years, median 1,616.5, nearly all of them
April to June (the rising freshet), with some years adding a few hundred in July or September.

Files are published to `https://fresh-bc.s3.us-west-2.amazonaws.com/fwapg/extras/` as
`pcic.<table>.csv.gz` for the shared tables and `pcic.<table>.<run>.csv.gz` for a run's rows. After a
rerun, upload them again (`../README.md`). `load.sh` loads the shared tables (`../../load/pcic.sql`) and,
for the PNWNAmet 1951-2012 and 1981-2010 runs, `subbasin_daily` and `discharge_monthly`
(`../../load/pcic_run.sql`). Each file is checked against its run's row in `pcic.runs`. Weekly flow (about
175M rows a run) is not loaded by default:

    curl -sSf https://fresh-bc.s3.us-west-2.amazonaws.com/fwapg/extras/pcic.discharge_weekly.pnwnamet_historical_1981-2010.csv.gz \
      | gunzip | psql $DATABASE_URL -v ON_ERROR_STOP=1 -v table=discharge_weekly -f load/pcic_run.sql

The first build (1951-2012, monthly), published before the `pcic` schema, is still loaded by `load.sh`
as `whse_basemapping.fwa_stream_networks_discharge_monthly` and `whse_basemapping.pcic_fwa_crosswalk`.
These are frozen: the job no longer writes them. They will be dropped once their readers move to `pcic`.

    Table "pcic.fwa_crosswalk"
           Column             |       Type       |
    --------------------------+------------------+--------------------------------------------------
     subid                    | integer          | PCIC outlet id (primary key)
     dowsubid                 | integer          | PCIC downstream outlet
     anchor_subid             | integer          | nearest placed outlet downstream in PCIC's tree
     fwa_parent_subid         | integer          | nearest placed outlet downstream on the FWA; for a listed diversion, the placed PCIC ancestor its flow goes to
     islake                   | boolean          |
     depth                    | integer          | steps to the root of the PCIC tree
     linear_feature_id        | bigint           | FWA position (NULL if unplaced)
     blue_line_key            | integer          |
     downstream_route_measure | double precision |
     wscode_ltree             | ltree            |
     localcode_ltree          | ltree            |
     watershed_group_code     | text             |
     distance_to_stream       | double precision | snap distance (m); for a listed diversion, from PCIC's outlet to the FWA exit
     candidate_rank           | integer          | 1 = nearest candidate; NULL if moved > 1 m below a junction, or a listed diversion
     flag                     | text             | NULL, no_candidate, no_series, broken_chain, demoted


## Caveats

- PCIC's network is not the FWA; it is probably a BasinMaker product. How it was built, the Raven
  configuration and how runoff cells map to sub-basins are not published.
- Unplaced outlets (outside BC, beyond 150 m of an FWA stream, or inconsistent with the chain) are not
  lost: their runoff goes to the nearest placed outlet below them in PCIC's tree and is spread over that
  sub-basin by area. Flow from outlets outside BC (US, Alberta) is spread over BC area the same way.
- Where PCIC joins a tributary to the mainstem at a different place than the FWA does, flow on the
  stretch between the two junctions differs from PCIC's. `sql/qa_report.sql` counts the outlets where
  the accumulated flow and PCIC's outflow differ by more than 5%.
- Within a sub-basin, flow is distributed by drainage area only. Sub-basins are small (about 5x finer
  than VIC-GL's ~25 km² cells), so small streams usually sit inside one. Where an outlet and the outlets
  above it map to the same fundamental watershed (the lookup can give a tributary mouth the polygon of
  the stream it joins), the sub-basin has no local area of its own and its local runoff appears only at
  the outlet's segment. In the 2026-10 build that is 2,184 of 36,380 sub-basins, holding 1,815 of
  22,184 m³/s (8%) of local runoff.
- A side channel carries the flow of outlets placed on it and its share of local runoff, not the main
  channel's flow.
- Flow is clamped at zero where the period's local runoff is negative. For 1981-2010 that applies to 0.98%
  of rows, monthly or weekly alike. On mid-network segments (placed outlets above, and not an outlet's own
  segment) it is 0.05%: 1,579 monthly rows and 6,742 weekly. Almost all fall on the freshet, April to
  early June, and the worst week (May 28-Jun 3, 805 mid-network segments) is close to the worst month
  (May, 774). A weekly step does not add clamping (`research/pcic_routed_flow_periods.md`). A window
  built from the daily tables is clamped once, after averaging, as the job does.
- Known cases, listed by `sql/qa_report.sql` and open in NewGraphEnvironment/fwapg#8: 85 placed
  outlets carry more than 10 times PCIC's flow (mostly PCIC siblings that sit one above the other on
  the FWA, where flow follows the FWA); the Spillimacheen reaches the Columbia through a side channel
  15 km above where PCIC joins it, so the Columbia between reads about 54% high; Ansedagan Creek joins
  the Nass directly on the FWA while its PCIC outlet sits on a Nass side channel, so the creek carries
  almost nothing.
- Segments below a river's lowest placed outlet, between it and the sea, carry no flow. An outlet on the
  vertex two segments share takes the upper one, so the Toba River's first 122 m (three segments) have none.
  Lines that join a river at its mouth, where the river's lowest outlet sits, are below it too: in the 2026-10
  build, 13 segments of five secondary-flow lines at two coastal mouths (KITL, GRAI).
- A tributary's flow steps up on the segment below its junction. It still lands on the segment above
  at about 680 of 19,000 junctions with more than 1 m³/s in June, against 2,373 before
  NewGraphEnvironment/fwapg#14. About half have an outlet higher on that segment whose PCIC flow includes
  the tributary (an unplaced PCIC child anchored to it); the rest are area shares where the watershed
  lookup gives the segment the tributary's area. `sql/qa.sql` holds the count under 1,000. Where nothing
  above a junction carries flow of its own (a stub, a connector, a side channel), the segment above it
  carries none: 135 segments in the 2026-10 build, which until then carried the tributary's flow (one,
  a 144 m construction line in THOM, carried 734 m³/s).
- The Nechako Reservoir (NewGraphEnvironment/fwapg#24). Since Kenney Dam closed in 1952 the reservoir
  leaves through the Skins Lake spillway and the Cheslatta River, and through the Kemano tunnel to the
  coast; the FWA routes it the natural way, out of Knewstubb Lake through the dam and the Nechako canyon.
  PCIC has one lake outlet for the whole reservoir (1007550, on Ootsa Lake's shore at the spillway) and
  sends it down the Cheslatta. The job follows PCIC: 1007550 is a listed diversion, placed at Knewstubb
  Lake's exit 70.7 km away, and its flow joins at the spillway outlet 1008709. The reservoir's segments
  carry its routed flow, about 156 m³/s at the exit; the canyon below the dam carries only its own runoff
  (none on its first segment, which shares the exit's fundamental watershed; 0.35 m³/s above the
  Cheslatta); the Cheslatta and the Nechako below it carry the reservoir. PCIC models no Kemano
  diversion, so its flow is high below the reservoir, and the crosswalk matches PCIC: over 1951-2012,
  156 m³/s against 96 observed at 08JA013 (Skins Lake spillway), 162 against 73 at 08JA017 (Nechako
  below Cheslatta Falls). The drainage check flags the spillway outlets (1008709, 1001496: the reservoir
  on 0.8 km² of FWA area) and the Cheslatta's mouth `big`, and the canyon outlet 1002307 `small`, by
  design. Before the listing, 479 outlets above the reservoir were unplaced and its segments carried
  about 0 m³/s.
- Streams that leave BC before reaching their parent have no path, so their flow does not reach the
  parent in BC: the Okanagan, Kettle and Similkameen join the Columbia in the US, and their flow is not
  on the Columbia in BC (PCIC routes it through the US too).
- Published runs are PNWNAmet (observed weather), 1951-2012 and 1981-2010. The CMIP6 runs are served on
  the same outlets and the job takes them (all 18 are on the Gregorian calendar, 1950-2100); none is
  built yet. A projected change is best taken within a run (future over the run's own 1981-2010). Water
  temperature and dissolved-oxygen saturation are served the same way and are not processed.


### Data citation

Pacific Climate Impacts Consortium, University of Victoria (2026). Hydromosaic: routed streamflow, Raven
(VIC-GL), PNWNAmet historical run (and the CMIP6 runs, where used). https://beehive.pacificclimate.org/chyp/
