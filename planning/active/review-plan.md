# Plan review for #45, 2026-12-29

Blockers raised: 1
Owner forks: 0

One independent reviewer, read-only. Each finding was probed or read against the code before it was folded.

- **B1 Blocker, folded.** A migration's own `COMMIT` ends the outer transaction, so the planned rollback would have left the change in the loaded database. All the migrations on this branch carry it. The plan now strips and greps, and checks the functions' md5 after each run.
- **G1 Gap, folded.** The local database has run no migration: `test_FWA_IndexPoint.sql` prints two `f` and `test_FWA_WatershedAtMeasure.sql` errors today (both reproduced). The trial applies the three function migrations first.
- **G2 Gap, folded.** The upstream draft went to #45's public body before approval. It now stays in `drafts.md` until then.
- **G3 Gap, folded.** A start rounded to just below itself also returns nothing (reproduced). Added to the findings and the measurement.
- **G4 Gap, folded.** The research correction covers both paragraphs that call the #41 rework merged.
- **O1 Ordering, folded.** The measurement runs before the push.
- **O2 Ordering, folded.** The order is sound; the plan now says what to do if upstream changes the file after a database has run ours.
- **S1 Assumption, folded in part.** The reason given for the rounding was wrong and is fixed. The simpler form offered was declined: it missed 2 of 39,345 rounded starts that the two-sided clamp is built to place.
- **S2 Assumption, folded.** #41's "after he merges it" is corrected at the end.
- **Scope, folded.** The interval functions' output and the `link` workaround are stated.
- **A1 Acceptance, folded.** A test for the lower clamp, and a revert for it.
- **A2 Acceptance, folded.** The 1 cm limit is tested at the one real break in a line (reproduced).
- **A3 Acceptance, folded.** The open decision is reworded by what changes for the owner. It was open before the review, so it is not counted as a fork the review raised.

## Files the plan names

```
db/migrations
db/create_migration.sh
db/migrate.sh
db/schema.sql
tests/README.md
tests/test_FWA_LocateAlong.sql
tests/test_FWA_IndexPoint.sql
research/fwa_position_codes.md
```
