# Build an SSN object from a main-flow tree subset (NewGraphEnvironment/fwapg#62).
#
#   Rscript ssn_build.R <edges file> <sites file> <lsn directory> <ssn path>
#
# <edges file> holds the subset ssn_build.sh exports (sql/ssn_subset.sql): tree
# segments as FWA digitizes them, from the downstream end, with linear_feature_id,
# upstream_area_ha and afv_tree, the additive function value worked out over the
# whole tree. <sites file> holds the sites already snapped onto the segment wet
# placed them on, with station_number and linear_feature_id.
#
# Every line is reversed (SSNbler wants lines in the direction of flow), the
# landscape network is built with check_topology = TRUE, the sites are snapped to
# it, and upstream distances and additive function values are computed from the
# tree's upstream area with no overrides. The SSN object is assembled at <ssn
# path> and its distance matrices written. Exits 1, after printing why, on a node
# error, more than one outlet, edge relationships that are not one per edge less
# the outlet, a site that did not land on its own segment, or an additive
# function value more than 1e-9 from afv_tree, relative.

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 4) {
  stop("usage: Rscript ssn_build.R <edges file> <sites file> <lsn directory> <ssn path>")
}
edges_file <- args[1]
sites_file <- args[2]
lsn_path <- args[3]
ssn_path <- args[4]

fail <- function(...) {
  cat("failed:", ..., "\n")
  quit(status = 1)
}

d <- packageDescription("SSNbler")
src <- if (identical(d$RemoteType, "github")) {
  paste0(d$RemoteUsername, "/", d$RemoteRepo, "@", substr(d$RemoteSha, 1, 7))
} else if (!is.null(d$Repository)) d$Repository else "local"
cat("ssnbler:", d$Version, src, " ssn2:", as.character(packageVersion("SSN2")), "\n")

streams <- sf::st_read(edges_file, quiet = TRUE)
streams <- sf::st_zm(streams)
streams <- sf::st_cast(streams, "LINESTRING", warn = FALSE)
sf::st_geometry(streams) <- sf::st_reverse(sf::st_geometry(streams))

sites <- sf::st_read(sites_file, quiet = TRUE)
sites <- sf::st_zm(sites)

# lines_to_lsn writes node_errors.gpkg only when it finds errors and never removes
# an old one
unlink(file.path(lsn_path, "node_errors.gpkg"))

# the tolerances ssnbler_check.R uses, and why, are set out there
edges <- SSNbler::lines_to_lsn(
  streams,
  lsn_path = lsn_path,
  check_topology = TRUE,
  snap_tolerance = 0.001,
  topo_tolerance = 1,
  overwrite = TRUE,
  use_parallel = nrow(streams) >= 46340,
  no_cores = 4,
  verbose = FALSE
)

nodes <- sf::st_read(file.path(lsn_path, "nodes.gpkg"), quiet = TRUE)
n_outlets <- sum(nodes$nodecat == "Outlet")
n_errors <- if (file.exists(file.path(lsn_path, "node_errors.gpkg"))) {
  nrow(sf::st_read(file.path(lsn_path, "node_errors.gpkg"), quiet = TRUE))
} else 0
rel <- read.csv(file.path(lsn_path, "relationships.csv"))
cat("lines:", nrow(streams), " node errors:", n_errors, " outlets:", n_outlets, " relationships:", nrow(rel), "\n")
if (n_errors > 0) fail(n_errors, "node errors, see", file.path(lsn_path, "node_errors.gpkg"))
if (n_outlets != 1) fail(n_outlets, "outlets, the subset has one")
if (nrow(rel) != nrow(streams) - 1 || anyDuplicated(rel$fromedge)) fail("edge relationships are not one per edge less the outlet")

# Each site lies on its own segment, away from either end (ssn_build.sh), so the
# nearest edge is that segment, at no distance
n_sites <- nrow(sites)
obs <- SSNbler::sites_to_lsn(
  sites,
  edges,
  snap_tolerance = 1,
  save_local = TRUE,
  lsn_path = lsn_path,
  file_name = "obs",
  overwrite = TRUE,
  verbose = FALSE
)
landed <- edges$linear_feature_id[match(obs$rid, edges$rid)]
moved <- obs$station_number[is.na(landed) | landed != obs$linear_feature_id]
cat("sites:", n_sites, " snapped:", nrow(obs), "\n")
if (nrow(obs) != n_sites) fail(n_sites - nrow(obs), "sites did not snap")
if (length(moved) > 0) fail("sites off their own segment:", paste(moved, collapse = ", "))

edges <- SSNbler::updist_edges(edges, lsn_path = lsn_path, calc_length = TRUE, save_local = TRUE, overwrite = TRUE, verbose = FALSE)
obs <- SSNbler::updist_sites(list(obs = obs), edges, length_col = "Length", lsn_path = lsn_path, save_local = TRUE, overwrite = TRUE)$obs

edges <- SSNbler::afv_edges(
  edges,
  lsn_path = lsn_path,
  infl_col = "upstream_area_ha",
  segpi_col = "areaPI",
  afv_col = "afvArea",
  save_local = TRUE,
  overwrite = TRUE
)
# SSNbler's values on the subset, held to the same values over the whole tree:
# equal only when every sibling of every path edge is in the subset. Relative,
# since values go down to about 1e-7 and SSN2 uses their ratios.
off <- abs(edges$afvArea - edges$afv_tree) / edges$afv_tree
cat(sprintf("afv: %.3g to %.3g, largest relative difference from the whole tree %.2g\n", min(edges$afvArea), max(edges$afvArea), max(off)))
if (anyNA(off) || max(off) > 1e-9) fail(sum(is.na(off) | off > 1e-9), "edges differ from the whole tree's additive function value")

obs <- SSNbler::afv_sites(list(obs = obs), edges, afv_col = "afvArea", lsn_path = lsn_path, save_local = TRUE, overwrite = TRUE)$obs

ssn <- SSNbler::ssn_assemble(
  edges = edges,
  lsn_path = lsn_path,
  obs_sites = obs,
  ssn_path = ssn_path,
  import = TRUE,
  check = FALSE,
  afv_col = "afvArea",
  overwrite = TRUE,
  verbose = FALSE
)
# ssn_assemble skips its own check unless verbose, so the check runs here
if (!isTRUE(SSNbler::ssn_check(ssn, check_obs = TRUE, verbose = FALSE))) fail("ssn_check found a problem in the SSN object")
SSN2::ssn_create_distmat(ssn, overwrite = TRUE)
cat("ssn:", ssn_path, " networks:", length(unique(ssn$edges$netID)), " obs:", nrow(ssn$obs), "\n")
cat("result: ok\n")
