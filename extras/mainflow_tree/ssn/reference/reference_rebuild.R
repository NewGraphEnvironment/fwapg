# Rerun of fish-passage-22b@e141e05 SSN-distances-temp.R, lines 6-606 and 712-719
# (network, site connectivity, downstream and total hydrologic distance,
# euclidean distance), sourced unchanged. Only data access is replaced: the
# fwapgr calls it makes are defined below against a local fwapg database, under
# the same names, returning what the API returned (EPSG:4326, XYZ, integer ids).
# The area and weight part (608-711) is not run: its hydroshed() reads
# HydroBASINS, which the reference model (ssn-air2stream.stan) never uses.
#
#   Rscript reference_rebuild.R <out dir> <dir holding ref_body.R and ref_euclid.R>
#
# reference_rebuild.sh cuts those two files from a clone at e141e05 and runs this.

suppressPackageStartupMessages({
  library(tidyverse); library(magrittr); library(sf); library(units); library(DBI)
})
args <- commandArgs(trailingOnly = TRUE)
out <- args[1]
dir.create(out, showWarnings = FALSE)
here <- args[2]
# DATABASE_URL, as every script here takes it
u <- regmatches(Sys.getenv("DATABASE_URL"), regexec("^postgres(ql)?://([^:@/]+)(:([^@/]*))?@([^:/]+)(:([0-9]+))?/([^?]+)", Sys.getenv("DATABASE_URL")))[[1]]
if (length(u) == 0) stop("DATABASE_URL is not set or not postgresql://user[:password]@host[:port]/db")
# user and password percent-decoded, as libpq (psql, ogr2ogr) reads them; query
# parameters (?sslmode=...) are not read here
con <- dbConnect(RPostgres::Postgres(), user = utils::URLdecode(u[3]), password = utils::URLdecode(u[5]),
  host = u[6], port = if (nzchar(u[8])) as.integer(u[8]) else 5432, dbname = u[9])

# poispkgs helpers the lines use
if_else2 <- function(condition, true, false) dplyr::if_else(condition, true, false)

any_to_int <- function(x) {
  # the API's features arrive with their geometry column named geometry
  x <- sf::st_set_geometry(x, "geometry")
  for (n in names(x)) if (is.double(x[[n]]) && !inherits(x[[n]], "sfc") && all(is.na(x[[n]]) | x[[n]] == round(x[[n]])) && n != "downstream_route_measure" && n != "upstream_route_measure") x[[n]] <- as.integer(x[[n]])
  x
}

fwa_index_point <- function(x, y, srid = 4326, tolerance = 5000, limit = 1) {
  q <- sprintf("SELECT linear_feature_id, gnis_name, wscode_ltree::text AS wscode_ltree, localcode_ltree::text AS localcode_ltree,
      blue_line_key, downstream_route_measure, distance_to_stream, bc_ind, ST_Transform(geom, 4326) AS geom
    FROM whse_basemapping.fwa_indexpoint(ST_Transform(ST_SetSRID(ST_MakePoint(%.10f, %.10f), %d), 3005), %f, %d)",
    x, y, srid, tolerance, limit)
  px <- x; py <- y
  x <- st_read(con, query = q, quiet = TRUE)
  # no stream within the tolerance: the API answered an empty set in EPSG:4326
  if (nrow(x) == 0) { cat("fwa_index_point: no stream within", tolerance, "m of", px, py, "\n"); x <- st_set_crs(x, 4326) }
  any_to_int(x)
}

# the filters these lines pass: watershed_group_code_50k = <group>, watershed_key = <key>
fwa_query_collection <- function(collection_id, filter = NULL, limit = 10000) {
  stopifnot(collection_id == "whse_basemapping.fwa_stream_networks_sp", length(filter) == 1)
  col <- names(filter)
  stopifnot(col %in% c("watershed_group_code_50k", "watershed_key"))
  val <- if (is.character(filter[[1]])) dbQuoteString(con, filter[[1]]) else as.character(filter[[1]])
  q <- sprintf("SELECT linear_feature_id, watershed_group_id, edge_type, blue_line_key, watershed_key, fwa_watershed_code,
      local_watershed_code, watershed_group_code, downstream_route_measure, length_metre, feature_source, gnis_id,
      gnis_name, left_right_tributary, stream_order, stream_magnitude, waterbody_key, blue_line_key_50k,
      watershed_code_50k, watershed_key_50k, watershed_group_code_50k, gradient, feature_code,
      wscode_ltree::text AS wscode_ltree, localcode_ltree::text AS localcode_ltree, upstream_route_measure,
      ST_Transform(ST_Force3DZ(geom), 4326) AS geom
    FROM whse_basemapping.fwa_stream_networks_sp WHERE %s = %s ORDER BY linear_feature_id", col, val)
  x <- st_read(con, query = q, quiet = TRUE)
  cat("fwa_query_collection", col, filter[[1]], "rows:", nrow(x), if (nrow(x) > limit) paste0("(the API's limit of ", limit, " would have cut this)"), "\n")
  any_to_int(x)
}

# The reference's sites: NHG Data ReadMe.txt of Zenodo 6426024, as clean-water-temp.R
# reads it, with its hand-fixed MTL position
readme <- readLines(file.path(tools::R_user_dir("wet", "cache"), "temp_loggers", "nhg", "6426024", "NHG Data ReadMe.txt"), warn = FALSE, encoding = "UTF-8")
head_i <- grep("\\(([A-Z]{3})\\):\\s*$", readme)
code <- sub(".*\\(([A-Z]{3})\\):\\s*$", "\\1", readme[head_i])
meta <- readme[head_i + 1]
meta[code == "MTL"] <- "Metadata: (54° 52' 45.4\" N, 125° 08' 32.4\" W; 716 m; 7/17/2020 - 6/29/2021)"
g <- regmatches(meta, regexec("([0-9]+)\\D+([0-9]+)'\\s*([0-9.]+)\"\\s*N,\\s*([0-9]+)\\D+([0-9]+)'\\s*([0-9.]+)\"\\s*W", meta))
stopifnot(all(lengths(g) == 7), length(code) == 24)
dd <- function(v) as.numeric(v[1]) + as.numeric(v[2]) / 60 + as.numeric(v[3]) / 3600
sites_long_lat <- tibble(
  site = code,
  Latitude = vapply(g, function(v) dd(v[2:4]), 0),
  Longitude = -vapply(g, function(v) dd(v[5:7]), 0)
)

source(file.path(here, "ref_body.R"), echo = FALSE)
source(file.path(here, "ref_euclid.R"), echo = FALSE)

# what the reference saved (sbf_save_object / sbf_save_data, 726-736)
wm <- function(m, f) write.csv(data.frame(site = rownames(m), m, check.names = FALSE), file.path(out, f), row.names = FALSE)
wm(downstream_hydrologic_distance, "downstream_hydrologic_distance.csv")
wm(total_hydrologic_distance, "total_hydrologic_distance.csv")
wm(euclidean_distance, "euclidean_distance.csv")
wm(flow_connected * 1, "flow_connected.csv")
# the indexed point on the stream, in BC Albers, beside its attributes
xy <- st_coordinates(st_transform(st_zm(points), 3005))
write.csv(data.frame(st_drop_geometry(points), x_3005 = xy[, 1], y_3005 = xy[, 2]), file.path(out, "points.csv"), row.names = FALSE)
# segments without geometry (the script rebuilds them), one row per merged segment
seg <- st_drop_geometry(segments)
seg$length_m <- as.numeric(st_length(segments))
write.csv(as.data.frame(seg), file.path(out, "segments.csv"), row.names = FALSE)
write.csv(st_drop_geometry(nechako_chilako_intersection)[, c("linear_feature_id", "blue_line_key", "edge_type", "downstream_route_measure", "distance")],
  file.path(out, "chilako_connector.csv"), row.names = FALSE)
cat("sites:", nrow(points), " segments:", nrow(segments), " connector:", paste(nechako_chilako_intersection$linear_feature_id, collapse = ", "), "\n")
