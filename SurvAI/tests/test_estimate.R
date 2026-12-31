# test_estimate.R: estimates, intervals, margins of error, the design contrast
# and the report rules. No model is called. From inside SurvAI/:
#   Rscript --no-init-file tests/test_estimate.R

source("tests/load.R")
data(api, package = "survey")

near <- function(a, b, tol = 1e-6) {
  length(a) == length(b) && !anyNA(a) && !anyNA(b) && all(abs(a - b) <= tol)
}
# Equal to the figure as printed, at the printed number of decimals.
prints <- function(x, printed, scale = 1) {
  digits <- nchar(sub("^[^.]*[.]?", "", printed))
  isTRUE(sprintf("%.*f", digits, x * scale) == printed)
}

base <- function(...) {
  given <- list(...)
  defaults <- list(sampling = "probability", weight = "pw", weight_sums_to = "population")
  do.call(decl_new, c(given, defaults[setdiff(names(defaults), names(given))]))
}
taken <- list(answers = list(all_taken = "yes"), evidence = list(all_taken = "user"))
strat <- base(strata = "stype", fpc = "fpc", variance_method = "taylor_fpc")
clus1 <- do.call(base, c(list(cluster = "dnum", fpc = "fpc", variance_method = "taylor_fpc"), taken))
clus1_wr <- base(cluster = "dnum")
clus2 <- base(cluster = c("dnum", "snum"), fpc = c("fpc1", "fpc2"),
              variance_method = "taylor_fpc")
weight_only <- base(answers = list(weight_only_reason = "test"),
                    evidence = list(weight_only_reason = "user"))

req <- function(variable, stat = "mean", ..., id = "r1") {
  list(id = id, variable = variable, stat = stat, ...)
}
yes <- function(variable, value, ...) {
  req(variable, "proportion", event = list(op = "==", value = value), ...)
}
run <- function(data, decl, request) apply_report_rules(estimate_request(data, decl, request))

proportions <- list()
prop <- function(data, decl, request) {
  raw <- estimate_request(data, decl, request)
  proportions[[length(proportions) + 1L]] <<- raw
  apply_report_rules(raw)
}

# --- means against the published figures of the survey package ----------------
m <- run(apistrat, strat, req("api00"))
ok("apistrat mean api00 is 662.2874, SE 9.408941, df 197",
   prints(m$estimate, "662.2874") && prints(m$se, "9.408941") && m$df == 197 &&
     m$n == 200 && m$status == "shown" && m$group == "Overall")
ok("a mean: moe is t(df) x SE, basis 't x SE', interval is estimate -/+ moe",
   near(m$moe, stats::qt(0.975, 197) * m$se) && m$moe_basis == "t x SE" &&
     near(c(m$ci_low, m$ci_high), m$estimate + c(-1, 1) * m$moe))
ok("every row carries design_id and data_id, and the columns are in order",
   m$design_id == strat$design_id && m$data_id == data_id(apistrat) &&
     identical(names(m), c("request_id", "label", "variable", "stat", "group", "estimate", "se",
                           "ci_low", "ci_high", "moe", "moe_basis", "df", "n", "n_missing",
                           "n_eff", "status", "note", "design_id", "data_id", "script",
                           "version")))

c1 <- design_contrast(apiclus1, clus1, req("api00"))
se_of <- function(found, design) found$se[found$design == design]
ok("apiclus1: SE 23.54, 23.78 without fpc, 7.82 with clusters left out",
   prints(se_of(c1, "declared"), "23.54") && prints(se_of(c1, "no fpc"), "23.78") &&
     prints(se_of(c1, "no clusters"), "7.82"))
ok("apiclus1: the ratio is that SE over the declared one, strata not testable",
   near(c1$se_ratio[c1$design == "no clusters"],
        se_of(c1, "no clusters") / se_of(c1, "declared")) &&
     !c1$testable[c1$design == "no strata"] && is.na(c1$se_ratio[c1$design == "no strata"]) &&
     c1$note[c1$design == "no strata"] == "not testable: no strata declared")
ok("every contrast other than declared says it has no fpc",
   all(grepl("without the finite population correction",
             c1$note[c1$testable & c1$design != "declared"])))
c2 <- design_contrast(apiclus2, clus2, req("api00"))
ok("apiclus2: SE 30.10 against 20.02 with weight only",
   prints(se_of(c2, "declared"), "30.10") && prints(se_of(c2, "weight only"), "20.02"))
ok("the warning sentence is the one in the interface",
   CONTRAST_WARNING == paste("A ratio near 1 is not evidence that the design is right; it",
                             "cannot reveal a feature that was not declared."))

# --- the same standard errors by hand, without the survey package -------------
linear <- function(y, w) w * (y - sum(w * y) / sum(w)) / sum(w)
spread <- function(x) length(x) / (length(x) - 1) * sum((x - mean(x))^2)

z <- linear(apistrat$api00, apistrat$pw)
by_hand <- sqrt(sum(map_dbl(split(seq_len(nrow(apistrat)), apistrat$stype), function(i) {
  (1 - length(i) / apistrat$fpc[i[1]]) * spread(z[i])
})))
ok("stratified mean: SE agrees with the formula written out", near(m$se, by_hand))

z <- linear(apiclus1$api00, apiclus1$pw)
by_hand <- sqrt(spread(map_dbl(split(z, apiclus1$dnum), sum)))
m <- run(apiclus1, clus1_wr, req("api00"))
ok("with-replacement clustered mean: SE agrees with the formula written out",
   near(m$se, by_hand) && m$df == 14)

# Clopper and Pearson through the F distribution, not through qbeta().
kg_by_hand <- function(p, var_p, n, df) {
  n_star <- if (p <= 0 || p >= 1 || var_p == 0) n else {
    min(n, p * (1 - p) / var_p * (stats::qt(0.975, n - 1) / stats::qt(0.975, df))^2)
  }
  x <- p * n_star
  low <- if (x <= 0) 0 else {
    f <- stats::qf(0.025, 2 * x, 2 * (n_star - x + 1))
    x * f / (n_star - x + 1 + x * f)
  }
  high <- if (x >= n_star) 1 else {
    f <- stats::qf(0.975, 2 * (x + 1), 2 * (n_star - x))
    (x + 1) * f / (n_star - x + (x + 1) * f)
  }
  c(low, high)
}
cases <- list(c(0.2, 0.002, 100, 15), c(0.83, 0.0007, 200, 197), c(3 / 14, 0.012, 14, 7),
              c(0.714, 0, 200, 197), c(0, 0, 40, 10), c(1, 0, 30, 10))
ok("kg_interval() agrees with the formula written out",
   all(map_lgl(cases, function(a) {
     near(unname(kg_interval(a[1], a[2], a[3], a[4])), kg_by_hand(a[1], a[2], a[3], a[4]),
          1e-8)
   })))
ok("kg_interval() at n* = n is binom.test()'s interval",
   near(unname(kg_interval(0.25, 0, 40, 12)),
        as.numeric(stats::binom.test(10, 40)$conf.int), 1e-8))
ok("0 of 40 has an upper limit of 8.8%, 0 of 30 of 11.6%",
   prints(kg_interval(0, 0, 40, 10)[["ci_high"]], "8.8", 100) &&
     prints(kg_interval(0, 0, 30, 10)[["ci_high"]], "11.6", 100))

# --- proportions --------------------------------------------------------------
el <- prop(apistrat, strat, yes("stype", "E"))
ok("elementary share: 64.6% to 77.5%, SE 0",
   prints(el$ci_low, "64.6", 100) && prints(el$ci_high, "77.5", 100) && el$se == 0 &&
     el$status == "shown")
ok("and its margin is about 6.8 points, never 0",
   prints(el$moe, "6.8", 100) && el$moe_basis == "larger side of the interval")
sw <- prop(apistrat, strat, yes("sch.wide", "Yes"))
ok("school-wide target: 76.8% to 87.8%, margin about 6.0 points",
   prints(sw$ci_low, "76.8", 100) && prints(sw$ci_high, "87.8", 100) &&
     prints(sw$moe, "6.0", 100) && sw$n_eff == 200)

zero <- prop(apistrat, strat, req("api00", "proportion", event = list(op = ">", value = 5000)))
one <- prop(apistrat, strat, req("api00", "proportion", event = list(op = ">", value = 0)))
ok("0% and 100% have a positive margin",
   zero$estimate == 0 && zero$moe > 0 && one$estimate == 1 && one$moe > 0)
ok("they go to review with their note",
   zero$status == "review" && zero$note == "none observed among 200 sampled cases" &&
     one$status == "review" && one$note == "all of 200 sampled cases")

binary <- apistrat
binary$met <- as.numeric(binary$sch.wide == "Yes")
ok("a 0/1 column needs no event",
   near(prop(binary, strat, req("met", "proportion"))$estimate, sw$estimate))
labelled <- apistrat
labelled$met <- haven::labelled(ifelse(labelled$sch.wide == "Yes", 1, 2), c(Yes = 1, No = 2))
ok("a labelled column takes the event by code or by label",
   near(prop(labelled, strat, yes("met", "Yes"))$estimate, sw$estimate) &&
     near(prop(labelled, strat, yes("met", 1))$estimate, sw$estimate))
invisible(prop(apistrat, strat, yes("awards", "Yes", by = "stype")))
invisible(prop(apiclus1, clus1, yes("awards", "Yes", by = "stype")))
invisible(prop(apiclus2, clus2,
               req("api00", "proportion", event = list(op = ">=", value = 700))))

ok_error("a two-valued variable may not be a mean",
         estimate_request(binary, strat, req("met")), "two values")
ok_error("a factor may not be a mean", estimate_request(apistrat, strat, req("stype")),
         "column of numbers")
ok_error("a proportion of a category needs an event",
         estimate_request(apistrat, strat, req("sch.wide", "proportion")), "event")
ok_error("a misspelt category stops, and is not quoted",
         estimate_request(apistrat, strat, yes("sch.wide", "yess")), "not one of")
ok_error("no groups from a cluster column",
         estimate_request(apiclus1, clus1, req("api00", by = "dnum")), "cannot be made")

# --- groups, domains and missing answers --------------------------------------
direct1 <- survey::svydesign(id = ~dnum, weights = ~pw, data = apiclus1, fpc = ~fpc)
g <- run(apiclus1, clus1, req("api00", by = "stype"))
own <- map(c(E = "E", H = "H", M = "M"), function(s) {
  part <- direct1[apiclus1$stype == s, ]
  list(mean = survey::svymean(~api00, part), df = survey::degf(part))
})
high <- g[g$group == "H", ]
ok("apiclus1 high schools: held back with 7 df and no numbers",
   high$status == "held" && high$df == 7 && high$n == 14 && high$note == "too few cases" &&
     all(is.na(high[c("estimate", "se", "ci_low", "ci_high", "moe", "n_eff")])))
# The raw table, so that the middle schools, held for their 25 cases, are compared too.
raw <- estimate_request(apiclus1, clus1, req("api00", by = "stype"))
ok("each group uses its own subset of the design and its own df",
   all(map_lgl(c("E", "H", "M"), function(s) {
     row <- raw[raw$group == s, ]
     half <- stats::qt(0.975, own[[s]]$df) * as.numeric(survey::SE(own[[s]]$mean))
     near(row$estimate, as.numeric(stats::coef(own[[s]]$mean))) && row$df == own[[s]]$df &&
       near(row$moe, half)
   })))
d <- run(apiclus1, clus1, req("api00", domain = list(list(var = "stype", op = "==", value = "E"))))
ok("a domain gives the same as that group", near(c(d$estimate, d$se, d$df),
                                                 unlist(g[g$group == "E",
                                                          c("estimate", "se", "df")])))
holes <- apiclus1
holes$api00[holes$dnum == holes$dnum[1]] <- NA
lost <- sum(is.na(holes$api00))
m <- run(holes, clus1, req("api00"))
part <- survey::svydesign(id = ~dnum, weights = ~pw, data = holes, fpc = ~fpc)[!is.na(holes$api00), ]
ok("missing answers leave the estimate, not the design",
   near(m$se, as.numeric(survey::SE(survey::svymean(~api00, part)))) && m$n_missing == lost &&
     m$n == nrow(holes) - lost && m$df == 13)
m <- run(holes, clus1, req("api00", "proportion", event = list(op = ">=", value = 700)))
ok("an event leaves a missing value missing", m$n_missing == lost && m$n == nrow(holes) - lost)
empty <- run(apistrat, strat, req("api00", domain = list(list(var = "api00", op = ">",
                                                              value = 5000))))
ok("an empty domain is one held row", nrow(empty) == 1 && empty$status == "held" && empty$n == 0)

# --- every proportion: the margin covers the interval -------------------------
all_rows <- dplyr::bind_rows(proportions)
all_rows <- all_rows[!is.na(all_rows$ci_low), ]
ok("for every proportion, estimate -/+ moe (cut at 0 and 1) covers the interval",
   nrow(all_rows) >= 10 &&
     all(pmax(0, all_rows$estimate - all_rows$moe) <= all_rows$ci_low + 1e-12) &&
     all(pmin(1, all_rows$estimate + all_rows$moe) >= all_rows$ci_high - 1e-12) &&
     all(all_rows$moe > 0))

# --- the rules, on rows made by hand ------------------------------------------
made <- function(p, n, n_eff = n, df = 30, limits = kg_interval(p, 0, n, df),
                 stat = "proportion") {
  tibble(stat = stat, estimate = p, se = 0.01, ci_low = limits[[1]], ci_high = limits[[2]],
         moe = 0.1, df = df, n = n, n_eff = n_eff, status = NA_character_, note = "")
}
ruled <- function(...) apply_report_rules(made(...))
says <- function(row, status, note) row$status == status && row$note == note
ok("step 1: 0 of 29 held", says(ruled(0, 29), "held", "too few cases"))
ok("step 4: 0 of 30 and 0 of 72 go to review, 30 of 30 too",
   says(ruled(0, 30), "review", "none observed among 30 sampled cases") &&
     says(ruled(0, 72), "review", "none observed among 72 sampled cases") &&
     says(ruled(1, 30), "review", "all of 30 sampled cases"))
ok("step 1: effective size below 30 held", says(ruled(0.5, 100, 29), "held", "too few cases"))
ok("step 2: width 30 points held",
   says(ruled(0.5, 100, limits = c(0.35, 0.66)), "held", "interval too wide"))
ok("step 3: 5% with 1.8% to 10.7% held",
   says(ruled(0.05, 100, limits = c(0.018, 0.107)), "held", "too uncertain for its size"))
ok("and 95% with 89.3% to 98.2% shown with the complement note",
   says(ruled(0.95, 100, limits = c(0.893, 0.982)), "shown",
        "the complement of this figure may be unreliable"))
few <- function(df) sprintf(paste("caution, the margin of error is likely too small: only %d",
                                  "degrees of freedom (sampled clusters minus strata)"), df)
ok("step 5: 7 df to review",
   says(ruled(0.5, 100, df = 7, limits = c(0.4, 0.6)), "review",
        paste("few clusters: the standard error is itself uncertain;", few(7L))))
ok("steps 4 and 5 print both notes",
   ruled(0, 50, df = 5)$note == paste("none observed among 50 sampled cases;",
                                      "few clusters: the standard error is itself uncertain;",
                                      few(5L)))
ok("no degrees of freedom is held", says(ruled(0.5, 100, df = 0, limits = c(0.4, 0.6)), "held",
                                         "no degrees of freedom"))
ok("means: under 30 held, under 8 df review, else shown",
   ruled(10, 29, stat = "mean", limits = c(9, 11))$status == "held" &&
     ruled(10, 30, df = 7, stat = "mean", limits = c(9, 11))$status == "review" &&
     ruled(10, 30, df = 8, stat = "mean", limits = c(9, 11))$status == "shown")
# The few-clusters caution: a note only, and no number or status moves.
by_df <- function(df) ruled(10, 30, df = df, stat = "mean", limits = c(9, 11))
ok("14 and 15 degrees of freedom are cautioned and shown, 30 is not",
   says(by_df(14), "shown", few(14L)) && says(by_df(15), "shown", few(15L)) &&
     says(by_df(30), "shown", ""))
schools <- new.env()
utils::data("api", package = "survey", envir = schools)
school_rows <- function(data, ...) {
  decl <- decl_new(sampling = "probability", weight = "pw", weight_sums_to = "population",
                   fpc = "fpc", variance_method = "taylor_fpc", ...)
  estimate_request(data, decl, list(id = "c", variable = "api00", stat = "mean"))
}
raw_15 <- school_rows(schools$apiclus1, cluster = "dnum", answers = list(all_taken = "yes"),
                      evidence = list(all_taken = "user"))
ruled_15 <- apply_report_rules(raw_15)
ok("15 districts: 14 degrees of freedom, cautioned",
   ruled_15$df == 14 && ruled_15$status == "shown" && grepl(few(14L), ruled_15$note, fixed = TRUE))
moved <- c("estimate", "se", "ci_low", "ci_high", "moe", "df", "n_eff")
ok("the caution changes no number", identical(ruled_15[moved], raw_15[moved]))
ok("the stratified school sample is not cautioned",
   !grepl("likely too small", apply_report_rules(school_rows(schools$apistrat,
                                                             strata = "stype"))$note) &&
     is.null(rules_caution_line(apply_report_rules(school_rows(schools$apistrat,
                                                               strata = "stype")))))
ok("the model's table carries the caution",
   grepl(few(14L), gate_estimates(ruled_15)$note, fixed = TRUE))
ok("the page carries the caution above the table",
   grepl("Caution, the margin of error is likely too small: only 14 degrees",
         as.character(panel_estimates(ruled_15, TRUE, FALSE)), fixed = TRUE))
ok("applying the rules twice changes nothing",
   identical(apply_report_rules(g), g) &&
     identical(apply_report_rules(ruled(0, 50, df = 5)), ruled(0, 50, df = 5)) &&
     identical(apply_report_rules(ruled_15), ruled_15))

ok("request_hash() is stable and changes with the request",
   request_hash(list(req("api00"))) == request_hash(list(req("api00"))) &&
     request_hash(list(req("api00"))) != request_hash(list(req("api99"))))

# --- the contrast when a feature was not declared, and for held groups --------
w <- design_contrast(apiclus1, weight_only, req("api00"))
rows <- w[w$design %in% c("no clusters", "no strata"), ]
ok("weight only: clusters and strata are 'not testable', with no ratio",
   nrow(rows) == 2 && !any(rows$testable) && all(is.na(rows$se)) && all(is.na(rows$se_ratio)) &&
     identical(sort(rows$note), c("not testable: no clusters declared",
                                  "not testable: no strata declared")))
ok("weight only: no contrast claims a ratio of 1",
   all(is.na(w$se_ratio[w$design != "declared"])))
h <- design_contrast(apiclus1, clus1, req("api00", by = "stype"))
ok("the contrast shows no numbers of a held group",
   all(is.na(h$estimate[h$group == "H"])) && all(is.na(h$se[h$group == "H"])) &&
     all(is.na(h$se_ratio[h$group == "H"])) && !anyNA(h$se[h$group == "E" & h$testable]))

# --- blank and reserved group labels ------------------------------------------
odd <- apistrat
odd$area <- rep(c("north", "south"), length.out = nrow(odd))
odd$area[1:4] <- "All"
odd$area[5:8] <- "overall"
odd$area[9:12] <- ""
odd$area[13:16] <- "  "
asked <- req("api00", by = "area")
blank <- run(odd, strat, asked)
ok("a blank value of 'by' makes no group, and the note says so",
   nrow(blank) == 4 && all(nzchar(trimws(blank$group))) && sum(blank$n) == nrow(odd) - 8 &&
     all(grepl("cases with no group value are in no group", blank$note)))
ok("design_contrast() runs when 'by' has blank values",
   setequal(design_contrast(odd, strat, asked)$group, blank$group))
seen <- gate_estimates(blank)
ok("a small category named 'All' or 'overall' never shows its exact n",
   !any(tolower(blank$group) %in% c("", "all", "overall")) &&
     sum(blank$n == 4) == 2 && all(seen$n[blank$n == 4] %in% c(NA, "fewer than 10")))
odd$code <- factor(odd$area)
ok("a factor with a blank level is treated the same",
   identical(run(odd, strat, req("api00", by = "code"))$n, blank$n))
odd$area <- ""
none <- run(odd, strat, asked)
ok("'by' that is blank everywhere is one held row", nrow(none) == 1 && none$status == "held" &&
     none$n == 0 && grepl("no group value", none$note))

# --- labelled codes -----------------------------------------------------------
coded <- apistrat
coded$answer <- haven::labelled(rep(c(1, 2, 9, 1), 50), c(Yes = 1, No = 2, Refused = 9))
coded$years <- haven::labelled(c(rep(99, 5), seq_len(195)), c(Refused = 99))
warned <- "carry value labels"
counted <- "counts a code that is not an answer as a number"
ok("a mean of a column with a code for no answer names the code and its cases",
   grepl(paste0(counted, ": 9 (Refused), 50 cases"), run(coded, strat, req("answer"))$note[1], fixed = TRUE) &&
     grepl(paste0(counted, ": 99 (Refused), 6 cases"), run(coded, strat, req("years"))$note[1], fixed = TRUE) &&
     !grepl(paste0(warned, "|", counted), run(apistrat, strat, req("api00"))$note))
coded$rating <- haven::labelled(c(rep(96, 80), rep(0:10, length.out = 120)), c(Worst = 0, Best = 10, "Never heard of them" = 96))
coded$agree <- haven::labelled(rep(1:5, 40), c("Not at all" = 1, Somewhat = 3, Fully = 5))
ok("a labelled code that stands apart above the scale is named too, whatever its label says",
   identical(est_stray_codes(coded$rating), c("Never heard of them" = 96)) &&
     grepl("96 (Never heard of them), 80 cases", run(coded, strat, req("rating"))$note[1], fixed = TRUE))
ok("a scale whose ends are labelled gets the general caution, and no code is named",
   !length(est_stray_codes(coded$agree)) && grepl(warned, run(coded, strat, req("agree"))$note[1]) &&
     !grepl(counted, run(coded, strat, req("agree"))$note[1]))
on_scale <- run(coded, strat, req("rating", domain = list(list(var = "rating", op = "<=", value = 10))))
ok("limited to the answers on the scale, the mean is of those and the code is no longer named",
   !grepl(counted, on_scale$note[1]) && on_scale$n[1] == 120 && abs(on_scale$estimate[1] - 5) < 2)
ok("codes for no answer are known in Spanish",
   identical(unname(est_stray_codes(haven::labelled(c(1, 2, 8, 9, 1), c("Sí" = 1, No = 2, "No sabe" = 8, "No responde" = 9)))), c(8, 9)))
ok_error("a numeric code that is neither labelled nor observed stops",
         estimate_request(coded, strat, yes("answer", 3)), "not one of")
ok_error("and so does one inside 'in', in a domain",
         estimate_request(coded, strat, req("api00", domain = list(
           list(var = "answer", op = "in", value = c(1, 3))))), "not one of")
coded$answer <- haven::labelled(rep(c(1, 2), 100), c(Yes = 1, No = 2, Refused = 9))
ok("a labelled code that nobody gave is 0%, not an error",
   run(coded, strat, yes("answer", 9))$estimate == 0)

# --- a mean whose standard error is zero --------------------------------------
flat <- apistrat
flat$size <- as.numeric(factor(flat$stype))
z <- run(flat, strat, req("size"))
ok("a mean with SE 0 is shown with a margin of 0 and says it is not exact",
   z$se < 1e-10 && z$moe < 1e-10 && z$status == "shown" &&
     grepl("does not mean the figure is exact", z$note))

# --- two 'by' columns, clusters and strata, zero weights ----------------------
shipped <- new.env()
data(nhanes, package = "survey", envir = shipped)
chol <- shipped$nhanes
chol_decl <- decl_new(sampling = "probability", weight = "WTMEC2YR",
                      weight_sums_to = "population", strata = "SDMVSTRA",
                      cluster = "SDMVPSU", nest = TRUE)
chol_design <- survey::svydesign(id = ~SDMVPSU, strata = ~SDMVSTRA, weights = ~WTMEC2YR,
                                 nest = TRUE, data = chol)
two <- estimate_request(chol, chol_decl,
                        req("HI_CHOL", "proportion", by = c("race", "RIAGENDR")))
their <- survey::svyby(~HI_CHOL, ~race + RIAGENDR, chol_design, survey::svymean, na.rm = TRUE)
at <- match(two$group, paste(their$race, their$RIAGENDR, sep = " | "))
ok("two 'by' columns: estimate and SE of every group agree with svyby()",
   nrow(two) == nrow(their) && !anyNA(at) && near(two$estimate, their$HI_CHOL[at]) &&
     near(two$se, their$se[at]))
ok("and gate_estimates() takes the table", nrow(gate_estimates(two)) == nrow(two))

# One whole stratum and one cluster of another leave the domain.
first <- sort(unique(chol$SDMVSTRA))
chol$inside <- as.numeric(chol$SDMVSTRA != first[1] &
                            !(chol$SDMVSTRA == first[2] & chol$SDMVPSU == 1))
m <- estimate_request(chol, chol_decl, req("HI_CHOL", "proportion", domain = list(
  list(var = "inside", op = "==", value = 1))))
part <- subset(update(chol_design, inside = chol$inside), inside == 1 & !is.na(HI_CHOL))
theirs <- survey::svymean(~HI_CHOL, part)
ok("a domain that empties clusters and strata agrees with subset()",
   near(m$estimate, as.numeric(stats::coef(theirs))) &&
     near(m$se, as.numeric(survey::SE(theirs))) && m$df == survey::degf(part))

zeros <- apistrat
zeros$pw[seq(1, 200, by = 10)] <- 0
m <- run(zeros, strat, req("api00"))
kept <- zeros$pw > 0
part <- subset(survey::svydesign(id = ~1, strata = ~stype, weights = ~pw, fpc = ~fpc,
                                 data = zeros), pw > 0)
theirs <- survey::svymean(~api00, part)
ok("zero weights leave the estimate and the count of cases",
   m$n == sum(kept) && near(m$estimate, as.numeric(stats::coef(theirs))) &&
     near(m$se, as.numeric(survey::SE(theirs))) && m$df == survey::degf(part))

# --- NHANES -------------------------------------------------------------------
nhanes_file <- nhanes_path()
if (!is.null(nhanes_file)) {
  nhanes <- survey_read(nhanes_file)
  decl <- decl_new(sampling = "probability", weight = "WTMEC2YR",
                   weight_sums_to = "population", strata = "SDMVSTRA", cluster = "SDMVPSU",
                   nest = TRUE)
  asked <- req("LBXTC", "proportion", event = list(op = ">=", value = 240),
               domain = list(list(var = "RIDAGEYR", op = ">=", value = 20)))
  m <- run(nhanes, decl, asked)
  ok("NHANES adults with cholesterol 240 or more: 12.52%, SE 0.87 points, 15 df",
     prints(m$estimate, "12.52", 100) && prints(m$se, "0.87", 100) && m$df == 15 &&
       m$status == "shown")
  found <- design_contrast(nhanes, decl, asked)
  without <- found[found$design == "no strata", ]
  ok("NHANES no strata: 29 df and SE 0.876 points, not 1.69 on 1 df",
     without$df == 29 && prints(without$se, "0.876", 100))
  clusters <- length(unique(paste(nhanes$SDMVSTRA, nhanes$SDMVPSU)))
  merged <- survey::svydesign(id = ~SDMVPSU, weights = ~WTMEC2YR, data = nhanes[, c(
    "SDMVPSU", "WTMEC2YR", "RIDAGEYR", "LBXTC")])
  merged <- subset(merged, RIDAGEYR >= 20 & !is.na(LBXTC))
  wrong <- survey::svymean(~as.numeric(LBXTC >= 240), merged)
  ok("NHANES: 30 clusters; dropping the strata argument alone gives 1.69 points on 1 df",
     clusters == 30 && survey::degf(merged) == 1 &&
       prints(as.numeric(survey::SE(wrong)), "1.69", 100))
}

# A proportion asked by a code of a labelled column is named by the code's label.
coded <- apistrat
coded$aw <- haven::labelled(as.integer(apistrat$awards == "Yes"), labels = c(Without = 0, With = 1, Twin = 7, Twin = 8))
ok("a code of a labelled column is written by its label; a bare number and a label two codes share stay as they are",
   identical(estimate_request(coded, strat, yes("aw", 1))$label[1], "Share with aw equal to With") &&
     identical(estimate_request(coded, strat, yes("aw", "With"))$label[1], "Share with aw equal to With") &&
     identical(est_share_label("aw", list(op = "in", value = c(0, 7)), coded$aw), "Share with aw one of Without, 7") &&
     identical(est_share_label("x", list(op = "==", value = 1), c(0, 1)), "Share with x equal to 1") &&
     isTRUE(all.equal(estimate_request(coded, strat, yes("aw", 1))$estimate, estimate_request(apistrat, strat, yes("awards", "Yes"))$estimate)))

cat("All checks passed.\n")
