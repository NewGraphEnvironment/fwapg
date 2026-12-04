# Summer water and air temperature at the SSN sites (NewGraphEnvironment/fwapg#62).
#
#   Rscript ssn_data.R <sites csv> <out dir>
#
# <sites csv> is the file ssn_build.sh writes (data/sites.csv); the sites placed on
# the tree are used. Daily water temperature comes from wet (UNBC NHG's loggers,
# Zenodo 15053907, screened as wet_temp_daily() documents) and daily air
# temperature from cd (ERA5-Land, the cell holding each site, local days).
#
# The response is the mean July-August water temperature: for each site and year
# with at least 50 of the 62 days, the mean of the daily means, then the mean over
# those years. The covariate is cd's daily mean air temperature on exactly the same
# days, averaged the same way. Writes site_years.csv (one row per site and year
# kept) and site_data.csv (one row per site).

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2) stop("usage: Rscript ssn_data.R <sites csv> <out dir>")
min_days <- 50

sites <- read.csv(args[1], na.strings = "")
sites <- sites[!is.na(sites$linear_feature_id), ]

w <- wet::wet_temp_daily(sites$station_number, from = as.Date("2019-01-01"), to = as.Date("2024-12-31"), sources = "nhg")
w <- w[!is.na(w$t_mean_c) & format(w$date, "%m") %in% c("07", "08"), c("station_number", "date", "t_mean_c")]
w$year <- as.integer(format(w$date, "%Y"))

# cd returns the identifier as column `id`, whatever the input calls it
a <- cd::cd_extract_daily(sites, from = min(w$date), to = max(w$date), variables = "tmean", id = "station_number")
a <- data.frame(station_number = a$id, date = a$date, air_c = a$value, cell_moved = a$cell_moved)
if (any(a$cell_moved, na.rm = TRUE)) message("sites whose ERA5-Land cell had no data, moved to a neighbour: ", paste(unique(a$station_number[which(a$cell_moved)]), collapse = ", "))
a$cell_moved <- NULL
d <- merge(w, a, by = c("station_number", "date"), all.x = TRUE)
if (anyNA(d$air_c)) stop(sum(is.na(d$air_c)), " site-days have water temperature and no air temperature")

key <- paste(d$station_number, d$year)
sy <- data.frame(
  station_number = tapply(d$station_number, key, `[`, 1),
  year = tapply(d$year, key, `[`, 1),
  days = as.vector(table(key)[unique(sort(key))]),
  water_c = tapply(d$t_mean_c, key, mean),
  air_c = tapply(d$air_c, key, mean),
  row.names = NULL
)
sy <- sy[sy$days >= min_days, ]
sy <- sy[order(sy$station_number, sy$year), ]

s <- data.frame(
  station_number = names(tapply(sy$water_c, sy$station_number, mean)),
  years = as.vector(tapply(sy$year, sy$station_number, length)),
  first_year = as.vector(tapply(sy$year, sy$station_number, min)),
  last_year = as.vector(tapply(sy$year, sy$station_number, max)),
  water_c = as.vector(tapply(sy$water_c, sy$station_number, mean)),
  air_c = as.vector(tapply(sy$air_c, sy$station_number, mean))
)
s <- merge(sites[, c("station_number", "prior_code", "name")], s, by = "station_number", all.x = TRUE)
s <- s[order(s$prior_code), ]

dir.create(args[2], showWarnings = FALSE)
write.csv(sy, file.path(args[2], "site_years.csv"), row.names = FALSE)
write.csv(s, file.path(args[2], "site_data.csv"), row.names = FALSE)
cat("sites:", nrow(s), " with a summer of", min_days, "days or more:", sum(!is.na(s$water_c)), " site-years:", nrow(sy), "\n")
for (i in which(is.na(s$water_c))) cat("no summer kept:", s$prior_code[i], s$station_number[i], "\n")
