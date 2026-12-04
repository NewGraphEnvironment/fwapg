# Compare the tree's SSN object with the reference network (NewGraphEnvironment/fwapg#62).
#
#   Rscript ssn_compare.R <ssn path> <reference dir> <results dir>
#
# <ssn path> is the object ssn_build.sh builds (data/nechako.ssn), <reference dir>
# holds reference_rebuild.sh's outputs (reference/), and <results dir> holds
# ssn_data.R's site_data.csv and gets the comparison. Sites are matched by the
# reference's code (prior_code). Writes:
#
#   sites.csv     each site's place on the tree against the reference's indexed
#                 point, and the distance between them
#   pairs.csv     every pair of sites: flow connection and total hydrologic
#                 distance (H) on each network, the class of any difference, and
#                 the group of README.md's table the pair falls in
#   fits.csv      the reference model's covariance on each network, and SSN2's
#                 models on the tree: parameters, fixed effects, AIC, and LOOCV
#                 RMSE with the covariance refitted per site (loocv_rmse, ML rows
#                 only) and kept at the full fit (loocv_rmse_fixed, SSN2's way).
#                 AIC compares rows of one estmethod only: ML and REML
#                 likelihoods are not on one scale.
#
# The reference model (fish-passage-22b, ssn-air2stream.stan) gives every pair
# the covariance var_td * exp(-3 H / alpha_td), plus a nugget, and uses no
# weights. Here that covariance is fitted by maximum likelihood, with the same
# fixed effects (summer water temperature on summer air temperature), once on the
# reference's H and once on the tree's, and each site left out in turn is
# predicted by kriging from the rest. The SSN2 models, which the tree's
# additive function values make possible, are fitted by REML on the tree only.

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 3) stop("usage: Rscript ssn_compare.R <ssn path> <reference dir> <results dir>")
ssn_path <- args[1]
ref_dir <- args[2]
out <- args[3]

read_matrix <- function(f) {
  m <- read.csv(f, check.names = FALSE)
  r <- as.matrix(m[, -1])
  dimnames(r) <- list(m$site, m$site)
  r
}

# --- the tree --------------------------------------------------------------
ssn <- suppressMessages(SSN2::ssn_import(ssn_path))
obs <- ssn$obs
data <- read.csv(file.path(out, "site_data.csv"))
obs$prior_code <- as.character(obs$prior_code)
i <- match(obs$station_number, data$station_number)
if (anyNA(i)) stop("sites in the SSN object with no row in site_data.csv")
obs$water_c <- data$water_c[i]
obs$air_c <- data$air_c[i]
ssn$obs <- obs

dm <- SSN2::ssn_get_stream_distmat(ssn, name = "obs")
if (length(dm) != 1) stop("the tree's sites are on ", length(dm), " networks")
dm <- dm[[1]]
code <- obs$prior_code[match(as.integer(rownames(dm)), obs$pid)]
dimnames(dm) <- list(code, code)
tree_H <- dm + t(dm)
tree_fc <- pmin(dm, t(dm)) == 0

# --- the reference ---------------------------------------------------------
ref_H <- read_matrix(file.path(ref_dir, "total_hydrologic_distance.csv"))
ref_fc <- read_matrix(file.path(ref_dir, "flow_connected.csv")) == 1
ref_pts <- read.csv(file.path(ref_dir, "points.csv"))

sites <- sort(intersect(code, rownames(ref_H)))
only <- setdiff(union(code, rownames(ref_H)), sites)
if (length(only) > 0) message("sites on one network only, left out: ", paste(only, collapse = ", "))
tree_H <- tree_H[sites, sites]; tree_fc <- tree_fc[sites, sites]
ref_H <- ref_H[sites, sites]; ref_fc <- ref_fc[sites, sites]

# --- sites placed ----------------------------------------------------------
txy <- sf::st_coordinates(obs)[match(sites, obs$prior_code), , drop = FALSE]
rp <- ref_pts[match(sites, ref_pts$site), ]
site_tab <- data.frame(
  site = sites,
  station_number = obs$station_number[match(sites, obs$prior_code)],
  tree_linear_feature_id = obs$linear_feature_id[match(sites, obs$prior_code)],
  ref_linear_feature_id = rp$linear_feature_id,
  ref_blue_line_key = rp$blue_line_key,
  ref_measure = round(rp$downstream_route_measure, 1),
  same_segment = obs$linear_feature_id[match(sites, obs$prior_code)] == rp$linear_feature_id,
  apart_m = round(sqrt((txy[, 1] - rp$x_3005)^2 + (txy[, 2] - rp$y_3005)^2), 1)
)
write.csv(site_tab, file.path(out, "sites.csv"), row.names = FALSE)

# --- pairs -----------------------------------------------------------------
# class: a pair is put down to the sites when either site is on a different
# segment on the two networks (its placement, not the route, differs); otherwise
# to the network's flow connection, then to nothing when H agrees within 1% (route
# measures against geometry), else to the network's distance.
# group: the rows of README.md's table, by the sites a pair holds, in this order:
# SFL (placed on another river), a Chilako site with a site off the Chilako, a site
# above the reservoir with one below, every other pair.
moved <- setNames(!site_tab$same_segment, sites)
chilako <- c("CNE", "CTL", "OFL")
reservoir <- c("CNR", "LTL", "RSC", "WHC", "WTL")
ij <- which(upper.tri(tree_H), arr.ind = TRUE)
pairs <- data.frame(
  site_a = sites[ij[, 1]], site_b = sites[ij[, 2]],
  ref_flow_connected = ref_fc[ij], tree_flow_connected = tree_fc[ij],
  ref_H_m = round(ref_H[ij], 1), tree_H_m = round(tree_H[ij], 1)
)
pairs$diff_m <- pairs$tree_H_m - pairs$ref_H_m
pairs$class <- ifelse(moved[pairs$site_a] | moved[pairs$site_b], "sites",
  ifelse(pairs$ref_flow_connected != pairs$tree_flow_connected, "network: connection",
    ifelse(abs(pairs$diff_m) <= pmax(1, 0.01 * pairs$ref_H_m), "within 1%", "network: distance")))
one_of <- function(set) xor(pairs$site_a %in% set, pairs$site_b %in% set)
pairs$group <- ifelse(pairs$site_a == "SFL" | pairs$site_b == "SFL", "SFL",
  ifelse(one_of(chilako), "Chilako", ifelse(one_of(reservoir), "reservoir", "other")))
write.csv(pairs, file.path(out, "pairs.csv"), row.names = FALSE)

# --- the reference model's covariance, by maximum likelihood ---------------
y_all <- obs$water_c[match(sites, obs$prior_code)]
x_all <- obs$air_c[match(sites, obs$prior_code)]

h_fit <- function(H, y, x) {
  X <- cbind(1, x)
  n <- length(y)
  nll <- function(p) {
    S <- exp(2 * p[1]) * exp(-3 * H / exp(p[2])) + diag(exp(2 * p[3]), n)
    L <- tryCatch(chol(S), error = function(e) NULL)
    if (is.null(L)) return(1e10)
    Si <- chol2inv(L)
    b <- solve(t(X) %*% Si %*% X, t(X) %*% Si %*% y)
    r <- y - X %*% b
    sum(log(diag(L))) + 0.5 * drop(t(r) %*% Si %*% r) + 0.5 * n * log(2 * pi)
  }
  # starts: the residual variance of a plain fit split three ways between the two
  # terms, and the range at 0.05, 0.25 and 1 times the largest H; the best of nine
  v <- var(residuals(lm(y ~ x)))
  best <- NULL
  for (r0 in c(0.05, 0.25, 1) * max(H)) for (f in c(0.2, 0.5, 0.8)) {
    o <- optim(c(log(sqrt(v * f)), log(r0), log(sqrt(v * (1 - f)))), nll, control = list(maxit = 5000, reltol = 1e-12))
    if (is.null(best) || o$value < best$value) best <- o
  }
  p <- best$par
  S <- exp(2 * p[1]) * exp(-3 * H / exp(p[2])) + diag(exp(2 * p[3]), n)
  Si <- solve(S)
  b <- drop(solve(t(X) %*% Si %*% X, t(X) %*% Si %*% y))
  list(par = c(sigma_td = exp(p[1]), alpha_td_m = exp(p[2]), sigma_nug = exp(p[3])), beta = b,
       loglik = -best$value, aic = 2 * best$value + 2 * 5, S = S, convergence = best$convergence)
}

# refit = TRUE refits the covariance without each site; FALSE keeps the parameters
# fitted on every site, as SSN2's loocv() does, and re-estimates only the fixed
# effects by GLS on the rest
h_loocv <- function(H, y, x, refit = TRUE) {
  full <- if (!refit) h_fit(H, y, x)$par
  pred <- vapply(seq_along(y), function(k) {
    p <- if (refit) h_fit(H[-k, -k], y[-k], x[-k])$par else full
    S <- p[["sigma_td"]]^2 * exp(-3 * H[-k, -k] / p[["alpha_td_m"]]) + diag(p[["sigma_nug"]]^2, length(y) - 1)
    X <- cbind(1, x[-k])
    Si <- solve(S)
    b <- drop(solve(t(X) %*% Si %*% X, t(X) %*% Si %*% y[-k]))
    c_k <- p[["sigma_td"]]^2 * exp(-3 * H[k, -k] / p[["alpha_td_m"]])
    drop(b[1] + b[2] * x[k] + c_k %*% Si %*% (y[-k] - X %*% b))
  }, 0)
  sqrt(mean((y - pred)^2))
}

row_h <- function(network, H) {
  f <- h_fit(H, y_all, x_all)
  data.frame(network = network, model = "reference: exponential on H + nugget", estmethod = "ml",
    sigma_taildown = f$par[["sigma_td"]], range_taildown_m = f$par[["alpha_td_m"]],
    sigma_tailup = NA, range_tailup_m = NA, sigma_nugget = f$par[["sigma_nug"]],
    intercept = f$beta[1], air_c = f$beta[2], loglik = f$loglik, aic = f$aic,
    loocv_rmse = h_loocv(H, y_all, x_all), loocv_rmse_fixed = h_loocv(H, y_all, x_all, refit = FALSE),
    converged = f$convergence == 0, row.names = NULL)
}

fits <- rbind(row_h("reference", ref_H), row_h("tree", tree_H))

# --- SSN2 on the tree --------------------------------------------------------
row_ssn <- function(label, ...) {
  m <- SSN2::ssn_lm(water_c ~ air_c, ssn, ..., nugget_type = "nugget", estmethod = "reml")
  cp <- stats::coef(m, type = "ssn")
  b <- stats::coef(m)
  lo <- SSN2::loocv(m)
  # a component the model leaves out (class <part>_none) is NA, not its 0 or Inf
  get <- function(part, k) if (!inherits(cp[[part]], paste0(part, "_none")) && k %in% names(cp[[part]])) unname(cp[[part]][[k]]) else NA
  data.frame(network = "tree", model = label, estmethod = "reml",
    sigma_taildown = sqrt(get("taildown", "de")), range_taildown_m = get("taildown", "range"),
    sigma_tailup = sqrt(get("tailup", "de")), range_tailup_m = get("tailup", "range"),
    sigma_nugget = sqrt(get("nugget", "nugget")),
    intercept = unname(b[1]), air_c = unname(b[2]), loglik = as.numeric(logLik(m)), aic = AIC(m),
    loocv_rmse = NA, loocv_rmse_fixed = lo$RMSPE, converged = NA, row.names = NULL)
}
fits <- rbind(fits,
  row_ssn("SSN2: tail-down exponential + nugget", taildown_type = "exponential"),
  row_ssn("SSN2: tail-up exponential (afvArea) + nugget", tailup_type = "exponential", additive = "afvArea"),
  row_ssn("SSN2: tail-up + tail-down exponential + nugget", tailup_type = "exponential", taildown_type = "exponential", additive = "afvArea")
)
num <- vapply(fits, is.numeric, TRUE)
fits[num] <- lapply(fits[num], signif, 4)
write.csv(fits, file.path(out, "fits.csv"), row.names = FALSE)

cat("sites:", length(sites), " pairs:", nrow(pairs), "\n")
print(table(pairs$group, pairs$class))
cat("flow-connected pairs: reference", sum(pairs$ref_flow_connected), " tree", sum(pairs$tree_flow_connected), "\n")
print(fits[, c("network", "model", "aic", "loocv_rmse", "loocv_rmse_fixed")], row.names = FALSE)
