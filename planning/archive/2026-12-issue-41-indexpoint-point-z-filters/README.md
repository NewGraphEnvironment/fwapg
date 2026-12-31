## Outcome

`fwa_indexpoint()` now returns a point with the stream's z and m (migration `202612310959`), and takes `include_disconnected` and `include_null_localcodes` (`202612311002`), both applied before the nearest segment of each stream is picked and both defaulting to today's rows. The second also fixes the error for a point exactly on the line between two watershed groups. Each is on its own branch cut from upstream's `main`, `indexpoint-point-z` and `indexpoint-stream-filters`, and both are on `newgraph`. The texts for upstream are in `drafts.md`, not sent. The rest of the October rework, the functions that find nothing at a stream's head and the measure read from the stream's m, was split out to #73. What is known is in `research/fwa_position_codes.md`.

## Measurement

- The point: 14,640 rows from 2,933 random points, every other column identical, the position moved by at most 2.3e-10 m.
- The filters: no change with none given (the same 14,640 rows). With both `false`, 14,631 rows, the same as an independent query, and 26 streams kept that filtering afterwards drops.
- Time per point: 2.0 ms before, 1.2 ms with both.
- The returned measure against the stream's m, over all 4,907,441 segments: under 1 cm, except on two segments where `length_metre` does not match the geometry (175 m and 82 m). The plan and the first drafts said "a few mm", which was the largest value in the sample. Review round 2 found it, before anything was sent.
- `test_FWA_IndexPoint.sql` 22 of 22. Each one-change revert, and each default flipped, turns at least one case red. The `wet` and `link` packages' own trials pass.
- A wrong turn: the first `wet` and `link` runs reported no failures because their live tests had skipped.

## Evidence

`findings.md`, "Built and measured 2026-12-31": temporary functions and rolled-back transactions on the loaded provincial database. No run logs were kept.

## Owed

- Send the first text once it is approved and #71's order reaches it, then the second once the first is settled. Upstream squashes its merges, so first move the second branch: `git rebase --onto upstream/main indexpoint-point-z indexpoint-stream-filters`, check that its diff holds one migration, run its tests again, and push it under a new branch name (no force push)
- Update #41's list and its row in #71. #41 stays open until both are sent
- Apply the pending migrations to the local loaded database, only when the owner says so
- Where the filters migration is applied to a shared database: read the grants on both functions first, put them back after, and restart `pg_featureserv`. The grants there were not read while planning

Closed by: the pull request for branch 41-fwa-indexpoint-follow-ups-send-the-rest
