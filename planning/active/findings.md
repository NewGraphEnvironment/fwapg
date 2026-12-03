# Findings — Build a spatial stream network model for one basin from the main-flow tree (#62)

## Issue context

**If we do it:** we have a spatial stream network model built end to end from the main-flow tree, for one basin, and know whether it reproduces the hand-built stream-temperature models it is meant to replace. **If we never do:** the tree (#2) and its upstream area (#4) stay checked pieces that no model has used, and every project keeps building its network by hand.

## Problem

The pieces a spatial stream network model (SSN2, built with SSNbler) needs from fwapg are done and checked:

- a network with no splits: the main-flow tree (#2), 0 splits province-wide, built by SSNbler with no node errors on the fixed fork (#16, #19);
- additive weights: the tree's upstream area (#4), additive at every confluence, SSNbler's additive function values equal to plain arithmetic, and side channels no longer weighted as their river (#55's chart: a median share of 0.5% instead of 50%).

No model has been built from them yet. The two hand-built stream-temperature SSN models (Skeena and Nechako) are the reference: each made its own tree by hand, keyed on blue line keys and measures.

## What to build

For one basin (the Nechako or a Skeena sub-basin, whichever the reference model's sites cover best):

1. Export the tree subset with `upstream_area_ha` (as `ssnbler_check.sh` does).
2. Snap the reference model's temperature sites to the tree.
3. SSNbler: `lines_to_lsn`, `sites_to_lsn`, `afv_edges`/`afv_sites` from the tree's area, `ssn_assemble`.
4. Fit the reference model's SSN2 specification on it.
5. Compare with the reference fit: sites placed, covariance parameters, fixed effects, prediction error.

## Done when

- One command builds the SSN object for the basin from a database with the tree built.
- The fit is compared with the reference model's in a short write-up, saying where they differ and why (network, weights or sites).

## Questions for the plan gate

- Which basin, and which reference model's data can this repo use.
- Where the model code lives: `extras/mainflow_tree/` or a separate repo.

Follows #2 and #4. Related: #19 (every watershed group on the fixed SSNbler fork), #53 (side-channel land, which could shift some weights).

## Errors Encountered

| Error | Resolution |
|-------|------------|
