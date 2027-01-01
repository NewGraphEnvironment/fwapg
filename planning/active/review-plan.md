# Plan review of #73, 2026-12-31

Blockers raised: 3
Owner forks: 1

By a fresh reader, before the baseline. Each finding was checked before it was folded in; none was declined outright.

1. Blocker: the plan gave half of `FWA_LocateAlong`'s rule, and the full rule returns a segment twice in `FWA_WatershedStream` just below a line's start. **Folded**: the rule as SQL, the held measure in the join, and a test. Reproduced, 2 rows for 1 segment, and 1 with the held measure.
2. Blocker (acceptance): "0 on all rows by calling the functions" cannot pass, because one trace reads `fwa_streams`. **Folded.** 3,710 of 48,762 sampled segments are missing there.
3. Blocker: "within 1 cm" in the border function would be built as a wider end for every segment. **Folded**, with a check. Reproduced: 1 segment becomes 2 just above nearly every junction.
4. Gap: `FWA_NetworkTrace`, `FWA_NetworkTraceAgg` and `FWA_WatershedAtMeasure` call the changed functions. **Folded**, with two test cases. Reproduced: 4 rows at a head against 1, and 32 rows for 16 segments.
5. Gap: which rule to follow was filed as mechanism, though the issue leaves it to the plan gate. **Folded** as open decision 2.
6. Gap: decision 1 understated its effect (about half, not "smaller"), did not say that it drops a line of the issue, and (b) had no build instructions. **Folded.**
7. Acceptance: tests that prove nothing: the overlap case on `FWA_WatershedStream`, the `postgisftw` copies, past the head on the watershed functions. **Folded.** Cases for the upstream trace and the gap were given; the gap case was checked (0 rows today).
8. Gap: the row at a head is not always the same type. **Folded in part**: sliced to the segment's last m it was a `MultiPoint` at both heads tried, so the plan asks for that slice and a test of the type.
9. Ordering: a late merge of the filters migration also puts the calculated measure back. **Folded.**
10. Ordering: the first migration's stamp would make `db/migrate.sh` skip #41's two if it were merged first, and the stacked branches need a rebase after a squash. **Folded.**
11. Gap: the exact-head case needs #45, which upstream lacks. **Folded.** Checked: 0 rows from the installed function on both segments.
12. Assumption: `bcdata bc2pg` also writes to `bcdata.log`. **Folded** (`--no_timestamp`, read in its help).
13. Minor: `tests/README.md` lacks `test_FWA_DownstreamTrace.sql`. **Folded**, checked.

Found sound by the reviewer: the traces' tolerance arithmetic and joins, the hold in both watershed functions, the state of the database, the branch bases, and October's channel width script against today's signature. Not checked by the reviewer: the large comparisons, the October counts, the outside packages, the new border function's body, and option 1(b).

## Files the plan names

```
db/schema.sql
db/migrate.sh
db/migrations/202612291625__locatealong_segment_gap.sql
db/migrations/202612310959__indexpoint_point_z.sql
db/migrations/202612311002__indexpoint_stream_filters.sql
tests/README.md
tests/test_FWA_DownstreamTrace.sql
tests/test_FWA_UpstreamTrace.sql
tests/test_FWA_UpstreamBorderCrossings.sql
tests/test_FWA_IndexPoint.sql
tests/test_FWA_LocateAlong.sql
tests/test_FWA_WatershedAtMeasure.sql
docs/01_usage.md
docs/03_functions.md
README.md
CLAUDE.md
CHANGES.txt
research/fwa_position_codes.md
extras/channel_width/sql/fiss_stream_sample_sites_events.sql
extras/channel_width/sql/channel_width_measured.sql
```
