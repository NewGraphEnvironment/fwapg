# Plan review of #41, 2026-12-30

Blockers raised: 0
Owner forks: 1

By a fresh reader, before the baseline. Each finding was checked before it was folded in; none was declined.

1. Scope: the plan set aside the owner's October choice to move `extras/channel_width` onto `fwa_indexpoint()`, and called it mechanism. **Folded** as open decision 2. Confirmed in the October plan, decision 4.
2. Gap: open decision 1 did not say that the owner had already chosen the stream's m, that the point's m and the returned measure would differ under (a), or that a 2D cast fails in every option. **Folded.**
3. Gap: the point's migration arriving after the filters one leaves two functions, and existing calls become ambiguous. **Folded** as a rule and a test. Reproduced with temporary functions: calls with 1 and 3 arguments fail with "is not unique", and resolve once the old signature is dropped.
4. Ordering: upstream squashes, so the second branch needs a rebase before it is offered. **Folded.** 204's merge commit has one parent and is not the branch's tip.
5. Ordering: trials that replace a function cannot run side by side. **Folded.** The lock lasts for the transaction.
6. Acceptance: in a transaction the first error hides later results. **Folded** (`ON_ERROR_ROLLBACK`, an error counts as red).
7. Acceptance: two Phase 2 tests had no revert that turns them red. **Folded**, two reverts added. `ST_LineLocatePoint` errors on a MultiPoint, checked.
8. Gap: the docs replacement would name the column `st_force2d`. **Folded**, checked.
9. Assumption: the Sooke River example is already out of date (350.253 printed, 350.300 today). **Folded**, checked.
10. Gap: grants and the web service on a shared database. **Folded** under Owed and in the second text. A comment on upstream's 201 says the grants need putting back.
11. Gap: the trial variables of `wet` and `link` take different forms. **Folded**, read in both helpers.
12. Gap: the filters' conditions were not written down. **Folded.**
13. Minor: `bcbasins` also writes the points to a shapefile. **Folded**, read in its source.

Checked by the reviewer and found sound: decision 1's nearest-stream numbers (run again: 257 and 0, 281 and 525), why the m is lost, the filters' test cases, the pinned point, the state of the database, `db/migrate.sh`'s ordering, and the callers. Not checked: the five-stream figures, the grants on a shared database, and any trial of the migrations, which do not exist yet.

## Files the plan names

```
db/migrations/202610240132__indexpoint_tiebreak.sql
db/migrations/202611191911__slicewatershedatpoint_clamp.sql
db/migrations/202612291625__locatealong_segment_gap.sql
db/schema.sql
db/migrate.sh
db/create_migration.sh
tests/test_FWA_IndexPoint.sql
tests/test_FWA_LocateAlong.sql
docs/01_usage.md
docs/03_functions.md
README.md
CHANGES.txt
research/fwa_position_codes.md
extras/channel_width/sql/fiss_stream_sample_sites_events.sql
```
