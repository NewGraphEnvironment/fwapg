## Reference network: the Nechako stream-temperature model, rerun

The hand-built network the tree's SSN object is compared with (NewGraphEnvironment/fwapg#62):
`SSN-distances-temp.R` in NewGraphEnvironment/fish-passage-22b at `e141e05`, rerun in 2026 against a local fwapg
database. The original outputs are not in that repository, so these are a rerun on the current FWA, not the files
the original model read.

    ./reference_rebuild.sh     # needs DATABASE_URL; about 2 min

The script clones the reference, cuts the lines it reruns and sources them unchanged:

- lines 6-606: the sites indexed to the network, the network built from their watershed codes, flow connection,
  and downstream and total hydrologic distance;
- lines 712-719: euclidean distance.

Only data access is replaced. The three fwapgr calls those lines make are defined in `reference_rebuild.R` under
the same names, against the database, and return what the API returned: EPSG:4326, XYZ, integer ids, the
geometry column named `geometry`, and an empty set in EPSG:4326 where no stream is within the tolerance
(`fwa_index_point` → `whse_basemapping.fwa_indexpoint`, `fwa_query_collection` → a query on
`fwa_stream_networks_sp`). The sites are the reference's own, read from Zenodo 6426024's `NHG Data ReadMe.txt`
as its `clean-water-temp.R` reads them, with its hand-fixed MTL position.

**Not rerun: area and the weight matrix (lines 608-711).** Their `hydroshed()` reads HydroBASINS level 12
(`postgisftw.hydroshed`), not the FWA, and those tables are not loaded here. The reference model does not use the
weights: `ssn-air2stream.stan` takes the downstream and total hydrologic distance and flow connection, and no
weight matrix, and its covariance is `var_td * exp(-3 H / alpha_td)` plus a nugget on every pair (flow-connected
pairs by H, others by D + D', which is H).

### Outputs

| file | holds |
|---|---|
| `points.csv` | the 22 sites indexed, with linear feature, blue line key, measure and distance to stream |
| `total_hydrologic_distance.csv`, `downstream_hydrologic_distance.csv`, `euclidean_distance.csv` | 22 x 22, metres |
| `flow_connected.csv` | 22 x 22, 1 when one site is upstream of the other |
| `segments.csv` | the network's 233 merged segments, without geometry |
| `chilako_connector.csv` | the two features the script added to join the Chilako to the Nechako |

### What the rerun found

Recorded as found; the script is not fixed here.

- **22 sites, not 23.** CSC (Cheslatta Lake) has no stream within the script's 250 m tolerance. wet does not place
  it on the tree either.
- **SFL and ESR are on the same segment** (701115554, the Endako). The earlier ReadMe puts SFL at the Endako's
  position, 6 km from the Stellako, where the later record and wet put it.
- **The Chilako connector is not at the Chilako.** The script measures each candidate's distance to the first
  intersection point, then sorts by route measure and keeps two. It keeps two connection segments (edge type
  1450) at measure 0, 37 and 38 km from that point. The matrices do not depend on the connector: they come from
  watershed codes and route measures, not the geometry.
- **Two watershed groups exceed the API's limit.** The first query reads each of 12 groups with the API's default
  limit of 10,000 features: UNRS has 10,089 and FRAN 12,641. The original run may have been cut there; this rerun
  is not. Which watershed keys the original took from those groups cannot be checked.
