## Checklist read

- code-check.md, "A guard's scope, escape hatches, and remedies", in full. Also "Written data outlives the fix" (enumerate every artifact quoting a changed value) and "A proxy is not the property".
- By heading, from the index: code-check-infra.md "Set `statement_timeout` + `lock_timeout` on long DB ops". Every probe ran with `default_transaction_read_only=on` and `statement_timeout=300000`.

What I ran:
- The article, rendered with `article_render.sh` in a detached worktree of HEAD e1e4cf5. Exit 0, so every `checks` assertion passes. Worktree removed afterwards; the repo's `git status` is clean and only the main worktree is left.
- Read-only SELECTs on the local fwapg: case3_search.sql query 2 exactly as committed, plus the probes named below.
- External reads:
  - The STAC API, `https://images.a11s.one/collections/stac-floodplains-bc/items?limit=100`. It took 84 s to answer HTTP 200, and two earlier tries timed out at 30 s and 60 s.
  - The S3 `collection.json`.
  - `gh issue view 53` and `gh issue view 57`.

## Findings

- **[severity: minor (claim broader than its figure)]** extras/mainflow_tree/article/mainflow_tree_area.Rmd:357, "with 1,040 m of side channel through it". The same figure appears in the `checks` message at Rmd:204 ("1,040 m of side channel runs through it"), the archive README:8 ("1,040 m of side channel through its middle", a sentence this fix added), and review-round5.md:175 ("the 1,040 m on 360213244"; that last one is false).
  - `side3_in` adds up the **tree** side-channel segments of edge type 1100 inside polygon 9964564. They lie on **two** blue lines:
    - 360213244: 583 m, from 139031066 (19 m), 139031241 (192 m), 139031300 (150 m) and 139031303 (222 m).
    - 360213246: 457 m, from 139031178.
  - The polygon holds **2,357 m** of FWA single-line side channel (edge type 1100) on three blue lines. The non-tree segments are 139031044 (421 m, on 360213244), 139031065 (328 m, on 360213245) and 139031179 (568 m, on 360213246).
  - The prose and the verdict speak of "the side channel", singular. The map halos only 360213244's tree segments, under the label "The side channel".
  - So the figure is neither "the side channel" (583 m) nor all mapped side channel (2,357 m).
  - The verdict's new wording, "runs through the middle of it", still holds for the line the map halos. I measured each point's distance to the river polygons (`fwa_rivers_poly` within 1 m) and to the rest of the boundary, then took d_river / (d_river + d_other), where 0 is at the river and 1 is at the far edge. Points every 5 m:

    | line | median position | median m to river | median m to other edges |
    |---|---|---|---|
    | 360213244, tree part (the haloed line) | 0.55 | 215 | 124 |
    | the 1,040 m set | 0.52 | 225 | 230 |
    | 360213244, whole length in the polygon (1,004 m) | 0.37 | 178 | 319 |
    | random points over the polygon | 0.60 | 237 | 174 |

  - The 1,040 m set's 225 m and 230 m are round 5's numbers, so round 5 measured the two-line set and called it 360213244.
  - 360213244's whole length sits at 0.37 because its non-tree 421 m segment, 139031044, runs along the river side (0.17, 111 m from the river).
  - The verdict is therefore right only when read against the halo. The number is what is scoped wrong.
  - Two possible fixes:
    - Narrow `side3_in` to `blue_line_key == 360213244`, which gives "580 m", and update the `checks` bound.
    - Or name both lines: "1,040 m of the tree's side channels (580 m of this one)".
  - Mend archive README:8 to match.
  - **Rule:** code-check.md, "A guard's scope, escape hatches, and remedies". The `checks` chunk holds the 1,040 figure, not the words around it ("the side channel"), and the measurement backing the verdict was taken on a different set from the one the words name.

- **[severity: minor (stale copy of the corrected fact)]** planning/archive/2026-11-issue-55-mainflow-area-article/progress.md:27: "it now maps land polygon 9964564, **the one land polygon a single-line side channel takes in the floodplain groups**".
  - This is the claim round 5 disproved: there are 20, in 8 of the 23 groups.
  - progress.md has no round-5 entry. Its last line is the 2026-12-03 round-4 note, so nothing in the file corrects it.
  - The archive README carries the correction ("A first count used five of the groups and found one"); this log does not.
  - Either a one-line round-5 entry or an amended line 27 would close it.
  - **Rule:** code-check.md, "Written data outlives the fix" (enumerate every artifact quoting a changed value).

## Enumeration

**(1) The fixes, checked against the data**

- **F1. 23 groups.** The STAC API returns 23 items, with no `next` link. Their ids and `properties.wsg` are BOWR, BULK, DUNC, FRAN, KISP, KOTL, LARL, LCHL, LNTH, LSAL, MCGR, MORK, MORR, NECR, PARS, PCEA, PINE, SLOC, TABR, THOM, UFRA, UNTH, WILL. The S3 `collection.json` links the same 23 `*_all_ff04` items. This matches case3_search.sql's `IN (...)` list member for member. VERIFIED.
- **F2. 20 polygons in 8 groups.** case3_search.sql query 2, run as committed, returns 20 rows: UFRA 6, PCEA 3, PINE 3, MCGR 3, FRAN 2, LSAL 1, LNTH 1, MORR 1 (9964564, 171.2 ha, on 139031066). That is 8 groups, as listed in the article. VERIFIED.
- **F2a. Wording that leaves out the rule** ("20 land polygons go to single-line side channels", in the Details, research file, case3.sql and archive README). Across all methods, in the 23 groups, only `pair_side` gives land to edge types 1100 and 1150: 18 polygons on 1100 and 2 on 1150. So the wording holds without naming the rule. The 21st polygon in LNTH goes to edge type 2300 and is correctly outside "single-line side channel". VERIFIED.
- **F3. Case 3 verdict, "runs through the middle of it".** VERIFIED for the haloed tree part of 360213244 (0.55). Its supporting measurement was on two lines (finding 1).
- **F4. Intro, "gives each of its segments an upstream area".** 4,510,368 tree segments, 0 with a null area or an area at or below 0. VERIFIED. No "every stream segment" remains in the rendered page.
- **F5. Case 1 Details.**
  - 360216952 is one of README:207's four test side channels: VERIFIED.
  - "its water goes on through a second channel, 360216962": VERIFIED. Its foot 123041439 has `downstream_id` 123041497, on 360216962.
  - "Where 360216962 meets main flow, its mouth segment 123043588": VERIFIED. 123043588 is 360216962's segment at measure 0 and drains to 123043992 on 360887278, edge type 1250 (construction line, double-line river, main flow).
- **F6. Case 5, "one of the two middle values of the 1,898 shares".** n = 1,898 and the median is 13.692363. Rank 949 is 107002312 (13.689583) and rank 950 is 180011290 (13.695142). Their distances from the median differ by 1.8e-15. VERIFIED. The case5.sql comment says the same thing: VERIFIED.
- **F7. case7.sql comment and README:401-402** (1 main-flow `class IS NULL`, 212038783 TUTR, local codes out of order, #57). There is exactly 1 unclassed row, from source `mainflow`. 212038745 (measure 314) and 212038783 (measure 667) have no class while 212038785 (measure 506) has "local codes out of order". The rows match the issue's figures. VERIFIED.
- **F8. Date sentence, "case 3's on 2026-12-02 and 2026-12-03".** Consistent with case3_search.sql's 2026-12-03 note. VERIFIED.

**(2) Every sentence the round-5 fixes touch, and every other copy of the same facts, with verdicts**

Article (rendered at e1e4cf5):
1. Rmd:268, intro "each of its segments": holds (F4).
2. Rmd:308, "360216952 … one of the README's test side channels": holds (F5).
3. Rmd:308, "its water goes on through … 360216962": holds (F5).
4. Rmd:308, "Where 360216962 meets main flow, its mouth segment 123043588 takes 1.0% … 50%": holds (F5, plus `checks`).
5. Rmd:357, "In the 23 watershed groups with mapped floodplain it gives 20 land polygons to single-line side channels, in 8 of the groups": holds (F1, F2).
6. Rmd:357, "This one, in MORR, is 170 ha": holds (`checks`, 171.2 ha).
7. Rmd:357, "with 1,040 m of side channel through it": the scope is wrong (finding 1).
8. Rmd:357, "71% … mapped floodplain": holds (`checks`).
9. Rmd:359, verdict "the side channel runs through the middle of it": holds for the haloed line (F3, finding 1).
10. Rmd:359, "land beside side channels almost always stays with the river": not touched by the fixes, and it rests on round 4's 230 of 10,857. Still consistent: within the 23 groups only 20 land polygons go to side channels.
11. Rmd:376, the 23-group sentence and the list of 8 groups: holds (F1, F2, F2a).
12. Rmd:376, "this one, 9964564 (MORR), goes to segment 139031066 on side channel 360213244": holds (`checks`, query 2).
13. Rmd:433, "one of the two middle values": holds (F6). The map note "A share of 14 ha (the median across BC)" also holds, since both middle values round to 14.
14. Rmd:531, the date sentence: holds (F8).
15. Summary row 3, "mostly moves pieces of lakes and rivers; rarely land": holds (1,577 against 243; 20 in 23 groups).
16. Closing section, "rarely gives land to a side channel": holds.

SQL comments:
17. case3.sql:4-7: holds (F1, F2, 171 ha, 139031066 on 360213244).
18. case3_search.sql:18-20, the query 2 comment: holds (F2).
19. case3_search.sql:25-26, the `IN` list: holds (F1). It is still a literal set, but the comment now dates it against the catalogue (2026-12-03), which is the right contract here: a snapshot of a third party's catalogue, labelled as one.
20. case5.sql:1-4: holds (F6). The SQL's `ORDER BY abs(...), linear_feature_id` is unchanged, and the comment now says rounding, not the tie-break, picks the segment.
21. case7.sql:1-3: holds (F7).

Other tracked text:
22. README:401-402, the case-7 caveat: holds (F7).
23. README:218-222 ("whose local code is in order on their line … 1 not explained"), README:234, and qa.sql:420 ("bar 1 segment … not explained"): these describe the QA's own classes and filter, which still count 212038783 there. The gap between them and README:402 is exactly #57's subject (`gh issue view 57`, open, which names these README counts). Not a new defect.
24. research/fwa_mainflow_tree.md:78, item 1 of "Not settled": holds (F7).
25. research/fwa_mainflow_tree.md:79, "In the 23 watershed groups … 20 land polygons … in 8 groups": holds (F1, F2, F2a).
26. Archive README:8, the 23 groups, 20 polygons and 8 groups, 171 ha, 71%: holds. "1,040 m of side channel through its middle" has the scope wrong (finding 1). "A first count used five of the groups and found one": true.
27. Archive README:3 (Outcome), "Case 7, the README's '1 not explained', has a cause … (#57)": holds.
28. Archive progress.md:27, "the one land polygon … in the floodplain groups": WRONG, stale (finding 2).
29. Archive findings.md:70 and :74: they speak only of the superseded MORR picks and the floodplain URL, not the count. Hold.
30. Archive task_plan.md:18 ("covers BULK, KISP, MORR, NECR, KOTL and others") and :54: plan-time text. "And others" is accurate, so nothing false.
31. review-round5.md:175, "the 1,040 m on 360213244": false, since 457 m of the 1,040 is on 360213246 (finding 1). It is a review record; correcting it is optional, but the archive README sentence it fed is item 26.

#53's body (fetched 2026-12-03, updated 22:46:44Z):
32. Line 43, "23 watershed groups … 20 times, in 8 groups (FRAN, LNTH, LSAL, MCGR, MORR, PCEA, PINE, UFRA)": holds (F1, F2).
33. Line 43, "9964564 (MORR, 171 ha), 71% in the mapped ff04 floodplain": holds.
34. Line 43, "the side channel running through its middle": holds for 360213244's tree part (F3).
35. Line 27, the four test side channels: matches README:207.
36. The table at lines 36-41: not touched. Its rows add up: 227 + 16 = 243 polygons, and 35,831 + 2,240 = 38,071 ha.

**Complete or not.** The set is complete for what this round was asked to cover:
- every sentence in diff_r5.txt (items 1-9, 11-14, 17-22, 24-26, plus review-round5.md as item 31);
- every other copy of the same facts in tracked text, found with `git grep` over "five groups", "MORR, NECR", "one land polygon", "only polygon", "river side/edge", "every stream segment", "nearest the median", "no anomaly in its codes", "not explained", "test side channels", "23 groups", "20 land polygons", "through its middle", "two middle", "each of its segments", and over MORR, 9964564 and KOTL in the #55 archive (items 10, 15, 16, 23, 27-30);
- #53's whole body (items 32-36).

Not covered: tracked text in other issues' archives (#2, #4, #13, #24), which matched only unrelated "five groups" (the Nechako diversion) and "not explained" (#4's 17-segment class, from an earlier build). Item 10 rests on round 4's measurement, cross-checked only for consistency.
