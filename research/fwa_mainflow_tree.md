# A dendritic subset of the FWA stream network

**Verified:** 2026-10-11 (the tree and SSNbler), 2026-12-21 (SSNbler on every watershed group, #19), 2026-11-20 (upstream area), 2026-12-04 (a model on the tree) · **Issues:** NewGraphEnvironment/fwapg#2 (spawned from two hand-built SSN2 stream-temperature networks), #4 (upstream area on the tree), #13 (end-to-end run, SSNbler on whole basins), #16 (SSNbler fixed on a fork, re-run), pet221/SSNbler#8 (SSNbler's false errors), pet221/SSNbler#9 (the fork's fixes as a pull request, closed 2026-10-22: the maintainer asked to discuss in #8 first, and has taken #8 on), #19 (every watershed group on the fork), #55 (the area's rules on a map, seven cases), #57 (the one unclassed difference), #62 (an SSN object for the Nechako from the tree, against a hand-built network) · **Produced by:** the SQL of `extras/mainflow_tree` and `extras/blue_line_paths`, run step by step on a full provincial fwapg (4,907,441 segments) in #2 and as the committed job scripts in #13 (identical tree); measurements in `planning/archive/2026-10-issue-2-mainflow-tree/`, `planning/archive/2026-10-issue-13-extras-end-to-end/` and `planning/archive/2026-10-issue-16-ssnbler-fork/`; the area by `extras/mainflow_tree/sql/mainflow_tree_area.sql` and `sql/qa_area.sql` (#4), measurements in `planning/archive/2026-11-issue-4-mainflow-tree-upstream-area/`; the maps in `extras/mainflow_tree/article/` (#55), measurements in `planning/archive/2026-11-issue-55-mainflow-area-article/`; the model by `extras/mainflow_tree/ssn/` (#62), its results in `extras/mainflow_tree/ssn/results/` and measurements in `planning/archive/2026-12-issue-62-nechako-ssn/`; the province-wide SSNbler check by `extras/mainflow_tree/ssnbler_sweep.sh` (#19), one row per group and basin in `extras/mainflow_tree/ssnbler_sweep.csv`

## The FWA is not a tree, and the obvious subsets are not either

Braids and side channels are mapped as secondary flow, so 74,426 nodes province-wide are the upstream end of more than one segment (water leaves them two ways). A spatial stream network model (SSNbler/SSN2) rejects that.

- **Dropping the secondary-flow edge types** (1100/1150/1300/1350) leaves splits (18-475 per group in 14 Skeena/Nechako groups, edge type 1425 excluded; measured in the issue) and cuts tributaries off (30-1,513 per group): edge types do not mark the tree.
- **Main flow** (`blue_line_key = watershed_key`) has no splits, but on its own leaves 28,870 segments cut off province-wide: tributaries whose mouth is on a side channel (28,824 main-flow lines drain through one).
- **Edge type 1450 is not secondary flow.** Connectors at the mouth of a line are part of that line; 24 of 26 that one hand-built network had to add back were main flow already.

## What works

Main flow, plus each side channel a main-flow line drains through, kept from where that water enters down to the side channel's mouth (recursively, since side channels drain into other side channels). The part of a side channel above its highest entry is left out, so no split is introduced. Which side channel a line drains through and where comes from the blue line downstream paths (`fwa_position_codes.md`), not from local codes or edge types.

Three additions were needed after measuring, each for a class the paths get right for flow but wrong for topology:

| left by reattachment alone | cause | fix |
|---|---|---|
| 6 splits | a tributary whose mouth is on a main-flow node was given, as parent, a side channel 0.7-1 m away near its top (the 1 m touch tolerance) | do not reattach a line whose mouth is already on a main-flow node |
| 97 cut-offs | the junction in the paths is not where the mouth is: 33 deferred code junctions and 32 side-channel fallbacks more than 1 m away, 21 touches within 1 m, 11 lines with no parent | follow a cut-off down the network while there is exactly one way down (177 segments on 110 lines) |
| 1 split | the Beaver River: one watershed code, two `watershed_key` lines, whose 6010 connectors leave one node | override (`overrides.csv`) |

Result: 4,510,368 segments, **0 splits, 8 cut-offs, 473 dead ends**. Each remaining cut-off is a segment added by following whose downstream node has two ways down; following does not choose between them. A dead end is a mouth that touches no network segment although the paths give its line a parent: 354 main stems off their code junction, 119 side channels reached by a fallback junction. They are gaps in the FWA geometry, not in the rule, and each adds an outlet to a subset that holds it; so do 23 mouths inside BC on lines the paths give no parent (11 main-flow, 12 side channels: a gap in the paths or a closed basin). The other 26,690 mouths with no parent lie within 50 m of BC's edge, the coast or a land border. The Nechako basin has 8 outlets (its mouth, 6 dead ends and one side channel with no parent inside BC), the Skeena 1.

A float detail that matters: a junction measure located on the geometry (`drm + ST_LineLocatePoint * length`) can land up to 1.5e-4 m above the node where the next segment starts, so "segments below the entry" needs a tolerance (1 cm), or the segment above the entry is kept: 366 splits in the plan review's province-wide emulation with a strict `<`.

## Flow direction

FWA digitizes side channels like main flow, from the downstream end (measure 0). A tree subset reversed as a whole is in the direction of flow, with no per-segment exceptions. The exceptions a hand-built network needed came from routing two tributaries *up* a side channel to where it leaves the river.

SSNbler (`lines_to_lsn(check_topology = TRUE)`, 1.1.2) on the Skeena and Nechako groups, every line reversed: 0 node errors in 27 of 29 groups, including LSKE, which holds the fourth test side channel. The other two groups report one spot each, a main-flow segment of 1.6 or 2.9 cm whose geometry is a plain chain; those errors are SSNbler's, not the tree's (below). Whole basins: the Nechako has 0 node errors and the 8 outlets counted in SQL; the Skeena 1 outlet. With both SSNbler defects fixed (fork at 37ca338, #16), USKE, MSKE and the whole Skeena have 0 node errors, the Skeena 1 outlet and one relationship per non-outlet edge, none splitting. Province-wide (#19, the fork at 1c49549, 2026-12-21): all 246 watershed groups and the seven top-level river basins not checked before (the Fraser, Mackenzie, Columbia, Nass, Stikine, Yukon and 700), each checked whole; the coastal 9xx codes were not: 250 of 253 have 0 node errors, and SSNbler's outlets equal the SQL's in all 253. The three left are FWA geometry read at the check's tolerances, not tree or SSNbler defects: mouth segments of 0.95 m (KUMR) and 0.37 m (TUTR), each with two lines flowing into its top and shorter than `topo_tolerance` = 1 m, and a segment end 0.125 mm off its node (COWN). The area step's values equal plain arithmetic on every clean group and on the Nass, Yukon and 700 (`extras/mainflow_tree/ssnbler_sweep.csv`).

These SSNbler facts matter for anyone repeating this.
- **Its two code paths cost differently.** Below 46,340 lines it runs serially and memory grows with the square of the line count (1.1.2: 28 GB at 21,700 lines, 52-54 GB at 30,000; the fork: 17-18 GB at 21,700), so a basin is checked a watershed group at a time and never several at once: three at once caused kernel panics on a 64 GB machine. At 46,340 or more it must run in parallel, in chunks of up to 500 nodes, and memory grows about linearly (1.1.2: 3.5 GB at 52,000 lines, 16 GB for the Nechako's 210,000, 20 GB in 35 min for the Skeena's 262,000; the fork: 10.9 GB for the Skeena, but 54 min).
- **Its distances lose centimetres at BC Albers coordinates (1.1.2).** They come from `pdist::pdist()`, which rounds each coordinate to single precision (`as.single()`, then C `float`) before subtracting, so two points read as 0 apart whenever their x and their y each round to the same float. Float spacing grows with magnitude (0.0625 m at 10⁶ m, 0.125 m at BC Albers northings above 1,048,576 m), and measured over random pairs the error grows in proportion to the coordinates (9 mm at 10⁵ m, 1.6 cm at 2×10⁵ m). A segment a few cm long then reads as an unsnapped node and a divergence at each end, and its edges are joined wrongly. That is what the USKE and MSKE errors were. Shifting to a local origin only narrows the error to the data's own extent (two shifts each left one error in one group), so the fork computes distances in double precision instead. A pull request with the fork's fixes (pet221/SSNbler#9) was closed on 2026-10-22: the maintainer asked to discuss in the issue first, and has taken #8 on. Reported as pet221/SSNbler#8, with a synthetic reprex (`extras/mainflow_tree/ssnbler_reprex.R`).
- **The parallel path's unsnapped flags land on the wrong nodes (1.1.2).** The duplicate test sees only a chunk's rows, and the row numbers it returns are the chunk's, applied to the whole node list without an offset (`pdist_node_coords`, `get_pdist_nodes`, `lines_to_lsn`). The whole Skeena flagged two exact nodes in ZYMO: they are rows 462 and 463 of the chunk holding MSKE's segment ends. USKE's two ends fall in different chunks and were not flagged at all. The defect needs the precision loss to fire: nodes are deduplicated before the check, so with exact distances no end is at distance 0 from two nodes. The fork fixes it anyway and tests the chunk combiner directly.
- **It interpolates line ends (1.1.2 and 37ca338).** `lines_to_lsn` samples each edge's ends with `st_line_sample(sample = c(0, 1))`, so on a line with many vertices the end can differ in its last bits from the vertex, and two lines sharing an end bit for bit fail its exact intersection test: a false Dangling Node at a plain chain node (CARR, LRAN, TOAD and the Yukon), or a half-cent confluence that rounds into two unsnapped nodes (SAHT, the Columbia). Straight two-point lines sample exactly and never show it. The fork takes the ends from the first and last vertex (1c49549), and all six are clean on it.
- **The parallel path's memory is modest; its time is not.** On the fork at 4 workers: 17 GB and 14 h for the Fraser (1,008,717 lines), 20 GB and 24 h for the Mackenzie (1,345,022); serially MORK (40,525 lines) peaked at 72 GB. A basin's time varied by up to 1.7x between runs of the same input.
- **It rounds node coordinates** to one decimal place fewer than `snap_tolerance` (10 m at its default of 0), so the tolerance has to be set (0.001 gives 1 cm).

## Upstream area on the tree

Measured 2026-11-20 on the 2026-10 tree (4,510,368 segments, 3,245,453 watershed polygons).

**Neither FWA source gives an area that is additive along the tree.**

- The watershed lookup (`fwa_streams_watersheds_lut` with `fwa_watersheds_upstream_area`) matches a segment to a polygon by its codes and takes every polygon `FWA_Upstream` puts above that polygon. A side channel carries its river's watershed code, so every reattached segment gets its river's area: 4.26 to 5.11 million ha on four Skeena side channels whose entering tributaries have 51,420 to 302,611 ha. A tributary's mouth segment inside its river's polygon gets the river's area too (8,111 tree segments are matched to a polygon of another stream's code), 71,402 are matched to a polygon on their own stream at another local code, and 2,941 have no row.
- `FWA_WatershedAtMeasure()` returns no upstream area at a point on a segment with no local watershed code (158,188 network segments whose watershed code is not under `999`, side channels above their highest entry among them): `FWA_Upstream` is NULL for a NULL local code, so nothing upstream is collected and the answer is only the slice of the river polygon at the point, or no row where the slice is empty (#52). Lower on a side channel it returns the whole river.

**What works: give each polygon to one tree segment and sum down the tree.** The polygon's place follows `FWA_Upstream` itself (area at the polygon's outlet), so plain main flow reproduces the lookup. What had to be added, each measured:

| left by the plain rule | cause | fix |
|---|---|---|
| 17,478 main-flow segments (8,601 km) with no area | a reach with no polygon of its own code pair, lying in the polygon coded at a lower local code on its stream | the polygon goes up its line through such reaches, as far as the highest segment that lies in it |
| segments with no polygon at or above them, on streams with no polygon of their own or beyond where a polygon reaches | they lie in another polygon | a share of that polygon by length (1,898 segments, 181,075 ha; an estimate) |
| differences from the lookup with nothing routed differently | 1,457 polygons (45,175 ha) have a local code that is not under their own watershed code; `FWA_Upstream` has guards on the local code in two of its three cases, so the lookup leaves such a polygon out at its stream's mouth reach and on every ancestor the local code is not under, and counts it elsewhere | they are placed at their stream's mouth, and classed |

**Codes say where a polygon could be, not where it is.** Three rules were first written from codes alone, and geometry (is the segment's midpoint inside the polygon) showed each wrong:

- *Up the line through reaches with no polygon* put 6,368 of 23,897 polygons on a segment that did not touch them.
- *A polygon whose codes are on no segment goes to the segments in its code range* put 67 of 96 on a segment that did not touch them, among them three cross-border polygons of 63,000 to 767,000 ha moved to the wrong line (two blue lines with one code, whose measures were compared; local codes out of order; a segment whose local code is not under its watershed code and so sorts above every polygon code). Eight Beaver River segments read 924 to 5,333 ha where they should read about 780,000.
- *A polygon whose codes are on side-channel segments only goes to the side channel*: for 5,470 of 8,431 (247,103 ha) no side-channel segment of that code pair was in or touching the polygon.

So a polygon leaves the place its codes give only for a segment that lies in it, and main flow before a side channel: one polygon (9,674 ha) held a 48 m side-channel segment and 18 km of main flow, and going to the side channel left 76 main-flow segments about 10,000 ha low. The land in question beside side channels is small polygons (about 45 ha) whose codes exist only on side-channel segments: bars, islands and floodplain between channels, where codes cannot say which channel the land drains to. A mapped floodplain would sort those cases better than a midpoint test.

Three polygons (14 ha) lie below the lowest tree segment of their stream, which leaves BC further down, and 17 more (337 ha) have their codes only on a side channel that does not lie in them and no main-flow reach below; they belong to no segment. A fallback rule had first put 58 polygons (158,934 ha) on side channels; the fallbacks now read main-flow reaches only.

Local codes do not always rise along a line, and a pair can reappear further up: a reach is the lowest run of segments with the pair, and where one watershed code is on two blue lines the line with more segments of the code is taken (measures on two lines do not compare). A connector with no local code (edge type 6010) must not end a run of segments (it did in the first build, and segments above the connector missed their polygon).

**Gaps.** Of the 473 dead ends and 8 cut-offs, 90 and 7 reach the tree further down through the blue line paths and their area is carried there. The other 383 dead ends and 1 cut-off have no tree segment below them on any line of their path: the network ends there. They drain 179,631 ha, the largest 50,535 ha, and stay outlets.

**Cost.** About 5.5 min province-wide in SQL. Every float sum is taken in a fixed order (the first build's were not, and two builds of the same inputs differed in the last bits). The sum is a loop from the deepest level of the tree to the outlets, one statement a level, with an index on depth: 4,380 levels in about 20 s. A depth this large (a segment is up to 4,380 steps from its outlet) is why the per-level statement must not scan the table.

**Checking it against the lookup without reading the areas.** The lookup routes by codes and the tree by nodes, so the two can only differ where something upstream is routed differently. Each such thing (a line whose mouth is on a side channel, at an outlet, across a gap, or elsewhere than its code says; a polygon on a side channel; a length share; a polygon with a bad code) is a marker, summed for every segment it passes down the tree and for every segment its codes put below it, and the two sums are compared as sets, kind by kind. Of 4,362,376 comparable main-flow segments, 4,288,277 have equal sets and all but 293 of those equal the lookup; of the 74,099 with unequal sets, 73,808 differ. Of the 293: 154 are lookup rows that are not what the lookup's own definition gives now (the tree equals the definition), 138 are segments whose own local code is more than one level below their watershed code, and 1 was not explained until #55 mapped it: its blue line (360860536) carries one local code on two reaches with a lower code between them, the tree gives that code's two polygons (1.632 ha) to the lower reach and the lookup counts them above, and the difference is exactly those polygons; the QA classes the segment between them but not this one (#57). Two things this took to get right: a class defined for a whole stream ("local codes out of order somewhere on it") took the Fraser, Skeena, Stikine and Nechako main stems out of the comparison (per segment it is 492); and counting markers instead of comparing sets let a marker the tree has and the codes lack cancel one the other way round, which left 17 segments unexplained and, after a rule change, 323.

## A model built on the tree

Measured 2026-12-04 on the Nechako (#62), at the 22 sites of a hand-built air2stream stream-temperature model
(NewGraphEnvironment/fish-passage-22b, `SSN-distances-temp.R`, rerun against the current FWA).

- **An SSN object does not need the whole basin.** Each site's path down the tree to the mouth, plus every tree
  segment flowing into a path edge (the sibling stubs), gives each edge its whole-tree share of the confluence, so
  SSNbler's additive function values on 5,455 lines equal the whole tree's (within 4e-15, relative). The whole
  basin is 209,531 lines, which `afv_edges` would take hours on. The build takes about 2 minutes.
- **The hand-built network gives a different answer mainly at one confluence.** Flow connection agrees for 229
  of 231 site pairs (the two that differ are a site the earlier coordinates put on the wrong river), and total
  hydrologic distance correlates at 0.997 (median difference 0.7%). The large differences:
  - the Chilako, 33-40 km. It drains through a side channel the tree reattaches, and the reference works distances
    out from codes and measures, not from the geometry;
  - one misplaced site, 11 km;
  - the reservoir route, 3 km, not traced.
- **The reference model takes no weights.** Its Stan covariance is exponential on total hydrologic distance plus
  a nugget. The weight matrix its script computes from HydroBASINS area is never read. So the tree's additive area
  adds a tail-up option the reference lacked, rather than replacing its weights.
- **At 22 sites the covariance parameters are weakly identified** (ranges of thousands of km). The tree's
  distances fit the reference's own covariance slightly better (AIC 81.1 against 82.6, LOOCV RMSE 0.93 against
  0.98 °C refitted per site). With the covariance kept at the full fit, as SSN2's `loocv` keeps it, SSN2
  tail-down predicts best on the tree (0.89 °C, against 0.91 and 0.96 for the reference's covariance) and tail-up
  alone worst (1.88 °C).

## Not settled

- The 1 main-flow segment the QA leaves without a class: explained by #55 (local codes out of order on its line), not yet classed by `qa_area.sql` (#57).
- Which channel the land between a river and its side channels drains to: the midpoint test leaves it with the river unless a side-channel segment lies in the polygon. Mapped floodplain could settle it. #55 found that rule 3 (`pair_side`) mostly places water, not land: of its 1,820 polygons (95,860 ha), 1,577 (57,789 ha) are pieces of lakes and double-line rivers (a `waterbody_key`), given to construction lines drawn through them (lake arms, edge type 1475, take 511 of them, 53,400 ha), and 243 (38,071 ha) are land, 227 of them on single-line side channels (edge types 1100 and 1150). In the 23 watershed groups with mapped floodplain (`stac-floodplains-bc`) 20 land polygons go to single-line side channels, in 8 groups. Construction lines lie along waterbody polygon edges, so their midpoint test reads inside or outside by a floating-point margin (in MORR every side-channel midpoint on a polygon edge is a construction line: 115 of 201; none of the 178 single-line side channels); that matters for pieces of water, not for land. A first reading of #55's case 3 took two pieces of Morice Lake split along a lake-arm line for floodplain land (#53).
- The paths' 1 m touch tolerance is right for flow (PCIC) and too loose for topology; the tree compensates with node tests rather than changing the shared paths.
