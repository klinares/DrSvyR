# coverage.R: does the 95% interval cover? Samples are drawn again and again from
# the public school population (survey's apipop), each is estimated with
# estimate_request() and apply_report_rules(), and the intervals that hold the
# population value are counted. No model.
#
#   Rscript --no-init-file tests/coverage.R           full run, writes tests/coverage.csv
#   Rscript --no-init-file tests/coverage.R --n 50    quick run, writes nothing
#
# This reports a finding, not a pass mark: the exit status does not depend on the
# coverage found. It fails only if the script's own checks fail.
#
# THE LIMITS. Two designs on one population. Nothing about nonresponse, and
# nothing about the coverage error of a frame.

source("tests/load.R")

SEED <- 20261223L
FULL_N <- 1000L
TIMED_N <- 100L
MINUTES_ALLOWED <- 25
BAND <- c(0.93, 0.97)
BELOW_LABEL <- paste("below the band: do not release this calculation on this kind of",
                     "design without a warning")

args <- commandArgs(trailingOnly = TRUE)
quick <- "--n" %in% args
n_asked <- if (quick) {
  suppressWarnings(as.integer(args[match("--n", args) + 1L]))
} else {
  FULL_N
}
if (is.na(n_asked) || n_asked < 1L) stop("--n needs a whole number of samples.", call. = FALSE)

# --- the population -----------------------------------------------------------

local({
  found <- new.env()
  utils::data("api", package = "survey", envir = found)
  assign("apipop", found$apipop, envir = globalenv())
})

population <- tibble::tibble(dnum = apipop$dnum, stype = apipop$stype,
                             api00 = apipop$api00, sch.wide = apipop$sch.wide)

elementary <- list(list(var = "stype", op = "==", value = "E"))
asked <- function(id, variable, stat, domain, label) {
  list(id = id, variable = variable, stat = stat,
       event = if (stat == "proportion") list(op = "==", value = "Yes"),
       domain = domain, by = character(0), label = label)
}
REQUESTS <- list(
  asked("mean_all", "api00", "mean", list(), "mean api00, all schools"),
  asked("mean_e", "api00", "mean", elementary, "mean api00, elementary"),
  asked("prop_all", "sch.wide", "proportion", list(), "share sch.wide Yes, all schools"),
  asked("prop_e", "sch.wide", "proportion", elementary, "share sch.wide Yes, elementary"))

# The outcome and the domain of a request, in base R.
base_y <- function(d, request) {
  if (request$stat == "mean") d[[request$variable]] else as.numeric(d[[request$variable]] == "Yes")
}
base_in <- function(d, request) {
  if (length(request$domain)) d$stype == "E" else rep(TRUE, nrow(d))
}
truth <- purrr::map_dbl(REQUESTS, function(r) mean(base_y(population, r)[base_in(population, r)]))
names(truth) <- purrr::map_chr(REQUESTS, "id")

ok("population mean of api00 is 664.71, directly from apipop",
   round(mean(apipop$api00), 2) == 664.71 && round(truth[["mean_all"]], 2) == 664.71)
ok("population share sch.wide Yes is 0.8269, directly from apipop",
   round(mean(apipop$sch.wide == "Yes"), 4) == 0.8269 && round(truth[["prop_all"]], 4) == 0.8269)

# --- the samples --------------------------------------------------------------

STRATUM_N <- c(E = 100L, M = 50L, H = 50L)
CLUSTER_N <- 15L

stratum_rows <- split(seq_len(nrow(population)), as.character(population$stype))[names(STRATUM_N)]
district_rows <- split(seq_len(nrow(population)), population$dnum)

# Each design has its own seed and draws its samples in order, so sample i is the
# same whatever the number of samples.
draw_samples <- function(n, seed, draw) {
  set.seed(seed, kind = "Mersenne-Twister", normal.kind = "Inversion",
           sample.kind = "Rejection")
  purrr::map(seq_len(n), function(i) draw())
}

draw_stratified <- function() {
  rows <- unlist(purrr::map2(stratum_rows, STRATUM_N, function(r, k) r[sample.int(length(r), k)]),
                 use.names = FALSE)
  d <- population[rows, ]
  sizes <- lengths(stratum_rows)[as.character(d$stype)]
  d$fpc <- unname(sizes)
  d$pw <- unname(sizes / STRATUM_N[as.character(d$stype)])
  d
}

draw_cluster <- function() {
  taken <- sample.int(length(district_rows), CLUSTER_N)
  d <- population[unlist(district_rows[taken], use.names = FALSE), ]
  d$fpc <- length(district_rows)
  d$pw <- length(district_rows) / CLUSTER_N
  d
}

# --- the declarations ---------------------------------------------------------

DECL_STRATIFIED <- decl_new(
  sampling = "probability", weight = "pw", weight_sums_to = "population",
  strata = "stype", fpc = "fpc", variance_method = "taylor_fpc")
DECL_CLUSTER <- decl_new(
  sampling = "probability", weight = "pw", weight_sums_to = "population",
  cluster = "dnum", fpc = "fpc", variance_method = "taylor_fpc",
  answers = list(all_taken = "yes"), evidence = list(all_taken = "user"))
# Wrong on purpose: the same cluster samples declared as a weight and nothing else.
DECL_NO_CLUSTERS <- decl_new(
  sampling = "probability", weight = "pw", weight_sums_to = "population",
  variance_method = "taylor_wr",
  answers = list(weight_only_reason = "simulation: the clusters are left out on purpose"))

DESIGN_STRATIFIED <- "stratified (100 E, 50 M, 50 H)"
DESIGN_CLUSTER <- "cluster (15 districts, all schools)"
DESIGN_WRONG <- "cluster sample, clusters left out (wrong)"

# --- one sample ---------------------------------------------------------------

estimate_one <- function(d, decl, design, sample_id) {
  purrr::list_rbind(purrr::map(REQUESTS, function(request) {
    raw <- estimate_request(d, decl, request)
    ruled <- apply_report_rules(raw)
    tibble::tibble(design = design, sample = sample_id, id = request$id,
                   estimate = raw$estimate, se = raw$se, ci_low = raw$ci_low,
                   ci_high = raw$ci_high, moe = raw$moe, status = ruled$status)
  }))
}

simulate <- function(ids, strat, clus) {
  purrr::list_rbind(purrr::map(ids, function(i) {
    dplyr::bind_rows(
      estimate_one(strat[[i]], DECL_STRATIFIED, DESIGN_STRATIFIED, i),
      estimate_one(clus[[i]], DECL_CLUSTER, DESIGN_CLUSTER, i),
      estimate_one(clus[[i]], DECL_NO_CLUSTERS, DESIGN_WRONG, i))
  }))
}

strat <- draw_samples(n_asked, SEED, draw_stratified)
clus <- draw_samples(n_asked, SEED + 1L, draw_cluster)

# A sample's estimate against a base-R weighted mean.
check_sample <- function(d, decl, what) {
  purrr::walk(REQUESTS, function(request) {
    inside <- base_in(d, request)
    by_hand <- stats::weighted.mean(base_y(d, request)[inside], d$pw[inside])
    ok(paste0("first ", what, " sample, ", request$label, ": equals the base-R weighted mean"),
       isTRUE(all.equal(estimate_request(d, decl, request)$estimate, by_hand,
                        tolerance = 1e-10)))
  })
}
check_sample(strat[[1]], DECL_STRATIFIED, "stratified")
check_sample(clus[[1]], DECL_CLUSTER, "cluster")

# --- the run, timed on its first hundred samples ------------------------------

first <- seq_len(min(TIMED_N, n_asked))
started <- Sys.time()
done <- simulate(first, strat, clus)
seconds <- as.numeric(difftime(Sys.time(), started, units = "secs"))
projected <- seconds / length(first) * n_asked / 60
cat(sprintf("Timed %d samples: %.0f s. Projected for %d samples: %.1f minutes.\n",
            length(first), seconds, n_asked, projected))

n_run <- n_asked
if (projected > MINUTES_ALLOWED) {
  n_run <- max(length(first),
               as.integer(floor(MINUTES_ALLOWED / (seconds / length(first) / 60) / 100) * 100))
  cat(sprintf(paste("That is over %d minutes: the number of samples is reduced to %d, and the",
                    "simulation error at 95%% coverage is %.1f points.\n"),
              MINUTES_ALLOWED, n_run, 100 * sqrt(0.95 * 0.05 / n_run)))
}
rest <- setdiff(seq_len(n_run), first)
results <- dplyr::bind_rows(done, if (length(rest)) simulate(rest, strat, clus))

# --- the summary --------------------------------------------------------------

share <- function(x) if (length(x)) mean(x) else NA_real_
mc_error <- function(x) {
  if (length(x)) sqrt(mean(x) * (1 - mean(x)) / length(x)) else NA_real_
}
band_label <- function(coverage) {
  if (is.na(coverage)) return("no interval in any sample")
  if (coverage < BAND[1]) return(BELOW_LABEL)
  if (coverage > BAND[2]) return("conservative")
  "within the band"
}

summarise_one <- function(design, request) {
  r <- results[results$design == design & results$id == request$id, ]
  value <- truth[[request$id]]
  has <- !is.na(r$ci_low) & !is.na(r$ci_high)
  hit <- r$ci_low[has] <= value & value <= r$ci_high[has]
  shown <- (r$status == "shown")[has]
  by_moe <- abs(r$estimate[has] - value) <= r$moe[has]
  tibble::tibble(
    design = design, estimate = request$label, population = value,
    n_samples = nrow(r), seed = SEED, n_interval = sum(has),
    coverage = share(hit), sim_error = mc_error(hit), band = band_label(share(hit)),
    mean_moe = share(r$moe[has]),
    held_rate = share(r$status == "held"), review_rate = share(r$status == "review"),
    n_shown = sum(shown), coverage_shown = share(hit[shown]),
    sim_error_shown = mc_error(hit[shown]),
    moe_coverage = if (request$stat == "proportion") share(by_moe) else NA_real_,
    mean_estimate = share(r$estimate[has]), sd_estimate = stats::sd(r$estimate[has]),
    mean_se = share(r$se[has]))
}

summary_table <- purrr::list_rbind(purrr::map(
  c(DESIGN_STRATIFIED, DESIGN_CLUSTER, DESIGN_WRONG),
  function(design) purrr::list_rbind(purrr::map(REQUESTS, function(request) {
    summarise_one(design, request)
  }))))

pct <- function(x) ifelse(is.na(x), "none", sprintf("%.1f%%", 100 * x))

cat(sprintf("\nCoverage of the 95%% interval: %d samples per design, seed %d, band %s to %s.\n",
            n_run, SEED, pct(BAND[1]), pct(BAND[2])))
sizes <- purrr::map_int(clus[seq_len(n_run)], nrow)
cat(sprintf("Schools in a cluster sample: smallest %d, median %.0f, largest %d.\n",
            min(sizes), stats::median(sizes), max(sizes)))
purrr::walk(seq_len(nrow(summary_table)), function(i) {
  s <- summary_table[i, ]
  mean_row <- is.na(s$moe_coverage)
  number <- function(x) if (mean_row) sprintf("%.2f", x) else sprintf("%.4f", x)
  cat("\n", s$design, " | ", s$estimate, " (population ", number(s$population), ")\n", sep = "")
  cat(sprintf("  coverage %s (simulation error %.1f points): %s\n",
              pct(s$coverage), 100 * s$sim_error, s$band))
  cat(sprintf("  mean margin of error %s; held back %s; sent to review %s\n",
              number(s$mean_moe), pct(s$held_rate), pct(s$review_rate)))
  cat(sprintf("  coverage among the %d shown estimates %s (simulation error %s points)\n",
              s$n_shown, pct(s$coverage_shown),
              if (s$n_shown) sprintf("%.1f", 100 * s$sim_error_shown) else "none"))
  if (!mean_row) cat(sprintf("  estimate +/- margin holds the value %s\n", pct(s$moe_coverage)))
  cat(sprintf("  average estimate %s; its spread over samples %s; average standard error %s\n",
              number(s$mean_estimate), number(s$sd_estimate), number(s$mean_se)))
  if (s$n_interval < s$n_samples) {
    cat(sprintf("  no interval in %d samples, which are not in the coverage\n",
                s$n_samples - s$n_interval))
  }
})

cat("\nLimit: two designs on one population; nothing about nonresponse or coverage error",
    "of a frame.\n")

if (quick) {
  cat("Quick run (--n): tests/coverage.csv was not written.\n")
} else {
  utils::write.csv(summary_table, "tests/coverage.csv", row.names = FALSE)
  cat("Written: tests/coverage.csv\n")
}
cat("All checks passed.\n")
