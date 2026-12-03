## Checklist read

- code-check.md, in full: "A guard's scope, escape hatches, and remedies" (including its instance table) and "A proxy is not the property". Also "Written data outlives the fix" (prose).
- By heading, from the index: code-check-spatial.md "FWA main flow is not edge type 1000 alone" and "A Freshwater Atlas main stem's downstream end lies on the receiving river's centreline"; code-check-infra.md "Set `statement_timeout` + `lock_timeout` on long DB ops" (my probes ran with `default_transaction_read_only=on` and a statement timeout).

What I ran. The article rendered in a detached worktree of HEAD 1a85e99, since removed, with `article_render.sh`: exit 0, so every `checks` assertion passes. I pulled the text out of the rendered HTML and walked it claim by claim. Database probes were read-only SELECTs filtered by id or watershed group (both `case3_search.sql` queries, plus the queries named below). One external read: the public `stac-floodplains-bc` catalogue (`collection.json`, plus a HEAD request on each item's `floodplain.gpkg`). The repo was not touched: `git status` is clean and the only worktree left is the main one.

## Findings

- **[severity: bug (false claim, central to case 3)]** extras/mainflow_tree/article/mainflow_tree_area.Rmd:357 and :376. The page says "In the five watershed groups with mapped floodplain it gives one land polygon to a side channel, this one", and in Details "In MORR, NECR, BULK, KISP and KOTL only polygon 9964564". The published floodplain catalogue has **23** groups, not 5. `https://stac-floodplains-bc.s3.us-west-2.amazonaws.com/collection.json` links 23 `*_all_ff04` items: BOWR, BULK, DUNC, FRAN, KISP, KOTL, LARL, LCHL, LNTH, LSAL, MCGR, MORK, MORR, NECR, PARS, PCEA, PINE, SLOC, TABR, THOM, UFRA, UNTH, WILL. Each item's `floodplain.gpkg` answers 200, last modified 2026-10-20, which is before the 2026-12-02 counts.
  - Re-measured in the database (`pair_side`, `waterbody_key = 0`, those 23 groups): **20** land polygons go to single-line side channels (edge types 1100 and 1150). They are in FRAN 2, LNTH 1, LSAL 1, MCGR 3, MORR 1 (9964564), PCEA 3, PINE 3 and UFRA 6, with 1.8 to 576.6 ha each. A 21st, in LNTH, goes to a canal (edge type 2300). So "one land polygon … this one" is false.
  - Where the five came from: the plan says "covers BULK, KISP, MORR, NECR, KOTL **and others**" (planning/archive/2026-11-issue-55-mainflow-area-article/task_plan.md:18). The "and others" was dropped when the text was written.
  - The hardcoded group list in `case3_search.sql` query 2 is the literal set that hid the other 15 groups.
  - The same claim is in five more places: case3.sql:4-6, case3_search.sql:18-19 (and the `IN (...)` list at line 25), research/fwa_mainflow_tree.md:79 ("In the five groups with mapped floodplain … one land polygon"), the archive README's Measurement bullet, and #53's body at line 43.
  - Case 3's choice of polygon and its verdict both rest on 9964564 being the only one. The broader finding still holds: 243 land polygons out of 1,820, and side-channel land almost always stays with the river.
  - **Rule:** code-check.md, "A guard's scope, escape hatches, and remedies". It covers a literal set used as a filter, a fact about a third party read from the artifact rather than restated, and compression that drops a condition (here, "and others").

- **[severity: bug (defect inside round 4's fix)]** extras/mainflow_tree/article/mainflow_tree_area.Rmd:359. The verdict says "the side channel runs along its river side". #53's body (line 43) makes the reading explicit: "the side channel runs along the polygon's river side". Round 4 replaced only the second clause; this first clause carries over from the old "runs along its river edge" and was never checked.
  - Measured on the tree side channel inside 9964564 (the 1,040 m on 360213244, sampled every 5 m, 257 points): its median distance from the river polygons is **225 m**, and its median distance from the polygon's other edges (boundary not on the river) is **230 m**. It runs down the middle of the polygon, not along its river side.
  - Random points over the polygon give a median distance from the river of 238 m, the same as the side channel's. 22% of the polygon lies within 97 m of the river, which is the side channel's 10th percentile (10th to 90th: 97 to 403 m).
  - The side channel is 1,040 m long, while the polygon has 4,075 m of boundary on the river.
  - The second clause ("71% of it is mapped floodplain") is correct, and the `checks` chunk holds it.
  - **Rule:** code-check.md, "A guard's scope, escape hatches, and remedies". Execute a prescribed or carried-over wording rather than adopting it; a guarded value (the 71%) does not guard the words around it (the wet#27 row).

- **[severity: bug (false quantifier)]** extras/mainflow_tree/article/mainflow_tree_area.Rmd:268. "The main-flow tree gives every stream segment in BC an upstream area." Only tree segments carry one. In the database, `fwa_stream_networks_sp` has 4,907,441 segments and the tree has 4,510,368, all with an area above 0. That leaves **397,073 segments (8.1%) with no upstream area**, which the maps draw grey. The version before the rewrite said "every segment" in a tree context; the rewrite widened it to "every stream segment in BC".
  - **Rule:** code-check.md, "A guard's scope, escape hatches, and remedies" (universal quantifier checked against the population)

- **[severity: bug (minor false claim)]** extras/mainflow_tree/article/mainflow_tree_area.Rmd:308. "Back channel 360216952 (LSKE) and the second channel it drains through, 360216962, are among the README's test side channels." The README's test side channels (extras/mainflow_tree/README.md:207) are 360216952, 360222215, 360222216 and 360237491. #53's body lists the same four. 360216962 is only named as the channel 360216952 drains through (README:295). The version before the rewrite said only 360216952 was one.
  - Related, in the same paragraph: "Its mouth on main flow, 123043588". "It" is 360216952, but 123043588 is the mouth of 360216962. 360216952's foot, 123041439, drains to 123041497 on 360216962 (`fwapg.mainflow_tree_area.downstream_id`).
  - **Rule:** none

- **[severity: fragile (stale claim, the class round 4 fixed in the research file)]** extras/mainflow_tree/article/sql/case7.sql:1-3 says "the one main-flow segment that differs from the lookup with nothing routed differently **and no anomaly in its codes**". extras/mainflow_tree/README.md:401-402 (Caveats) says the same, adding "it is not explained". Case 7 and research/fwa_mainflow_tree.md:74/78 now say its local codes are out of order on blue line 360860536. Re-measured: 212038745 (measure 314) and 212038783 (measure 667) both have local code `…077907`, and 212038785 (measure 506) has `…059087`. Only 1 main-flow row has `class IS NULL`. So "no anomaly in its codes" is false in both files. README:401 is outside the "Article" section but is a copy of the same fact.
  - **Rule:** code-check.md, "Written data outlives the fix" (enumerate every artifact quoting a changed value)

- **[severity: minor (claim decided by floating point)]** extras/mainflow_tree/article/mainflow_tree_area.Rmd:433, "Segment 180011290 (SHEK) is the one nearest the median"; also case5.sql:1-3. With 1,898 shares, the median is the mean of the 949th and 950th values: 107002312 (13.68958 ha) and 180011290 (13.69514 ha). The two are exactly equally near the median, and their float distances differ by 2e-15. case5.sql's stated tie-break ("then the lowest linear_feature_id") would pick 107002312. It never applies, because float rounding makes 180011290 nearer. So it is one of two equally near, picked by rounding. The map note's "(the median across BC)" stands: both values round to 14 ha.
  - **Rule:** none

## Round 4's fixes, reviewed

- Case 3 verdict: the second clause (71%) holds. The first clause is wrong (finding 2).
- 227 single-line side channels (1100 and 1150): re-measured with case3_search.sql query 1. 216 on 1100 (33,082 ha) and 11 on 1150 (2,749 ha). Land is 243 polygons (38,071 ha) and water 1,577 (57,789 ha), 511 of them on 1475 (53,400 ha). `pair_side` in total is 1,820 polygons (95,860 ha). The article, research file, case3_search.sql, archive README and #53's table (35,831 ha) agree.
- Research file "Not settled" item 1: now correct (1 unclassed row, explained by #55, pointed at #57).
- Case 5: "from 1.2 to 28 ha here" matches the 8 shares (1.192 to 28.07). "A share of 14 ha (the median across BC)" also holds: 13.695 against a median of 13.692 over 1,898 shares.
- Case 1, "the whole Skeena above this point": Skeena tree segments in the extract read 5.06 to 5.12 million ha, and the lookup gives the channel 5.06 to 5.11 million. Holds.
- Popup sentence ("a blue stream or a coloured polygon"): matches `case_map()`, where popups are on `streams` and `fills` only.
- Date sentence (2026-11-20, with case 3 on 2026-12-02): consistent with the archive.
- findings.md:70 and progress.md notes: correct.

## Enumeration

Every numeric or factual claim in the rendered page, map notes, legends, chart, caption, summary table, README "Article" section and the SQL comments, with research/fwa_mainflow_tree.md's case-3 and case-7 sentences. Labels: "checks:" means held by the `checks` chunk, with the message it fails under; "DB" means re-measured read-only this round; "README" means quoted from extras/mainflow_tree/README.md and matching; WRONG means a finding above.

**Intro and summary table**
1. "gives every stream segment in BC an upstream area": WRONG (finding 3).
2. "one map per rule", "one point per case": structure, not a quantity. 7 cases, 7 maps.
3. Popup sentence: matches the code.
4. Table verdicts (right, right, "mostly moves pieces of lakes and rivers; rarely land", right, a fair estimate, right for what is mapped, explained), 7 anchors: each matches its section's verdict. Case 3's row holds (1,577 of 1,820 water, DB). Case 7, "the one unclassed difference": DB, 1 row with `class IS NULL`.

**Case 1**
5. Lookup "5.1 million ha" (123039830, 5,060,072): data-computed; checks: "case 1: the lookup gives 360216952 within the README's 4.26 to 5.11 million ha".
6. "the whole Skeena above this point": extract (Skeena tree 5.06 to 5.12 million).
7. "shares the Skeena's watershed code": README ("a side channel carries its river's watershed code").
8. Tree "53,000 ha": checks, "123039830 reads 53,007 ha".
9. "the Exchamsiks and a little land beside it": 51,420 plus 1,580 above it plus 6 between; checks.
10. "1% … instead of half": checks, "side-channel mouth 123043588 carries about 0.0104 …, half with the lookup".
11. Map note on 123040490, "tree 53,000 / lookup 5.1 million": extract (53,006.5 and 5,060,072).
12. Map note "Exchamsiks: 51,000 ha": checks (51,420).
13. Details, "360216962 … among the README's test side channels": WRONG (finding 4).
14. Details, "Its mouth on main flow, 123043588": imprecise (finding 4).
15. Details 1,580 / 51,420 / 53,007 / 53,058: checks; README:207 matches.
16. Details "a 52 ha stream (360681805) joins": checks (51.8 ha, downstream 123040995); blue line 360681805 from the extract.
17. Details "5.06 to 5.11 million": computed from the extract (lk1), within checks' bound; README:208 says 4.26 to 5.11 across all the test channels.
18. Details "1.0% … 50%": checks.

**Case 2**
19. "900 m up the stream": extract (1,994 - 1,091 = 903).
20. "The segments in between have no land of their own": extract, local area 0 on 123029504, 123029265 and 123029214.
21. Rule 1 description: README rule 1 and the midpoint test.
22. "15,867 polygons (3,547,842 ha)": README table.
23. 7745172, LSKE, 363 ha, `pair`, local code: checks, "case 2: one `pair` polygon …".
24. "lies wholly inside it, its midpoint 720 m from its edge": checks, "case 2: the segment it went to lies wholly inside it …".
25. "past three segments of local code …250158 with no polygon of their own": extract (three segments, then the fourth, 123029079).
26. "Its own reach ends at 123029539": extract (top of the 198620 reach).
27. Notes "Credited here: the stream runs through it" and "Its codes point here": placed on g2 and top2, as computed.

**Case 3**
28. Rule sentence ("only when the side channel runs through it and its own river does not"): README rule 3.
29. "of the 1,820 … 1,577 … 243": DB (case3_search.sql query 1).
30. "In the five watershed groups with mapped floodplain … one land polygon … this one": WRONG (finding 1).
31. "170 ha": checks, "9964564 is land (171 ha) given by pair_side to 139031066".
32. "1,040 m of side channel": checks, "1,040 m of side channel runs through it"; DB gives the same 1,040 m (5 tree segments).
33. "71% … mapped floodplain": checks, "71% of it lies in the mapped floodplain".
34. Verdict "runs along its river side": WRONG (finding 2).
35. Verdict "71% of it is mapped floodplain": checks.
36. "land beside side channels almost always stays with the river": round 4 measured it (230 of 10,857 land polygons holding a tree side-channel midpoint went `pair_side`); not re-measured.
37. Details 95,860 / 57,789 / 511 / 53,400 / 243 / 38,071 / 227 (1100 and 1150): DB.
38. Details "construction lines": DB, edge types 1300, 1350, 1450 and 1475 are all "Construction line" in `fwa_edge_type_codes`.
39. Details "only polygon 9964564 (MORR)" in the five groups: WRONG (finding 1).
40. Details "segment 139031066 on side channel 360213244": checks, "the segment it went to is on single-line side channel 360213244".
41. Details "Floodplain: stac-floodplains-bc, item morr_all_ff04": external, the item exists.
42. Notes "Given to the side channel 170 ha" and "Side channel" on 139031066: checks.
43. Legend "Mapped floodplain (ff04)": matches the item.

**Case 4**
44. "770,000 ha": checks, "about 767,000 ha"; DB 766,913.
45. "lies wholly in the Yukon": DB, no overlap above 1 m² with any BC watershed group, and the polygon touches BC (distance 0). The Yukon and Northwest Territories line cannot be tested in this database. Carried over from the reviewed text.
46. "drains south into BC down the Beaver River": DB, 359572098 is "Beaver River"; the envelope runs from 60.0 to 60.9° N.
47. "two Beaver main lines": overrides.csv.
48. "an early version of the rules … put it on the wrong one": README (three cross-border polygons of 63,000 to 767,000 ha).
49. "credits it at the border": DB, the segment is 0 m from the polygon, which touches BC.
50. Details "rule 4 (`lower`) on 868144442 … blue line 359572098": checks, plus DB.
51. Details "a connector": DB, edge type 6010.
52. Details "overrides.csv keeps; the other is 359024601": overrides.csv.
53. Rule 4 description: README rule 4.
54. Details "about 1 m outside": checks, plus DB (0.83 m).
55. Details "None of the polygon lies in a BC watershed group": DB.
56. Notes "All in the Yukon 770,000 ha" and "Credited here, at the border": as items 44, 45 and 49.

**Case 5**
57. Rule description and "in proportion to its length": README.
58. "from 1.2 to 28 ha here": extract.
59. "These 8 streams share 70 ha of a 160 ha polygon": checks, "the polygon gives shares to 8 segments, summing to its shared_ha". The 160 is two significant figures of the 155 ha the Details give; rounding, not an error.
60. Details "1,898 segments … 181,075 ha … median 14 ha": README, plus DB.
61. Details "the one nearest the median": a tie (finding 6).
62. Details "13.7 ha", 8442664, "155 ha", "70.0 ha", 180011831: extract and checks.
63. Notes "A share of 14 ha (the median across BC)" and "Keeps the rest": DB and extract.

**Case 6**
64. "351 m to the next stream": checks, "212039207's mouth is 351 m from the segment its area is carried to".
65. "the second stream ends at the Alaska border": DB, mouth at 59.61° N, -135.10, 0 m from `fwa_bcboundary`, and 43 km from the 60° N border.
66. Details "473 … 90 … 383": README.
67. Details "212039207 (9 ha) … 212039334 (338 ha)": checks.
68. Details "a side channel reached by a fallback junction": DB (edge type 1100, `junction`) and README.
69. Details "carried to 212039249": DB.
70. Details "come within 42 m further up": DB, 42.0 m.
71. Details "on BC's edge": DB.
72. Details "code junction on line 360864386 is 1.6 km away": DB, 1,586 m to the start of 212037406, the first segment of local code 960.555663.479442.580362.
73. Details "The two mouths are 166 m apart": checks.
74. Notes "Carried 351 m" and "Area stops: the stream leaves BC": as items 64 and 65.
75. Legend "Streams that end in a gap": checks, both are dead ends.

**Case 7**
76. "1.6 ha", the two polygons, "the whole difference": checks, "polygons 8628560 and 8632200 go to 212038745 and are the whole difference".
77. "codes are out of order: one code on two stretches with a different code between": checks, "212038745 and 212038783 share a local code, with a lower one between them"; DB.
78. Details measures 667, 314 and 506, and codes `…077907` and `…059087`: DB.
79. Details "0.214 / 1.418 / 1.632": checks.
80. Details "qa_area.sql classes 212038785 'local codes out of order' but not 212038783": DB (class of each row).
81. Notes "tree 863.6 ha / lookup 865.3 ha" and the other two notes: checks.

**Chart**
82. Prose "most side channels take a small share": checks (15,864 of 16,745 under a fifth); 62.6% are under 1%.
83. Prose "nearly every one takes half": extract, 94.5% between 45 and 55%.
84. "because it is given its river's area": README.
85. Bar percentages: computed from the extract at render.
86. Caption "16,034 places … (711 left out)": checks, "711 places with an inflow that has no lookup row, 16,034 with all".
87. Details "16,745", "0.5%", "15,864", "50%": checks.
88. Details share definition: matches confluence_share.sql.

**Closing section**
89. "rarely gives land to a side channel … mostly moves pieces of lakes and rivers": DB (243 against 1,577).
90. "almost always stays with the river": as item 36.
91. "case 7 is a code anomaly (#57) and case 6 is the edge of the atlas": as items 77 and 65.
92. Checks and date sentence: true as a statement of what the `checks` chunk does. The dates are consistent with the archive.

**README "Article" section**
93. Seven cases, as described (including "side-channel land against mapped floodplain"): matches.
94. "holds each case's key figures to them, and to this README where it quotes one": every case has `need()` calls; README quotes are checked for case 1 and the chart.
95. "the page says which figures were measured against the database instead": holds only by complement ("the other figures"). Not false, but the reader cannot see which figures count as "key".
96. gq 0.25.0 pin: matches the render script.

**SQL comments**
97. case1.sql: ids and the walk to 123043992, DB.
98. case2.sql: 15,848 + 19 = 15,867, README.
99. case3.sql:4-6: the five-groups claim is WRONG (finding 1); 171 ha and 139031066 on 360213244 are correct.
100. case3_search.sql query 1 comment: DB, correct.
101. case3_search.sql query 2 comment: WRONG (finding 1).
102. case4.sql: DB.
103. case5.sql: the tie-break is defeated by float rounding (finding 6).
104. case6.sql: 77 m (DB, 76.7) and 166 m, correct.
105. case7.sql:1-3: WRONG (finding 5).
106. confluence_share.sql: matches its query.

**research/fwa_mainflow_tree.md (case 3 and case 7 sentences)**
107. Line 74, case 7 explanation: DB.
108. Line 78, "Not settled" item 1: DB.
109. Line 79 counts: DB.
110. Line 79, "five groups … one land polygon": WRONG (finding 1).
111. Line 79, MORR 115 of 201 and 0 of 178, and the Morice Lake polygons: round 4 measured these; not re-measured.

**Complete or not.** The set is complete for the rendered page (prose, the Details blocks, the 7 summary rows, every map note, the legend labels that make a claim, the chart and its caption), for the README "Article" section, and for the article's SQL header comments. It also covers research/fwa_mainflow_tree.md's lines 74-79.

It does not cover the rest of the research file or README sections other than "Article". The two exceptions are README:401 (Caveats), found by grepping for the stale case-7 phrase, and README:207/295, which I read to check item 13. Issue bodies other than #53's lines 27, 39 and 43 are not covered either.

Two items rest on round 4's measurements rather than this round's: 36 and 111. One rests on reasoning: item 45, the Yukon-NWT line, which this database cannot test.
