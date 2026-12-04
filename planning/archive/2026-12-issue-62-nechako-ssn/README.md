# Build a spatial stream network model for one basin from the main-flow tree (#62)

## Outcome

`extras/mainflow_tree/ssn/` builds an SSN2 object for the Nechako from the main-flow tree with one command
(`ssn_build.sh`). The subset is each site's path to the mouth plus every sibling stub, which gives each edge the
whole tree's additive function value without building the whole basin. The 22 sites are those of the
hand-built air2stream stream-temperature reference model (fish-passage-22b, `SSN-distances-temp.R`), placed by
`wet`. The reference network was rerun against the local database with only its data access replaced
(`ssn/reference/`). It was compared pair by pair with the tree's, and the reference's covariance and SSN2's
tail-up and tail-down models were fitted on both networks. What was learned:

- the two networks differ mainly at the Chilako, which the tree drains through a side channel;
- the reference model uses no weights, so the tree's additive area adds a tail-up option rather than replacing
  anything;
- at 22 sites the covariance parameters are weakly identified.

The verdict is in `research/fwa_mainflow_tree.md`, "A model built on the tree", and the write-up is
`extras/mainflow_tree/ssn/README.md`. The plan review found that the reference's area comes from HydroBASINS and
that its weight matrix is never read. That changed Phase 3: no reference SSN object was built.

The branch-mode code check ran 13 rounds. Rounds 3-12 each found a defect inside the previous round's fix,
nearly all in `ssn_build.sh`'s exit handling: the run log, the lock, signals, bash 3.2's stdout buffer, and
outputs left by a failed run. In the late rounds the defects were mostly comment claims, not code, and two
sentences were cut, not reworded, once they had failed review twice. The loop ended on an enumeration
(`review-enumeration.md`), whose two tables round 13 found to hold:

- the exit paths, faults and signals injected under `/bin/bash` 3.2;
- every claim in the script's 28 comment passages, each with its evidence.

The verdict file is `review-verdict.md`. Problems in the code `ssn_build.sh` shares with `../ssnbler_check.sh`,
which predates the branch, are in fwapg#63.

## Measurement

- **Sites.** `wet` places 22 of the reference's 23 sites on the tree (1.2 to 102.6 m from their segment). CSC is
  unplaced and was left out, not placed by hand.
- **Build.** 5,455 lines (3,169 path edges, 2,286 stubs) out of the basin's 209,531. 0 node errors, 1 outlet,
  22 sites. afvArea runs 5.84e-08 to 1 and is within 3.9e-15 (relative) of the whole tree's value; the limit
  is 1e-9.
  - First run 2026-12-04T00:03Z: 1-2 min, peak resident memory 2.9 GB.
  - Last run 2026-12-04T18:14Z, at ea54b99, after the review's fixes: 67 s, exit 0.
- **Guard checks.**
  - With one stub deleted, three of the 9 subset tests go false.
  - With the edges fed less one stub, the build fails on 1,766 edges whose additive function value differs
    from the whole tree's (largest difference 0.0074).
- **Reference rerun.** 2 min 9 s from a fresh clone at e141e05, byte-identical to the scratch run. 233 merged
  segments, 54 flow-connected pairs of 231. The first query returns more rows than the API's default limit of
  10,000.
- **Pairs.** Flow connection agrees on 229 of 231 pairs; the two that differ are SFL's. Total hydrologic
  distance correlates at 0.997, median relative difference 0.0074. The large differences:
  - the Chilako, 33-40 km;
  - SFL, 11.4 km;
  - the reservoir sites against sites below them, 3.1 km.
- **Fits** (`ssn/results/fits.csv`), as AIC / LOOCV RMSE:
  - the reference's covariance by ML: 82.58 / 0.985 on its own distances, 81.13 / 0.932 on the tree's;
  - SSN2 REML on the tree: tail-down 73.25 / 0.895, tail-up 89.97 / 1.880, both 76.57 / 0.899.
  - Ranges of 1,900 to 69,000 km: weakly identified.
- **Wrong turns kept.** A first hypothesis, that the reference counts each site's own merged segment twice, was
  tested against its segment table and rejected. In the review, four test probes were themselves wrong (stubs
  with a wrong argument, an edit that did not apply, a stub another reviewer had rewritten). Each showed itself
  as a case that did not fail where it should have, and was fixed before its table was recorded.

## Evidence

`extras/mainflow_tree/ssn/results/*.csv` and `extras/mainflow_tree/ssn/reference/*` (committed outputs).
The local `extras/mainflow_tree/ssn/data/runs.log` (untracked) holds one line per build.

## Owed

- Mark #62 done by hand once the PR into `newgraph` merges, with a comment naming the PR (a merge into `newgraph` closes nothing on its own)

Closed by: the pull request for branch 62-build-a-spatial-stream-network-model-for
