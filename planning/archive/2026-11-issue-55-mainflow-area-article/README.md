## Outcome

A local article (`extras/mainflow_tree/article/`) puts seven cases of the main-flow tree's upstream-area rules (#4) on interactive maps, with a chart of the confluence share, tree against lookup. It renders from committed extracts with no database, and a `checks` chunk holds each case's key figures to the extracts and the README. Five cases look right on the ground. Case 3 found that the side-channel rule mostly moves pieces of lakes and rivers onto construction lines, and rarely land (243 of its 1,820 polygons); that went into #53 and `research/fwa_mainflow_tree.md`. Case 7, the README's "1 not explained", has a cause: local codes out of order on its line (#57). The imagery the maps need went into gq first (NewGraphEnvironment/gq#123, PR NewGraphEnvironment/gq#124, released in gq 0.25.0; the article requires it), where review found World Imagery's grey placeholder tiles at zoom 19 over most of BC and at zoom 18 in the far north.

## Measurement

- "Moved up its line" (case 2): 15,848 polygons with valid codes plus the 19 bad-code polygons rule 1 also moves gives the README's 15,867 exactly.
- Case 3: rule 3 (`pair_side`) places 1,820 polygons (95,860 ha): 1,577 (57,789 ha) pieces of lakes and double-line rivers on construction lines, 243 (38,071 ha) land, 227 of them on single-line side channels. In the 23 groups with mapped floodplain 20 land polygons go to single-line side channels, in 8 groups; case 3 maps 9964564 (MORR, 171 ha, 71% in the floodplain, 1,040 m of side channel through its middle). A first count used five of the groups and found one (round 5 caught it). In MORR every side-channel midpoint on a polygon edge is a construction line (115 of 201), none of the 178 single-line side channels.
- Case 7: the difference 1.632241 ha equals polygons 8628560 (0.214 ha) and 8632200 (1.418 ha), which the tree gives to 212038745.
- Case 6: 212039207's mouth is 351 m from the segment its area is carried to (the segments come within 42 m higher up: the first draft quoted 42 m, a closest approach, until review 1 caught it); the outlet 212039334 is on BC's edge at the Alaska border.
- Chart: 16,745 places; tree median 0.5%, 15,864 under a fifth; lookup median 50% at the 16,034 places with every lookup row (711 without).
- Extracts 2.3 MB. GDAL's default 3005 to 4326 transform moved case 5 (SHEK) by up to 0.34 m against the null shift used elsewhere; the explicit pipeline needs `+proj=axisswap` or the GeoJSON comes out lat/lon. Unordered float sums changed one row of `confluence_share.csv` between runs, now ordered.
- Wrong turns kept: case 3 was first read as two floodplain polygons split by floating point along a side channel; the checks showed the side channel was the edge of both, and on 2026-12-02 the edge type (1475, lake arm) and `waterbody_key` showed both were pieces of Morice Lake. The case was rebuilt on land and true side channels, and #53, this README and the research file corrected.

Closed by: PR #58
