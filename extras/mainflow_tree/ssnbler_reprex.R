# SSNbler 1.1.2: topology check vs coordinate magnitude, serial vs parallel
# (pet221/SSNbler#8). No database: synthetic lines (A, B) and two FWA lines (C):
#
#   Rscript ssnbler_reprex.R
#
# A: pdist::pdist() computes in single precision, so at BC Albers coordinates it
# returns 0 for points a few cm apart, and a 3 cm line reads as an unsnapped node
# and a divergence. B: on the parallel path the unsnapped flags are chunk-local row
# numbers, applied to the whole node list, so they land on the wrong nodes. The
# NewGraphEnvironment/SSNbler fork (README.md) fixes all three: every check is clean.
#
# C, fixed on the fork at 1c49549, not at 37ca338 (found by the sweep, NewGraphEnvironment/fwapg#19):
# lines_to_lsn takes node coordinates from st_line_sample(sample = c(0, 1)), which
# interpolates along the line, so on a line with many vertices the sampled end can
# differ in the last bits from the vertex it stands for. The same node sampled from
# its two lines then differs: the exact test of edge intersections against those
# points matches one end only and reports a "Dangling Node", and rounding to the
# snap tolerance's decimals can split a node lying on a half cent into two, an
# "Unsnapped Node". C is two lines of a plain chain from the Freshwater Atlas
# (linear_feature_id 700581831 and 700582127, watershed group CARR, as SSNbler
# reads them: reversed into the direction of flow), whose shared end is bitwise
# identical in the data: errors "Dangling Node" on 1.1.2 and on the fork at 37ca338,
# none at 1c49549. Whether C errors turns on how the platform interpolates: measured
# with sf 1.1.2 and GEOS 3.13.0 on macOS arm64 only.
library(sf)

# A straight chain of n lines, 10 m each, digitized downstream (east), with line k
# replaced by a 3 cm line. Every end meets the next start exactly: no topology errors.
chain <- function(n, k, x0, y0) {
  xs <- x0 + c(seq(0, by = 10, length.out = k), 10 * (k - 1) + 0.03 + seq(0, by = 10, length.out = n - k + 1))
  l <- lapply(seq_len(n), function(i) st_linestring(cbind(xs[i + 0:1], y0)))
  st_sf(id = seq_len(n), geometry = st_sfc(l, crs = 3005))
}
check <- function(lines, parallel, label) {
  d <- file.path(tempdir(), paste0("lsn_", gsub("[^A-Za-z0-9]+", "_", label)))
  SSNbler::lines_to_lsn(lines, lsn_path = d, check_topology = TRUE, snap_tolerance = 0.001,
    topo_tolerance = 1, overwrite = TRUE, use_parallel = parallel, no_cores = 2, verbose = FALSE)
  f <- file.path(d, "node_errors.gpkg")
  e <- if (file.exists(f)) st_read(f, quiet = TRUE) else NULL
  cat(sprintf("%-34s errors: %s\n", label,
    if (is.null(e)) "none" else paste(sprintf("%s at x=%.3f", e$error, st_coordinates(e)[, 1] - min(st_coordinates(lines)[, 1])), collapse = "; ")))
}

# A. Precision: 3 lines, the middle one 3 cm long
check(chain(3, 2, 0, 0),             FALSE, "A: 3 lines near the origin")
check(chain(3, 2, 878000, 1261000),  FALSE, "A: 3 lines at BC Albers coords")
# pdist is no longer an SSNbler dependency once fixed, so it may not be installed
if (requireNamespace("pdist", quietly = TRUE)) {
  cat("   pdist of two points 3 cm apart at BC Albers coords:",
      as.matrix(pdist::pdist(matrix(c(878000, 1261000), 1), matrix(c(878000.03, 1261000), 1))), "\n")
}

# B. Chunks: 700 lines (701 nodes, split into two chunks), the 3 cm line at 650 (chunk 2)
big <- chain(700, 650, 878000, 1261000)
check(big, FALSE, "B: 700 lines, serial")
check(big, TRUE,  "B: 700 lines, parallel")

# C. Interpolated node coordinates: a plain chain of two real lines, the second
# one's 49 vertices sampled at its end
carr <- st_sf(linear_feature_id = c(700581831, 700582127), geometry = st_as_sfc(c(
  "LINESTRING (1342114.9210000001 917505.71199999936, 1342387.6500000004 917850.3629999999)",
  "LINESTRING (1341756.8239999991 917146.28500000015, 1341768.4179999996 917156.68500000052, 1341776.1400000006 917163.13900000043, 1341783.9130000006 917168.48200000077, 1341789.7200000007 917172.72699999996, 1341796.4759999998 917177.04099999927, 1341806.0529999994 917187.45299999975, 1341815.5610000007 917196.90499999933, 1341826.8010000009 917214.44800000079, 1341832.5360000003 917221.71499999985, 1341838.2540000007 917226.90899999999, 1341845.8139999993 917237.33500000089, 1341854.284 917247.66699999943, 1341862.9330000002 917256.10099999979, 1341875.3350000009 917268.63099999912, 1341886.0899999999 917276.10199999996, 1341893.7219999991 917283.50599999912, 1341902.4600000009 917290.99100000039, 1341911.0030000005 917298.30199999921, 1341922.6349999998 917308.86400000006, 1341929.3010000009 917314.12700000033, 1341937.1420000009 917320.43099999987, 1341945.7909999993 917328.86500000022, 1341952.4749999996 917336.19999999925, 1341959.9279999994 917345.50300000049, 1341964.6459999997 917351.74000000022, 1341970.3289999999 917360.11900000088, 1341979.9570000004 917369.41999999993, 1341984.6750000007 917375.65699999966, 1341993.2339999992 917385.04099999927, 1341999.8660000004 917393.4879999999, 1342004.6349999998 917398.6129999999, 1342012.2670000009 917406.01700000092, 1342018.9499999993 917413.35300000012, 1342027.5610000007 917421.625, 1342035.2100000009 917431.10199999996, 1342039.9790000003 917436.22699999996, 1342044.6970000006 917442.46399999969, 1342049.5559999999 917446.64100000076, 1342057.3279999997 917451.98399999924, 1342064.9810000006 917457.47800000012, 1342071.716 917463.70299999975, 1342076.6640000008 917466.9299999997, 1342080.3640000001 917472.1370000001, 1342086.0820000004 917477.33100000024, 1342091.8169999998 917484.5979999993, 1342099.5170000009 917492.96399999969, 1342103.2180000003 917498.17100000009, 1342114.9210000001 917505.71199999936)"), crs = 3005))
ends <- st_coordinates(st_cast(st_line_sample(carr, sample = c(0, 1)), "POINT"))
cat("   the shared end sampled from each line, y:", sprintf("%.11f", ends[c(1, 4), 2]), "\n")
check(carr, FALSE, "C: 2 lines of a chain (CARR)")
