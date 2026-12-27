# engine_check.R: does the engine recover what is known to be true?
# Run from inside svymeasurement/:
#   Rscript --no-init-file tests/engine_check.R
# Simulated populations with known loadings for all four structures, two sample
#   designs, and the demonstration survey. semTools is used here only, as an
#   independent calculation of the reliabilities.
# Takes 10 to 12 minutes. Most of it is the fits with group indicators.

suppressPackageStartupMessages({
  library(shiny); library(bslib); library(survey); library(haven)
  library(ggplot2); library(purrr); library(stringr); library(tibble)
  library(tidyr); library(dplyr)
})
source("R/data.R")
source("R/engine.R")

began <- Sys.time()
section <- function(txt) cat(sprintf("\n[%4.0f s] %s\n",
  as.numeric(difftime(Sys.time(), began, units = "secs")), txt))
took <- function(expr) as.numeric(system.time(expr)["elapsed"])
stops <- function(expr) inherits(try(expr, silent = TRUE), "try-error")


# ---- Simulated surveys --------------------------------------------------

# L is items by factors, standardised; Phi the factor correlations. Every
#   variable behind an item is standard normal in the population, whatever the
#   clustering, so L is the truth for the marginal model being estimated.
# Clustered: PSUs share part of every factor and of every item's own part. The
#   sample over-represents people high on the first factor 2 to 1, and the
#   weight undoes it, so an unweighted analysis has the wrong distribution.
# shift adds group differences: mean of each factor by group, scaled so the
#   factor still has total variance one.
draw_survey <- function(L, Phi, seed, clustered = TRUE, n_psu = 48, m = 50,
                        icc = 0.2, cats = 5, shift = NULL, continuous = FALSE) {
  set.seed(seed)
  k = ncol(L); p = nrow(L)
  if (!clustered) icc = 0
  N = n_psu * m
  psu = rep(seq_len(n_psu), each = m)
  mix = function(q) sqrt(icc) * matrix(rnorm(n_psu * q), n_psu)[psu, , drop = FALSE] +
    sqrt(1 - icc) * matrix(rnorm(N * q), N)
  eta = mix(k) %*% chol(Phi)
  grp = NULL
  if (!is.null(shift)) {
    grp = sample(seq_len(nrow(shift)), N, TRUE)
    # shift has equal-weighted mean zero, so between-group variance is its
    #   mean square.
    eta = sweep(eta, 2, sqrt(1 - colMeans(shift^2)), "*") + shift[grp, ]
  }
  h2 = diag(L %*% Phi %*% t(L))
  y = eta %*% t(L) + sweep(mix(p), 2, sqrt(1 - h2), "*")
  pr = ifelse(eta[, 1] > 0, 0.8, 0.4)
  take = runif(N) < pr
  cut_at = if (cats == 7) c(-1.6, -1, -0.4, 0.3, 0.9, 1.5) else c(-1.3, -0.5, 0.4, 1.2)
  X = if (continuous) y else apply(y, 2, function(v) findInterval(v, cut_at) + 1)
  colnames(X) = rownames(L)
  as_tibble(X[take, ]) |>
    mutate(id = which(take), wt = (1 / pr)[take],
           strata = (psu[take] - 1) %/% (n_psu / 4) + 1, psu = psu[take],
           group = if (is.null(grp)) NA else paste0("G", grp)[take])
}

design_of <- function(d, clustered = TRUE) {
  frame = build_design_frame(
    d[c("id", "strata", "psu", "wt")],
    c(id = "id", strata = "strata", psu = "psu", weight = "wt"),
    if (clustered) "documented" else "groups")
  build_rep_design(frame, list(strata = "strata", psu = "psu", weight = "wt"))$rep_des
}

it <- function(n) paste0("x", seq_len(n))
block <- function(...) {
  b = list(...)
  p = sum(lengths(b))
  at = split(seq_len(p), rep(seq_along(b), lengths(b)))
  L = matrix(0, p, length(b), dimnames = list(it(p), paste0("f", seq_along(b))))
  L[cbind(seq_len(p), rep(seq_along(b), lengths(b)))] = unlist(b)
  list(L = L, factors = map(set_names(at, colnames(L)), function(i) it(p)[i]))
}

s1 <- block(c(.8, .7, .6, .75, .5, .65))
s2 <- block(c(.8, .7, .6, .75), c(.7, .8, .55, .65))
s3 <- block(c(.8, .7, .6), c(.75, .7, .65), c(.8, .65, .7), c(.7, .75, .6))
gam <- c(.8, .7, .6, .75)
Phi3 <- tcrossprod(gam) + diag(1 - gam^2)
s4 <- block(c(.5, .3, .6, .4), c(.6, .5, .3, .4), c(.35, .6, .5, .45))
gen4 <- c(.6, .7, .5, .65, .55, .4, .7, .6, .7, .5, .6, .45)
L4 <- cbind(g = gen4, s4$L)

cases <- list(
  one = list(L = s1$L, Phi = diag(1), cats = 5,
             spec = list(type = "one", factors = s1$factors),
             truth = set_names(s1$L[, 1], paste0("load:f1=~", rownames(s1$L)))),
  correlated = list(L = s2$L, Phi = matrix(c(1, .5, .5, 1), 2), cats = 7,
             spec = list(type = "correlated", factors = s2$factors),
             truth = c(set_names(rowSums(s2$L), paste0("load:f", rep(1:2, each = 4),
                                                       "=~", rownames(s2$L))),
                       "cor:f1~~f2" = .5)),
  second_order = list(L = s3$L, Phi = Phi3, cats = 5,
             spec = list(type = "second_order", factors = s3$factors, general = "g"),
             truth = c(set_names(rowSums(s3$L), paste0("load:f", rep(1:4, each = 3),
                                                       "=~", rownames(s3$L))),
                       set_names(gam, paste0("load:g=~f", 1:4)))),
  bifactor = list(L = L4, Phi = diag(4), cats = 7,
             spec = list(type = "bifactor", factors = s4$factors, general = "g"),
             truth = c(set_names(gen4, paste0("load:g=~", rownames(L4))),
                       set_names(rowSums(s4$L), paste0("load:f", rep(1:3, each = 4),
                                                       "=~", rownames(L4))))))


# ---- 0. Specification ---------------------------------------------------

section("Specification: what is refused and what is noted")
bad <- function(spec, items) length(check_spec(spec, items)) > 0
sp2 <- cases$correlated$spec
stopifnot(
  "the four good specifications pass" = all(map_lgl(cases, function(k)
    !length(check_spec(k$spec, rownames(k$L))))),
  "an unassigned item is refused" = bad(sp2, it(9)),
  "an unknown item is refused" = bad(sp2, it(7)),
  "a bifactor may leave an item on the general factor" =
    !bad(cases$bifactor$spec, it(13)),
  "an item name as a factor name is refused" =
    bad(list(type = "one", factors = list(x1 = it(6))), it(6)),
  "two-factor second-order is refused" =
    bad(list(type = "second_order", factors = s2$factors, general = "g"), it(8)),
  "free lavaan syntax is refused" =
    bad(c(sp2, list(free = "x1 ~ x2")), it(8)) &&
    bad(c(sp2, list(free = "f1 ~~ 0*f2")), it(8)) &&
    bad(c(sp2, list(free = "x1 ~~ x2\nx3 ~~ x4")), it(8)),
  "a freed pair and a cross-loading are accepted" =
    !bad(c(sp2, list(free = c("x1 ~~ x2", "f2 =~ x3"))), it(8)),
  "the same pair twice is refused" =
    bad(c(sp2, list(free = c("x1 ~~ x2", "x2 ~~ x1"))), it(8)),
  "a missing or odd type is refused, not an error" =
    bad(list(), it(8)) && bad(list(type = "efa", factors = s2$factors), it(8)),
  "more parameters than correlations is refused" =
    bad(list(type = "one", factors = list(f = it(3)), free = "x1 ~~ x2"), it(3)),
  "a two-item specific factor is tied and noted" =
    str_detect(cfa_syntax(list(type = "bifactor", general = "g", factors =
      list(a = it(2), b = c("x3", "x4", "x5"))), it(5)), "eq_a\\*x1 \\+ eq_a\\*x2") &&
    any(str_detect(spec_notes(list(type = "bifactor", general = "g", factors =
      list(a = it(2), b = c("x3", "x4", "x5"))), it(5)), "held equal")),
  "bifactor patterns no data can settle are refused, with what would fix them" = {
    bi = function(..., free = NULL) c(list(type = "bifactor", general = "g", factors = list(...)),
                                      if (length(free)) list(free = free))
    x = function(...) paste0("x", c(...))
    refused = list(
      check_spec(bi(a = x(1:3), b = x(4:6)), it(6)), check_spec(bi(a = x(1:2), b = x(3:5)), it(5)),
      check_spec(bi(a = x(1:2), b = x(3:4)), it(4)),
      check_spec(bi(a = x(1:3), b = x(4:7), c = x(8:11), free = "x1 ~~ x2"), it(11)))
    all(lengths(refused) == 1) && str_detect(refused[[1]], "third specific factor.*four items.*general factor alone") &&
      str_detect(refused[[4]], "Take a residual correlation out") &&
      !bad(bi(a = x(1:4), b = x(5:8)), it(8)) && !bad(bi(a = x(1:3), b = x(4:6)), it(7)) &&
      !bad(bi(a = x(1:3), b = x(4:7)), it(7)) && !bad(bi(a = x(1:2), b = x(3:4), c = x(5:6)), it(6)) &&
      !bad(bi(a = x(1:4), b = x(5:8), free = "x1 ~~ x2"), it(8))
  },
  "three first-order factors get a note" = any(str_detect(spec_notes(
    list(type = "second_order", general = "g", factors = s3$factors[1:3]), it(9)),
    "exactly three")))


# ---- 1. Recovery, all four structures, two designs ----------------------

run_case <- function(k, clustered, seed) {
  d = draw_survey(k$L, k$Phi, seed, clustered, cats = k$cats)
  rep_des = design_of(d, clustered)
  its = rownames(k$L)
  col = collapse_sparse(d, its, d$psu, d$strata)
  m = fit_cfa(col$dat, d$wt, k$spec, its)
  secs = took(se <- measurement_se(m, col$dat, rep_des, rep(TRUE, nrow(d))))
  q = se$quantities[match(names(k$truth), se$quantities$name), ]
  list(d = col$dat, m = m, se = se, q = q, rep_des = rep_des,
       err = q$estimate - k$truth, z = (q$estimate - k$truth) / q$se,
       deff = median((q$se / q$se_model)^2, na.rm = TRUE), secs = secs)
}

section("Recovery of known loadings and correlations")
grid <- expand_grid(type = names(cases), clustered = c(TRUE, FALSE)) |>
  mutate(seed = 100 + row_number())
fits <- pmap(grid, function(type, clustered, seed) run_case(cases[[type]], clustered, seed))
recovery <- grid |>
  mutate(n = map_int(fits, function(f) nrow(f$d)),
         reps = map_int(fits, function(f) f$se$replicates),
         df = map_int(fits, function(f) f$se$degf),
         max_err = map_dbl(fits, function(f) max(abs(f$err))),
         mean_abs_z = map_dbl(fits, function(f) mean(abs(f$z))),
         max_abs_z = map_dbl(fits, function(f) max(abs(f$z))),
         deff = map_dbl(fits, "deff"),
         failed = map_int(fits, function(f) f$se$failed),
         inadm = map_int(fits, function(f) f$se$inadmissible),
         secs = map_dbl(fits, "secs"))
print(as.data.frame(mutate(recovery, across(where(is.double), function(x) round(x, 3)))))
stopifnot(
  "every loading and correlation is within 0.13 of the truth" =
    all(recovery$max_err < 0.13),
  "errors are the size the intervals say" =
    all(recovery$mean_abs_z < 1.5) && all(recovery$max_abs_z < 4.5),
  "all full-sample solutions are admissible" =
    all(map_lgl(fits, function(f) cfa_admissible(f$m)$ok)),
  "the weight-only design has 50 random groups" =
    all(recovery$reps[!recovery$clustered] == 50 & recovery$df[!recovery$clustered] == 49),
  "clustering makes the design-based error exceed lavaan's, every structure" =
    all(recovery$deff[recovery$clustered] > 1.1),
  "intervals contain their estimates and stay in range" =
    all(map_lgl(fits, function(f) with(filter(f$se$quantities, !is.na(se)),
      all(lo <= estimate & estimate <= hi) &&
      all(hi[kind == "loading"] <= 1 & lo[kind == "loading"] >= -1)))))

section("Models the answers cannot settle")
bi_case <- function(general, ...) {
  b = block(...)
  list(L = cbind(g = general, b$L), spec = list(type = "bifactor", general = "g", factors = b$factors))
}
bi_draw <- function(k, seed, ..., scale_up = NULL) {
  d = draw_survey(k$L, diag(ncol(k$L)), seed, ...)
  its = rownames(k$L)
  if (all(unlist(d[its]) %% 1 == 0)) d[its] = collapse_sparse(d, its, d$psu, d$strata)$dat[its]
  d
}
gen8 <- c(.6, .7, .5, .65, .55, .6, .7, .6)
six <- bi_case(gen8[1:6], c(.5, .4, .6), c(.4, .6, .5))
eight <- bi_case(gen8, c(.5, .3, .6, .4), c(.6, .5, .3, .4))
eleven <- bi_case(c(gen8, .6, .6, .5), c(.5, .4, .6), c(.4, .6, .5, .4), c(.5, .4, .4, .5))
d6 <- bi_draw(six, 11, n_psu = 60, m = 60)
d8 <- bi_draw(eight, 7, n_psu = 60, m = 60)
d11 <- bi_draw(eleven, 23, n_psu = 60, m = 60)
# check_spec() refuses these by name, so lavaan is asked directly.
raw_ratio <- function(d, spec, its) identification_ratio(suppressWarnings(lavaan::cfa(
  cfa_syntax(spec, its), as.data.frame(d), ordered = its, estimator = "WLSMV",
  sampling.weights = "wt", std.lv = TRUE, orthogonal = TRUE)))
bi_of <- function(...) list(type = "bifactor", general = "g", factors = list(...))
unsettled <- c(
  `3 + 3` = raw_ratio(d6, six$spec, it(6)),
  `2 + 3` = raw_ratio(d6, bi_of(a = it(2), b = c("x4", "x5", "x6")), c(it(2), "x4", "x5", "x6")),
  `2 + 2` = raw_ratio(d6, bi_of(a = it(2), b = c("x4", "x5")), c(it(2), "x4", "x5")),
  `3 with a pair` = raw_ratio(d11, c(eleven$spec, list(free = "x1 ~~ x2")), it(11)))
m_44 <- fit_cfa(d8, d8$wt, eight$spec, it(8))
m_331 <- fit_cfa(d8, d8$wt, bi_of(a = it(3), b = c("x5", "x6", "x7")), c(it(3), "x5", "x6", "x7", "x4"))
settled <- c(`4 + 4` = identification_ratio(m_44$fit), `3 + 3 + 1` = identification_ratio(m_331$fit),
             set_names(map_dbl(fits, function(f) identification_ratio(f$m$fit)),
                       paste(grid$type, if_else(grid$clustered, "clustered", "weights only"))))
print(signif(c(unsettled, settled), 2))
# Identified on paper, not on these answers: specific factors with nothing in
#   them, and specific loadings in proportion to the general ones.
empty <- bi_case(gen8, rep(0, 4), rep(0, 4))
propor <- bi_case(gen8, .7 * gen8[1:4], .7 * gen8[5:8])
d_empty <- bi_draw(empty, 1, n_psu = 60, m = 60)
d_prop <- bi_draw(propor, 6, n_psu = 60, m = 60)
m_empty <- fit_cfa(d_empty, d_empty$wt, empty$spec, it(8))
m_prop <- fit_cfa(d_prop, d_prop$wt, propor$spec, it(8))
sib_empty <- compare_structures(d_empty, d_empty$wt, list(type = "correlated", factors = empty$spec$factors), it(8))
sib_six <- compare_structures(d6, d6$wt, list(type = "correlated", factors = six$spec$factors), it(6))
print(as.data.frame(select(sib_empty, type, fitted, admissible, identified, cfi)))
print(signif(c(empty = identification_ratio(m_empty$fit), proportional = identification_ratio(m_prop$fit)), 2))
stopifnot(
  "the patterns with no unique solution have a singular Jacobian" = all(unsettled < 1e-10),
  "every model with one is far from it, the four structures included" =
    all(settled > 5 * CFA_IDENT_TOL) && isTRUE(m_44$identified) && isTRUE(m_331$identified) &&
    all(map_lgl(fits, function(f) isTRUE(f$m$identified))),
  "a bifactor on one-factor answers is warned about, in plain words, and not refused for it" = isTRUE(m_empty$identified) &&
    (isTRUE(m_empty$weak) || isTRUE(m_empty$rival)) && length(cfa_admissible(m_empty)$cautions) > 0 &&
    !any(str_detect(cfa_admissible(m_empty)$problems, "cannot settle")),
  "a second solution that fits as well is found from another start, and is a warning" =
    isTRUE(m_prop$identified) && isTRUE(m_prop$rival) && identification_ratio(m_prop$fit) > CFA_IDENT_TOL &&
    any(str_detect(cfa_admissible(m_prop)$cautions, "^Started from other values")) &&
    !any(str_detect(cfa_admissible(m_prop)$problems, "cannot settle")),
  "a sibling that is only weakly settled is shown with its fit and the warning" =
    with(filter(sib_empty, type == "bifactor"), isTRUE(identified) && str_detect(note, "only weakly|Started from other values")),
  "a bifactor model below the hard line is still refused" = local({
    ratio = identification_ratio
    identification_ratio <<- function(fit) CFA_IDENT_HARD / 10
    m = check_identified(m_44)
    identification_ratio <<- ratio
    isFALSE(m$identified) && str_detect(cfa_admissible(m)$problems[1], "^The data cannot settle this model")
  }),
  "a sibling refused by name says why" =
    with(filter(sib_six, type == "bifactor"), !fitted && str_detect(note, "No data can settle")))

section("Two items on a specific factor, running the same way and opposite ways")
pair_of <- function(second, seed, continuous = FALSE) {
  k = bi_case(gen8, c(.5, second), c(.4, .5, .4), c(.5, .4, .5))
  d = bi_draw(k, seed, continuous = continuous, n_psu = 60, m = 80)
  m = fit_cfa(d, d$wt, k$spec, it(8), !continuous)
  list(d = d, k = k, m = m, th = cfa_theta(m))
}
together <- pair_of(.5, 41)
opposite <- pair_of(-.5, 22)
se_opp <- measurement_se(opposite$m, opposite$d, design_of(opposite$d), rep(TRUE, nrow(opposite$d)))
opp_groups <- fit_cfa(mutate(opposite$d, wlvl_2 = as.numeric(psu %% 2)), opposite$d$wt, opposite$k$spec, it(8),
                      light = TRUE, extra = "g + f1 + f2 + f3 ~ wlvl_2", covars = "wlvl_2", fixed = opposite$m$fixed)
two_loads <- c("load:f1=~x1", "load:f1=~x2")
print(round(rbind(together = together$th[two_loads], opposite = opposite$th[two_loads]), 3))
q_opp <- filter(se_opp$quantities, name %in% two_loads)
stopifnot(
  "same-running items get equal loadings near the truth" =
    abs(diff(together$th[two_loads])) < 1e-6 && abs(together$th[[two_loads[1]]] - .5) < .1,
  "opposite-running items get a and -a near the truth" =
    abs(sum(opposite$th[two_loads])) < 1e-6 && abs(opposite$th[[two_loads[1]]] - .5) < .1,
  "nothing is left over between them" = abs(opposite$th["resid:x1~~x2"]) < 1e-3,
  "the sign holds in every replicate, and the intervals leave zero out" =
    se_opp$failed == 0 && se_opp$n_wild == 0 && all(sign(q_opp$lo) == sign(q_opp$hi)),
  "and with groups in the model" = prod(sign(read_solution(opp_groups)$L[1:2, "f1"])) == -1)

section("Units do not matter for continuous items")
cont2 <- pair_of(.5, 41, continuous = TRUE)
d_units <- mutate(cont2$d, x2 = 10 * x2 + 3)
m_units <- fit_cfa(d_units, d_units$wt, cont2$k$spec, it(8), FALSE)
moved <- abs(cfa_theta(m_units) - cont2$th)
rel_nm <- str_detect(names(moved), "^rel:")
stopifnot(
  "one item in other units gives the same solution" = max(moved[!rel_nm]) < 1e-5 && cfa_admissible(m_units)$ok,
  "the reliability of a sum is of the sum in those units" = {
    # Straight from the solution: item standard deviations as in the file.
    s = read_solution(m_units)
    v = map_dbl(d_units[it(8)], function(x) sqrt(cov.wt(cbind(x), d_units$wt, method = "ML")$cov[1]))
    C = s$L %*% t(s$L); all_v = C; diag(all_v) = 1
    abs(sum(C * tcrossprod(v)) / sum((all_v + s$Theta - diag(diag(s$Theta))) * tcrossprod(v)) -
          cfa_theta(m_units)["rel:omega:total"]) < 1e-3
  })

section("A zero weight is an absent row")
f0 <- fits[[3]]
w0 <- replace(f0$d$wt, f0$d$psu == 1, 0)
mz <- fit_cfa(f0$d, w0, f0$m$spec, f0$m$items)
ma <- fit_cfa(f0$d[w0 > 0, ], w0[w0 > 0], f0$m$spec, f0$m$items)
mw <- fit_cfa(f0$d, w0, f0$m$spec, f0$m$items, start = f0$m, light = TRUE)
raw0 <- suppressWarnings(lavaan::cfa(cfa_syntax(f0$m$spec), as.data.frame(mutate(f0$d, w0 = w0)),
  ordered = f0$m$items, estimator = "WLSMV", sampling.weights = "w0", std.lv = TRUE))
stopifnot(
  "zero-weight rows change nothing" = isTRUE(all.equal(cfa_theta(mz), cfa_theta(ma))),
  "lavaan itself agrees, given the zeros" =
    max(abs(lavaan::coef(raw0) - lavaan::coef(ma$fit))) < 1e-4,
  "a warm start without tests reaches the same solution" =
    max(abs(cfa_theta(mw) - cfa_theta(ma))) < 1e-4,
  "srmr is lavaan's" = abs(cfa_theta(ma)["fit:srmr"] -
    lavaan::fitMeasures(ma$fit, "srmr")) < 1e-6)

good <- orient_solution(read_solution(f0$m), f0$m$ref)
flawed <- function(change, m = f0$m, sol = good) !cfa_admissible(m, change(sol))$ok
so_m <- fits[[5]]$m
stopifnot(
  "a good solution is admissible" = cfa_admissible(f0$m, good)$ok,
  "each kind of impossible solution is named" =
    flawed(function(s) { s$L[1, 1] = 1.02; s }) &&
    flawed(function(s) { s$Theta[1, 1] = -0.01; s }) &&
    flawed(function(s) { s$Phi[1, 2] = s$Phi[2, 1] = 1.01; s }) &&
    flawed(function(s) { s$gamma[1] = 0.9999; s }, so_m,
           orient_solution(read_solution(so_m), so_m$ref)))

section("Repeated samples: coverage of the replicate intervals")
small <- block(c(.75, .65, .7), c(.7, .6, .8))
small_spec <- list(type = "correlated", factors = small$factors)
small_truth <- c(rowSums(small$L), .5)
reps_n <- 30
many <- map(seq_len(reps_n), function(s) {
  d = draw_survey(small$L, matrix(c(1, .5, .5, 1), 2), 5000 + s, TRUE,
                  n_psu = 40, m = 30, icc = 0.25)
  col = collapse_sparse(d, it(6), d$psu, d$strata)
  m = fit_cfa(col$dat, d$wt, small_spec, it(6))
  measurement_se(m, col$dat, design_of(d), rep(TRUE, nrow(d)))$quantities |>
    filter(kind %in% c("loading", "factor_correlation")) |>
    mutate(truth = unname(small_truth), covered = lo <= truth & truth <= hi,
           naive = abs(estimate - truth) <= 1.96 * se_model)
}) |> list_rbind()
cover <- many |> group_by(name) |>
  summarise(bias = mean(estimate - truth), sd = sd(estimate), se = sqrt(mean(se^2)),
            se_model = sqrt(mean(se_model^2)))
cat(sprintf("%d samples, %d intervals: %.3f covered (lavaan's own: %.3f); se / sd = %.2f (lavaan's own: %.2f); mean bias %.4f\n",
            reps_n, nrow(many), mean(many$covered), mean(many$naive),
            sqrt(mean(cover$se^2) / mean(cover$sd^2)),
            sqrt(mean(cover$se_model^2) / mean(cover$sd^2)), mean(cover$bias)))
stopifnot(
  "95 percent intervals cover between 89 and 99 percent" =
    between(mean(many$covered), 0.89, 0.99),
  "the replicate standard error matches the spread across samples" =
    between(sqrt(mean(cover$se^2) / mean(cover$sd^2)), 0.8, 1.25),
  "lavaan's own standard error is too small here" =
    mean(cover$se_model^2) < 0.85 * mean(cover$se^2),
  "no bias to speak of" = abs(mean(cover$bias)) < 0.01)


# ---- 2. Signs -----------------------------------------------------------

section("Signs")
fb <- fits[[which(grid$type == "bifactor" & grid$clustered)]]
fs <- fits[[which(grid$type == "second_order" & grid$clustered)]]
mirror <- function(sol, f) {
  sol$L = sweep(sol$L, 2, f, "*")
  sol$Phi = sol$Phi * tcrossprod(f)
  if (!is.null(sol$gamma)) sol$gamma = -sol$gamma * f
  sol
}
same_back <- function(m, f) {
  sol = orient_solution(mirror(orient_solution(read_solution(m), m$ref), f), m$ref)
  isTRUE(all.equal(cfa_theta(m, sol = sol), cfa_theta(m)))
}
Wb <- weights(fb$rep_des, "analysis")
turned <- map_lgl(seq_len(12), function(r) {
  g = fit_cfa(fb$d, Wb[, r], fb$m$spec, fb$m$items, light = TRUE, start = fb$m)
  L = orient_solution(read_solution(g), fb$m$ref)$L
  all(colSums(L * fb$m$ref$L) > 0) && max(abs(L - fb$m$ref$L)) < 0.3
})
# Reverse one item: its loading changes sign and the reliabilities do not.
dr <- mutate(fs$d, x1 = max(x1) + 1 - x1)
mr <- fit_cfa(dr, fs$d$wt, fs$m$spec, fs$m$items)
rel_of <- function(m) cfa_theta(m)[str_detect(names(cfa_theta(m)), "^rel|^idx")]
stopifnot(
  "a reflected bifactor solution is aligned back" = same_back(fb$m, c(-1, 1, -1, 1)),
  "a reflected second-order solution is aligned back" = same_back(fs$m, c(1, -1, 1, -1)),
  "a reflected correlated solution is aligned back" =
    same_back(fits[[3]]$m, c(-1, 1)),
  "no bifactor replicate flips a factor" = all(turned) && fb$se$n_wild == 0,
  "full-sample loadings sum to a positive number" =
    all(map_lgl(fits, function(f) all(colSums(f$m$ref$L) > 0))),
  "a reversed item has a negative loading and the same reliability" =
    cfa_theta(mr)["load:f1=~x1"] < 0 && all(mr$ref$key["x1", c("total", "f1")] == -1) &&
    max(abs(rel_of(mr) - rel_of(fs$m))) < 1e-3)


# ---- 3. Reliability -----------------------------------------------------

section("Reliability against semTools")
if (requireNamespace("semTools", quietly = TRUE)) {
  rel_ref <- function(m, ...) suppressMessages(suppressWarnings(
    as.numeric(unlist(semTools::compRelSEM(m$fit, obs.var = FALSE, ...))[1])))
  sum_of <- function(x) paste("tot <~", paste0("1*", x, collapse = " + "))
  th_of <- function(k) cfa_theta(fits[[which(grid$type == k & grid$clustered)]]$m)
  t1 <- th_of("one"); t2 <- th_of("correlated"); t3 <- th_of("second_order"); t4 <- th_of("bifactor")
  m1 <- fits[[1]]$m; m2 <- fits[[3]]$m
  agree <- tribble(
    ~what, ~ours, ~theirs,
    "one, total", t1["rel:omega:total"], rel_ref(m1),
    "correlated, total", t2["rel:omega:total"], rel_ref(m2, W = sum_of(it(8))),
    "correlated, f2", t2["rel:omega:f2"], rel_ref(m2, W = sum_of(s2$factors$f2)),
    "second-order, total", t3["rel:omega:total"], rel_ref(fs$m, W = sum_of(it(12)), true = list(tot = paste0("f", 1:4))),
    "second-order, hierarchical", t3["rel:omega_h:total"],
      rel_ref(fs$m, W = sum_of(it(12)), true = list(tot = "g")),
    "bifactor, total", t4["rel:omega:total"], rel_ref(fb$m, W = sum_of(it(12))),
    "bifactor, hierarchical", t4["rel:omega_h:total"],
      rel_ref(fb$m, W = sum_of(it(12)), true = list(tot = "g")),
    "bifactor, f2 subscale", t4["rel:omega:f2"], rel_ref(fb$m, W = sum_of(s4$factors$f2)),
    "bifactor, f2 hierarchical", t4["rel:omega_hs:f2"],
      rel_ref(fb$m, W = sum_of(s4$factors$f2), true = list(tot = "f2")))
  print(as.data.frame(mutate(agree, across(-what, function(x) round(as.numeric(x), 5)))))
  stopifnot("categorical omegas agree with semTools to 0.0005" =
              all(abs(agree$ours - agree$theirs) < 5e-4))
} else cat("semTools is not installed: the comparison was not made.\n")

dc <- draw_survey(cases$correlated$L, cases$correlated$Phi, 901, continuous = TRUE)
mc <- fit_cfa(dc, dc$wt, sp2, it(8), ordered = FALSE)
est <- lavaan::lavInspect(mc$fit, "est")
# The fit is of answers divided by their standard deviations; the sum is of the answers.
unit <- map_dbl(dc[s2$factors$f1], function(x) sqrt(cov.wt(cbind(x), dc$wt, method = "ML")$cov[1]))
l1 <- est$lambda[s2$factors$f1, "f1"] * unit
closed <- sum(l1)^2 / (sum(l1)^2 + sum(diag(est$theta)[s2$factors$f1] * unit^2))
h1 <- with(list(l = cases$one$truth), sum(l^2 / (1 - l^2)))
stopifnot(
  "continuous omega is the closed formula" =
    abs(cfa_theta(mc)["rel:omega:f1"] - closed) < 1e-8,
  "ECV and H near their population values" =
    abs(t4["idx:ecv:total"] - sum(gen4^2) / (sum(gen4^2) + sum(s4$L^2))) < 0.08 &&
    abs(t1["idx:h:f1"] - h1 / (1 + h1)) < 0.05,
  "PUC counts pairs" = abs(puc(cases$bifactor$spec, it(12)) - 48 / 66) < 1e-12)


section("Which items count in reverse")
# x3 follows the general factor and runs against its specific factor, more
#   strongly: it counts forwards in the total and in reverse in the subscale.
mixed <- bi_case(c(.45, .4, .4, .4, .6, .6, .5, .6, .6, .5, .6, .5), c(.6, .65, -.6, .6), c(.3, .4, .35, .3), c(.4, .3, .35, .4))
d_mix <- bi_draw(mixed, 21, n_psu = 60, m = 80)
m_mix <- fit_cfa(d_mix, d_mix$wt, mixed$spec, it(12))
tau_true <- rep(list(c(-1.3, -0.5, 0.4, 1.2)), 12)
R_true <- tcrossprod(mixed$L)
diag(R_true) <- 1
omega_h_true <- sum(ordinal_cov(tau_true, tcrossprod(mixed$L[, "g"]))) / sum(ordinal_cov(tau_true, R_true))
against <- draw_survey(s2$L, matrix(c(1, -.6, -.6, 1), 2), 31, n_psu = 60, m = 60)
m_against <- fit_cfa(against, against$wt, list(type = "correlated", factors = s2$factors), it(8))
# The same people with the second scale's answers turned round.
turned_d <- mutate(against, across(all_of(s2$factors$f2), function(x) 6 - x))
m_turned <- fit_cfa(turned_d, turned_d$wt, m_against$spec, it(8))
cat(sprintf("omega_h: %.3f, in the simulated population %.3f. Total omega at r = %.2f: %.3f, second scale reversed by hand: %.3f\n",
            cfa_theta(m_mix)["rel:omega_h:total"], omega_h_true, cfa_theta(m_against)["cor:f1~~f2"],
            cfa_theta(m_against)["rel:omega:total"], cfa_theta(m_turned)["rel:omega:total"]))
stopifnot(
  "omega_h is the population's when an item runs against its specific factor" =
    abs(cfa_theta(m_mix)["rel:omega_h:total"] - omega_h_true) < 0.03,
  "that item is reversed in the subscale and not in the total" =
    identical(as.list(reversed_items(m_mix$ref$key, mixed$spec)), list(score = "f1", item = "x3")),
  "a factor that runs against the other is turned as a whole in the total only" =
    with(reversed_items(m_against$ref$key, m_against$spec), all(score == "total") && setequal(item, s2$factors$f2)),
  "which is what turning its answers round gives" =
    abs(cfa_theta(m_against)["rel:omega:total"] - cfa_theta(m_turned)["rel:omega:total"]) < 1e-3 &&
    !nrow(reversed_items(m_turned$ref$key, m_turned$spec)),
  "PUC counts a cross-loading's pairs as shared" =
    abs(puc(c(bi_of(a = it(3), b = c("x4", "x5", "x6")), list(free = "a =~ x4")), it(7)) - (1 - 9 / 21)) < 1e-12)


# ---- 4. Failed replicates -----------------------------------------------

section("Failed replicates")
rd <- fits[[1]]$rep_des
x <- as.numeric(fits[[1]]$d$x1)
wm <- function(w) sum(w * x) / sum(w)
hat <- wm(weights(rd, "sampling"))
plain <- replicate_variance(rd, wm, hat)
count <- new.env(); count$i <- 0L; count$cold <- 0L
lame <- function(kill, by) function(w, cold = FALSE) {
  if (cold) count$cold <- count$cold + 1L
  zero = which(w == 0)[1]
  if (fits[[1]]$d$psu[zero] %in% kill) switch(by, stop = stop("no"), na = return(NA_real_),
                                             null = return(NULL))
  wm(w)
}
broken <- map(c("stop", "na", "null"), function(b)
  replicate_variance(rd, lame(c(1, 2, 3), b), hat))
by_hand <- {
  live = setdiff(seq_len(48), broken[[1]]$failed_ids)
  dev = (map_dbl(live, function(r) wm(weights(rd, "analysis")[, r])) - hat)^2
  rd$scale * sum(rd$rscales[live] * dev) * sum(rd$rscales) / sum(rd$rscales[live])
}
revived <- replicate_variance(rd, function(w, cold = FALSE)
  if (!cold && w[1] == 0) stop("cold only") else wm(w), hat)
stopifnot(
  "the variance is survey's own when nothing fails" =
    abs(sqrt(plain$V[1]) - as.numeric(SE(withReplicates(rd, function(w, data) wm(w))))) < 1e-10,
  "three failures are counted however they fail" =
    all(map_int(broken, "failed") == 3L),
  "each failure was retried cold" = count$cold == 9L,
  "the variance is inflated, not shrunk" = all(map_lgl(broken, function(b)
    abs(b$V[1] - by_hand) < 1e-12 && abs(b$inflate - 48 / 45) < 1e-12)),
  "a replicate that a cold start rescues is not a failure" =
    revived$failed == 0L && revived$retried == 1L && abs(revived$V[1] - plain$V[1]) < 1e-12,
  "a model that always fails says so" =
    stops(replicate_variance(rd, function(w) stop("never"), hat)))


# ---- 5. Sparse categories -----------------------------------------------

section("Sparse categories")
ds <- fits[[3]]$d
ds$x1[ds$x1 == 7] <- 6
ds$x1[which(ds$psu == 5)[1:8]] <- 7
thin <- sparse_categories(ds, it(8), ds$psu, ds$strata)
ms_raw <- fit_cfa(ds, ds$wt, sp2, it(8))
fixed <- collapse_sparse(ds, it(8), ds$psu, ds$strata)
ms <- fit_cfa(fixed$dat, ds$wt, sp2, it(8))
ses <- measurement_se(ms, fixed$dat, fits[[3]]$rep_des, rep(TRUE, nrow(ds)))
print(as.data.frame(fixed$merged))
stopifnot(
  "a category in one PSU is found" =
    with(filter(thin, item == "x1", category == 7), sparse && n == 8 && n_psu == 1),
  "the replicate pass refuses it in words" =
    stops(measurement_se(ms_raw, ds, fits[[3]]$rep_des, rep(TRUE, nrow(ds)))),
  "it is merged with its neighbour and reported" =
    max(fixed$dat$x1) == 6 && all(c(6, 7) %in% filter(fixed$merged, item == "x1")$from),
  "nothing else moved" = identical(as.numeric(fixed$dat$x2), as.numeric(ds$x2)),
  "the replicate pass then runs" = ses$failed == 0 && all(is.finite(ses$V)),
  "PSU ids that repeat across strata count as different PSUs" =
    !any(sparse_categories(tibble(a = rep(1:2, 10)), "a", rep(1, 20), rep(1:5, 4))$sparse))


# ---- 6. Group comparison ------------------------------------------------

# Three groups of equal size, means that sum to zero, in units of the factor's
#   total standard deviation. A second-order model's groups differ on the
#   general factor, and reach the first-order factors through it.
# Smaller batteries than above: a fit with group indicators takes about ten
#   times as long as one without, and there is one in every replicate.
section("Group comparison, all four structures")
shift_g <- c(-.4, 0, .4)
g1 <- block(c(.8, .7, .6, .75, .5))
g2 <- block(c(.8, .7, .6), c(.7, .8, .55))
g3 <- block(c(.8, .7), c(.75, .65), c(.8, .7), c(.7, .75))
g4 <- block(c(.5, .3, .6), c(.6, .5, .3), c(.35, .6, .5))
G4 <- cbind(g = c(.6, .7, .5, .55, .4, .7, .7, .5, .6), g4$L)
group_cases <- list(
  one = list(L = g1$L, Phi = diag(1), cats = 5,
             spec = list(type = "one", factors = g1$factors)),
  correlated = list(L = g2$L, Phi = matrix(c(1, .5, .5, 1), 2), cats = 7,
                    spec = list(type = "correlated", factors = g2$factors)),
  second_order = list(L = g3$L, cats = 5, spec = list(
    type = "second_order", factors = g3$factors, general = "g")),
  bifactor = list(L = G4, Phi = diag(4), cats = 5, spec = list(
    type = "bifactor", factors = g4$factors, general = "g")))
# The survey and the true mean of every factor by group.
group_survey <- function(type, seed, ...) {
  k = group_cases[[type]]
  if (type == "second_order") {
    # Simulated as a bifactor from the Schmid-Leiman form.
    L = cbind(g = drop(k$L %*% gam), sweep(k$L, 2, sqrt(1 - gam^2), "*"))
    d = draw_survey(L, diag(5), seed, cats = k$cats, ...,
                    shift = cbind(shift_g, 0, 0, 0, 0))
    truth = cbind(outer(shift_g, set_names(gam, paste0("f", 1:4))), g = shift_g)
  } else {
    truth = switch(type, one = cbind(shift_g), correlated = cbind(shift_g, -shift_g / 2),
                   bifactor = cbind(shift_g, 0, c(.3, -.3, 0), 0))
    colnames(truth) = spec_factors(k$spec)
    d = draw_survey(k$L, k$Phi, seed, cats = k$cats, ..., shift = truth)
  }
  d[rownames(k$L)] = collapse_sparse(d, rownames(k$L), d$psu, d$strata)$dat[rownames(k$L)]
  list(d = d, truth = truth, spec = k$spec, items = rownames(k$L))
}

# Bias, on one very large sample per structure, where noise cannot hide it.
big <- imap(group_cases, function(k, type) {
  s = group_survey(type, 77, clustered = FALSE, n_psu = 60, m = 170)
  x = c("wlvl_2", "wlvl_3")
  d = mutate(s$d, wlvl_2 = as.numeric(group == "G2"), wlvl_3 = as.numeric(group == "G3"))
  m = fit_cfa(d, d$wt, s$spec, s$items)
  share = as.numeric(tapply(d$wt, d$group, sum)) / sum(d$wt)
  est = do.call(cbind, unname(map(group_regressions(s$spec, x), function(r)
    latent_means(fit_cfa(d, d$wt, s$spec, s$items, light = TRUE, extra = r$extra,
                         covars = x, start = m),
                 r$factors, c(NA, x), share, m$ref))))[, colnames(s$truth), drop = FALSE]
  sc = as.matrix(score_factors(m))
  sc = rowsum(d$wt * sc, d$group) / as.numeric(tapply(d$wt, d$group, sum))
  main = if (has_general(s$spec)) "g" else "f1"
  tibble(type = type, n = nrow(d), max_err = max(abs(est - s$truth)),
         latent_gap = est[3, main] - est[1, main], score_gap = sc[3, main] - sc[1, main])
}) |> list_rbind()
print(as.data.frame(mutate(big, across(where(is.double), function(x) round(x, 3)))))
stopifnot(
  "latent means are unbiased, every structure" = all(big$max_err < 0.08),
  "scores are attenuated, every structure" = all(big$score_gap < 0.9 * big$latent_gap))

# Three unequal groups far apart: the variance between them is as large as the
#   variance within, so means on any other scale than the factor's total
#   standard deviation would miss by a third or more.
far_apart <- function(L, gaps, spec, seed, N = 12000) {
  set.seed(seed)
  f = c(.6, .3, .1)
  grp = sample(3, N, TRUE, f)
  A = sweep(gaps, 2, colSums(f * gaps))
  total = sqrt(1 + colSums(f * A^2))
  eta = sweep(A[grp, , drop = FALSE] + matrix(rnorm(N * ncol(L)), N), 2, total, "/")
  h2 = diag(L %*% cov(eta) %*% t(L))
  y = eta %*% t(L) + sweep(matrix(rnorm(N * nrow(L)), N), 2, sqrt(1 - h2), "*")
  d = as_tibble(set_colnames_of(apply(y, 2, function(v) findInterval(v, c(-1, 0, .8)) + 1), rownames(L))) |>
    mutate(wt = 1, wlvl_2 = as.numeric(grp == 2), wlvl_3 = as.numeric(grp == 3))
  m = fit_cfa(d, d$wt, spec, rownames(L))
  r = group_regressions(spec, c("wlvl_2", "wlvl_3"))[[1]]
  est = latent_means(fit_cfa(d, d$wt, spec, rownames(L), light = TRUE, extra = r$extra, covars = c("wlvl_2", "wlvl_3"),
                             start = m, fixed = m$fixed), r$factors, c(NA, "wlvl_2", "wlvl_3"), tabulate(grp) / N, m$ref)
  list(est = est, truth = sweep(A, 2, total, "/"), within_scale = A)
}
set_colnames_of <- function(X, nm) { colnames(X) = nm; X }
far <- list(
  one = far_apart(g1$L, cbind(c(0, 2.2, -2.2)), group_cases$one$spec, 5),
  bifactor = far_apart(G4, cbind(c(0, 1.8, -1.8), c(0, -1, 1), 0, 0), group_cases$bifactor$spec, 6))
iwalk(far, function(x, nm) cat(sprintf("%s: largest error %.3f; on the within-group scale it would be %.3f\n", nm,
                                       max(abs(x$est - x$truth)), max(abs(x$est - x$within_scale)))))
stopifnot("groups far apart keep the total scale" = all(map_lgl(far, function(x)
  max(abs(x$est - x$truth)) < 0.12 && max(abs(x$est - x$within_scale)) > 0.4)))

group_case <- function(type, seed) {
  s = group_survey(type, seed, n_psu = 36, m = 70, icc = 0.1)
  d = s$d
  # A tenth have no answer on the grouping variable.
  set.seed(seed)
  d$group[runif(nrow(d)) < 0.1] = NA
  m = fit_cfa(d, d$wt, s$spec, s$items)
  secs = took(res <- domain_estimates(m, d, d$wt, d$group, design_of(d),
                                      rep(TRUE, nrow(d)), "region"))
  dom = res$dom |>
    mutate(truth = s$truth[cbind(as.integer(str_remove(level, "G")),
                                 match(factor, colnames(s$truth)))])
  list(res = res, dom = dom, secs = secs, d = d, m = m, type = type)
}
grp_fits <- imap(set_names(names(cases)), function(type, i)
  group_case(type, 300 + match(type, names(cases))))
grp_tbl <- map(grp_fits, function(g) {
  l = filter(g$dom, estimator == "Latent")
  s = filter(g$dom, estimator == "Design-based")
  main = if (g$type %in% c("second_order", "bifactor")) "g" else "f1"
  gap = function(x) with(filter(x, factor == main), est[level == "G3"] - est[level == "G1"])
  tibble(type = g$type, n = sum(g$res$shares$n_scored),
         max_err = max(abs(l$est - l$truth)),
         max_abs_z = max(abs((l$est - l$truth) / l$se)),
         true_gap = .8, latent_gap = gap(l), score_gap = gap(s),
         found = with(filter(g$res$pairs, factor == main, a == "G1", b == "G3"), p_adj < .05),
         false_hits = sum(g$res$pairs$p_adj < .05 & map_lgl(seq_len(nrow(g$res$pairs)), function(i) {
           p = g$res$pairs[i, ]
           t = filter(l, factor == p$factor)
           abs(t$truth[t$level == p$a] - t$truth[t$level == p$b]) < 1e-9
         })),
         failed = g$res$latent$failed, secs = g$secs)
}) |> list_rbind()
print(as.data.frame(mutate(grp_tbl, across(where(is.double), function(x) round(x, 3)))))
zero_mean <- map_dbl(grp_fits, function(g) max(abs(
  filter(g$dom, estimator == "Latent") |>
    left_join(g$res$shares, by = "level") |>
    summarise(m = sum(est * weighted), .by = factor) |> pull(m))))
stopifnot(
  "latent means miss the truth by no more than their intervals say" =
    all(grp_tbl$max_abs_z < 3.5) &&
    mean(map_dbl(grp_fits, function(g) with(filter(g$dom, estimator == "Latent"),
      mean(lo <= truth & truth <= hi)))) > 0.85,
  "the true gap on the main factor is found, every structure" =
    all(abs(grp_tbl$latent_gap - .8) < 0.2) && all(grp_tbl$found),
  "scores understate it, every structure" =
    all(grp_tbl$score_gap < 0.97 * grp_tbl$latent_gap),
  "no difference is found where there is none" = all(grp_tbl$false_hits == 0),
  "the population mean is zero" = all(zero_mean < 1e-8),
  "rows with no group are left out and the design is whole" =
    all(map_lgl(grp_fits, function(g)
      sum(g$res$shares$n_scored) == sum(!is.na(g$d$group)) && g$res$degf == 32L)),
  "the anchor table has every factor and level" = all(map_lgl(grp_fits, function(g)
    nrow(g$res$anchor) == 3 * length(spec_factors(g$m$spec)))),
  "one group is refused" = stops(domain_estimates(
    grp_fits$one$m, grp_fits$one$d, grp_fits$one$d$wt, rep("a", nrow(grp_fits$one$d)),
    design_of(grp_fits$one$d), rep(TRUE, nrow(grp_fits$one$d)))),
  "a group inside one PSU is refused" = stops(domain_estimates(
    grp_fits$one$m, grp_fits$one$d, grp_fits$one$d$wt,
    if_else(grp_fits$one$d$psu == 1, "a", "b"),
    design_of(grp_fits$one$d), rep(TRUE, nrow(grp_fits$one$d)))))

# The two fits of a second-order model share their sample statistics. That is
#   a matter of speed, and has to be only that.
gs <- grp_fits$second_order
ok <- !is.na(gs$d$group)
dx <- mutate(gs$d[ok, ], wlvl_2 = as.numeric(group == "G2"), wlvl_3 = as.numeric(group == "G3"))
regs <- group_regressions(gs$m$spec, c("wlvl_2", "wlvl_3"))
fit_x <- function(r, like = NULL) fit_cfa(dx, dx$wt, gs$m$spec, gs$m$items, light = TRUE,
  extra = r$extra, covars = c("wlvl_2", "wlvl_3"), like = like)
a1 <- fit_x(regs$general)
stopifnot("reusing sample statistics changes nothing" =
  max(abs(lavaan::coef(fit_x(regs$first)$fit) - lavaan::coef(fit_x(regs$first, a1)$fit))) < 1e-6)


# ---- 7. Items treated as continuous -------------------------------------

section("Continuous items, with answers missing")
cont_case <- function(type, seed) {
  k = cases[[type]]
  shift = if (type == "bifactor") cbind(shift_g, 0, 0, 0) else cbind(shift_g, 0)
  d = draw_survey(k$L, k$Phi, seed, continuous = TRUE, shift = shift, icc = 0.1)
  its = rownames(k$L)
  set.seed(seed)
  d$x2[runif(nrow(d)) < .1] = NA
  d$x7[runif(nrow(d)) < .1] = NA
  rep_des = design_of(d)
  all_in = rep(TRUE, nrow(d))
  m = fit_cfa(d, d$wt, k$spec, its, ordered = FALSE)
  se = measurement_se(m, d, rep_des, all_in)
  res = domain_estimates(m, d, d$wt, d$group, rep_des, all_in)
  main = spec_factors(k$spec)[1]
  l = filter(res$dom, estimator == "Latent", factor == main)
  list(type = type, missing = m$missing, failed = se$failed,
       err = max(abs(se$theta[names(k$truth)] - k$truth)),
       mean_err = max(abs(l$est - shift_g)),
       scored = mean(complete.cases(score_factors(m))),
       fit = fit_table(m))
}
cont <- map(list(correlated = "correlated", bifactor = "bifactor"),
            function(ty) cont_case(ty, 700 + nchar(ty)))
walk(cont, function(x) cat(sprintf(
  "%s: %s, largest loading error %.3f, largest group-mean error %.3f, failed %d, CFI %.3f\n",
  x$type, x$missing, x$err, x$mean_err, x$failed, x$fit$cfi)))
stopifnot(
  "continuous models recover the truth" = all(map_dbl(cont, "err") < 0.17) &&
    all(map_dbl(cont, "mean_err") < 0.2),
  "incomplete cases are used and scored" = all(map_chr(cont, "missing") == "fiml") &&
    all(map_dbl(cont, "scored") == 1),
  "ordered items refuse incomplete cases in words" =
    stops(fit_cfa(mutate(f0$d, x1 = replace(x1, 1, NA)), f0$d$wt, sp2, it(8))))


# ---- 8. The demonstration survey ----------------------------------------

section("The demonstration survey")
raw <- read_survey(list.files("data", "\\.sav$", full.names = TRUE)[1])
trust <- c("b2", "b3", "b4", "b6", "b12", "b13", "b18", "b21", "b31", "b37", "b47a")
codes <- setdiff(unique(unlist(map(raw[trust], function(x) unique(as.numeric(x))))), 1:7)
fr <- build_item_frame(raw, set_names(trust), codes)
keep_d <- fr$in_analysis
sex <- as.character(as_factor(raw$q1tc_r))
sex[!sex %in% names(which(table(sex[keep_d]) >= 30))] <- NA
demo_spec <- list(type = "correlated", factors = list(
  support = c("b2", "b3", "b4", "b6"),
  trust = c("b12", "b13", "b18", "b21", "b31", "b37", "b47a")))
group_spec <- list(type = "correlated", factors = list(
  support = c("b3", "b4", "b6"), trust = c("b13", "b21", "b31")))
demo_bi <- c(list(type = "bifactor", general = "g"), demo_spec["factors"])

demo_run <- function(kind) {
  map_cols = c(id = "idnum", strata = "estratopri", psu = "upm", weight = "wt")
  frame = build_design_frame(raw, map_cols[DESIGN_ROLES[[kind]]], kind)
  rep_des = build_rep_design(frame, list(strata = "strata", psu = "psu", weight = "wt"))$rep_des
  col = collapse_sparse(fr$item_dat[keep_d, ], trust, frame$psu[keep_d], frame$strata[keep_d])
  d = col$dat
  w = frame$wt[keep_d]
  t_search = took(s <- search_structure(d, w, trust, rep_des, keep_d, 1:3, n_pa = 20))
  m = fit_cfa(d, w, demo_spec, trust)
  t_se = took(se <- measurement_se(m, d, rep_des, keep_d))
  b = fit_cfa(d, w, demo_bi, trust)
  t_bi = took(seb <- measurement_se(b, d, rep_des, keep_d))
  # Six of the eleven items here, for the running time; the replicates, the
  #   groups and the steps are the full ones.
  gm = fit_cfa(d, w, group_spec, unlist(group_spec$factors, use.names = FALSE))
  t_dom = took(dom <- domain_estimates(gm, d, w, sex[keep_d], rep_des, keep_d, "sex"))
  sib = compare_structures(d, w, demo_spec, trust)
  cat(sprintf("\n%s: %d of %d respondents, %d replicates, df %d, merged categories %d\n",
              kind, sum(keep_d), length(keep_d), se$replicates, se$degf, nrow(col$merged)))
  cat(sprintf("  n_eff %.0f; eigenvalues above random data %d, clearly %d\n",
              s$n_eff, s$n_above, s$n_clear))
  print(as.data.frame(mutate(head(s$eigen, 3), across(where(is.double), function(x) round(x, 3)))))
  print(as.data.frame(mutate(s$efa, across(where(is.double), function(x) round(x, 3)))))
  show = function(q) q |> filter(kind %in% c("loading", "factor_correlation", "reliability", "index")) |>
    transmute(name, estimate, se, lo, hi, se_ratio = se / se_model) |>
    mutate(across(where(is.double), function(x) round(x, 3))) |> as.data.frame() |> print()
  show(se$quantities)
  show(filter(seb$quantities, kind != "loading" | a == "g"))
  print(as.data.frame(mutate(select(sib, type, admissible, df, npar, cfi, rmsea, srmr),
                             across(where(is.double), function(x) round(x, 3)))))
  print(as.data.frame(mutate(filter(dom$dom, estimator != "Unweighted"),
                             across(where(is.double), function(x) round(x, 3)))))
  cat(sprintf("  seconds: search %.0f, correlated %.0f, bifactor %.0f, comparison (6 items) %.0f\n",
              t_search, t_se, t_bi, t_dom))
  cat(sprintf("  bifactor: failed %d, inadmissible %d, travel ratio %.1f, wild %d\n",
              seb$failed, seb$inadmissible, seb$travel_ratio, seb$n_wild))
  list(s = s, m = m, b = b, se = se, seb = seb, dom = dom, sib = sib, d = d, w = w,
       rep_des = rep_des)
}
demo <- map(list(documented = "documented", groups = "groups"), demo_run)
dd <- demo$documented

deff_ref <- as.numeric(deff(svymean(reformulate(trust), subset(
  as.svrepdesign(svydesign(ids = ~psu, strata = ~strata, weights = ~wt, nest = TRUE,
    data = bind_cols(build_design_frame(raw, c(id = "idnum", strata = "estratopri",
      psu = "upm", weight = "wt")), as_tibble(map(fr$item_dat, as.numeric)))),
    type = "JKn", mse = TRUE), keep_d), deff = "replace")))
set.seed(11); before <- .Random.seed
invisible(parallel_eigen(dd$d, dd$w, trust, TRUE, 300, 2, 9))
seed_kept <- identical(before, .Random.seed)

stopifnot(
  "the point estimates do not depend on the design kind" =
    isTRUE(all.equal(demo$documented$se$theta, demo$groups$se$theta)),
  "one strong factor in both" = all(map_int(demo, function(x) x$s$n_clear) >= 1),
  "design effects are survey's own" = max(abs(dd$s$deff - deff_ref)) < 1e-3,
  "the session's random numbers are untouched" = seed_kept,
  "no replicate failed" = all(map_dbl(demo, function(x)
    x$se$failed + x$seb$failed + x$dom$latent$failed) == 0),
  "a starting specification passes the check" =
    !length(check_spec(suggest_spec(dd$s, 2), trust)),
  "modification indices only offer what the check accepts" =
    all(map_lgl(mi_table(dd$m)$free, function(f)
      !length(check_spec(c(demo_spec, list(free = f)), trust)))),
  "freeing the first one removes its residual from the tests" = {
    f1 = mi_table(dd$m, 1)$free
    mf = fit_cfa(dd$d, dd$w, c(demo_spec, list(free = f1)), trust)
    any(str_detect(names(cfa_theta(mf)), "^rescor:")) &&
      fit_table(mf)$chisq < fit_table(dd$m)$chisq
  },
  "Holm never lowers a p value" = with(dd$se$residuals, all(p_adj >= p - 1e-12)))

section("Prompts")
lab <- c(support = "Support for the system", trust = "Trust in institutions")
p1 <- prompt_factor_label(loading_table(dd$b), "g", fr$dictionary, "A survey.", "Who trusts?")
p2 <- prompt_domain_read(dd$dom$dom, dd$dom$shares, "sex", lab, wald = dd$dom$wald,
                         var_label = "Sex")
p3 <- prompt_harmonize(tibble(factor = names(lab), Label = lab, Description = "d"))
cat(p1, "\n\n", p2, "\n", sep = "")
stopifnot(
  "each prompt is one string with its evidence" =
    all(lengths(list(p1, p2, p3)) == 1) && str_detect(p1, "general factor") &&
    str_detect(p2, "Trust in institutions") && str_detect(p3, '"factor": "support"'),
  "colliding labels are caught" = labels_collide(c("Trust in police", "Trust in the police")) &&
    !labels_collide(unname(lab)) && !labels_collide("one"))

section("All checks passed")
