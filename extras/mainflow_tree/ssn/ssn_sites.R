# The sites of the reference Nechako stream-temperature model (fish-passage-22b,
# SSN-distances-temp.R), from wet's logger registry (NewGraphEnvironment/fwapg#62).
#
#   Rscript ssn_sites.R <csv out>
#
# The reference read UNBC NHG's 2019-21 record (Zenodo 6426024) and dropped SLS,
# which is on a spillway. wet reads the 2019-24 record (Zenodo 15053907) and maps
# each site to its 6426024 code (prior_code), and places each on the main-flow
# tree (nhg_15053907_placement.csv, tree_linear_feature_id). A site wet did not
# place is written with an empty linear_feature_id and its reason, and is not
# placed here.

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 1) stop("usage: Rscript ssn_sites.R <csv out>")

if (packageVersion("wet") < "0.7.3") stop("wet 0.7.3 or later: pak::pak(\"NewGraphEnvironment/wet@v0.7.3\")")
reg <- function(f) read.csv(system.file("extdata", "temp_loggers", f, package = "wet"), na.strings = "")
sites <- reg("nhg_15053907_sites.csv")
placed <- reg("nhg_15053907_placement.csv")
if (anyDuplicated(placed$station_number)) stop("wet's placement lists a site twice")

sites <- sites[!is.na(sites$prior_code) & sites$prior_code != "SLS", c("station_number", "prior_code", "name", "lon", "lat")]
sites <- merge(sites, placed[, c("station_number", "tree_linear_feature_id", "reason")], by = "station_number", all.x = TRUE)
names(sites)[names(sites) == "tree_linear_feature_id"] <- "linear_feature_id"
sites <- sites[order(sites$prior_code), ]
if (nrow(sites) != 23) stop("expected the reference's 23 sites, found ", nrow(sites))
write.csv(sites, args[1], row.names = FALSE, na = "")
cat("sites:", nrow(sites), " placed on the tree:", sum(!is.na(sites$linear_feature_id)), "\n")
for (i in which(is.na(sites$linear_feature_id))) {
  cat("not placed:", sites$prior_code[i], sites$station_number[i], "-", sites$reason[i], "\n")
}
