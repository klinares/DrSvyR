# Match. No model is called. Run from inside Surv_estimatoR/:
#   Rscript --no-init-file tests/test_match.R
source("tests/load.R")

data(api, package = "survey")

# The fixtures hold flat request columns, all read as text so that "1.30" keeps
# its zero. Ages and sex become the request's domain.
read_figures <- function(path) {
  flat <- utils::read.csv(path, colClasses = "character", na.strings = NULL)
  flat$request <- map(seq_len(nrow(flat)), function(i) {
    f <- flat[i, ]
    part <- function(var, op, value) {
      if (nzchar(value)) list(var = var, op = op, value = as.numeric(value))
    }
    list(id = f$figure_id, variable = f$variable, stat = f$stat,
         event = if (nzchar(f$event_op)) {
           list(op = f$event_op, value = as.numeric(f$event_value))
         },
         domain = compact(list(part("RIDAGEYR", ">=", f$age_low),
                               part("RIDAGEYR", "<=", f$age_high),
                               part("RIAGENDR", "==", f$sex_code))),
         label = f$label)
  })
  as_tibble(flat)
}

figure <- function(id, request, estimate, se = "", unit = "value", ...) {
  given <- list(figure_id = id, request = list(request), published_estimate = estimate,
                published_se = se, unit = unit, source = "test", page = "1",
                variance_method = "taylor", fpc_used = "yes", weight = "pw",
                withdrawn = FALSE, reason = "")
  changed <- list(...)
  given[names(changed)] <- changed
  as_tibble(given)
}
status <- function(x) attr(x, "status")
keep_attempt <- function(attempts, result, decl) {
  compact(c(attempts, list(match_attempt(result, decl))))
}

# --- the tolerance rule -------------------------------------------------------
ok("half a step is reproduced, just above it is not",
   match_reproduced(644.175, "644.17") && !match_reproduced(644.175001, "644.17") &&
     match_reproduced(12.45, "12.4") && !match_reproduced(12.4501, "12.4"))
ok("trailing zeros are kept: '12.0' has one decimal, '12' none",
   !match_reproduced(12.2, "12.0") && match_reproduced(12.2, "12") &&
     match_reproduced(1.304, "1.30") && !match_reproduced(1.306, "1.30"))
ok("thousands commas and a percent sign are read; other text is not a number",
   match_reproduced(3404940.2, "3,404,940") && match_reproduced(12.4, "12.4%") &&
     is.na(match_reproduced(1, "about 1")))
ok_error("a figure given as a number is refused", match_reproduced(12, 12.0), "text")

# --- apiclus1 -----------------------------------------------------------------
decl_api <- function(...) {
  given <- list(...)
  defaults <- list(sampling = "probability", weight = "pw", weight_sums_to = "population",
                   cluster = "dnum", fpc = "fpc", variance_method = "taylor_fpc",
                   answers = list(all_taken = "yes"),
                   evidence = list(all_taken = "user"))
  do.call(decl_new, c(given, defaults[setdiff(names(defaults), names(given))]))
}
right <- decl_api()
no_clusters <- decl_api(cluster = character(),
                        answers = list(weight_only_reason = "test"),
                        evidence = list(weight_only_reason = "user"))

vignette <- read_figures("tests/fixtures/api/vignette_figures.csv")
m <- match_figures(apiclus1, right, vignette)
ok("vignette: 644.17 with SE 23.542 is matched with the fpc",
   status(m) == "matched" && m$estimate_result == "reproduced" &&
     m$se_result == "reproduced" && is.null(match_attempt(m, right)))
ok("and a design with clusters left out would not reproduce that SE",
   m$also_without_clusters == "no" && m$also_without_strata == "could not be tested" &&
     m$also_without_fpc == "no")
ok("and the sentence says so",
   grepl("reproduces 1 published figure and 1 standard error[.]", match_sentence(m)) &&
     grepl("rule out missing clusters or a missing fpc[.]", match_sentence(m)) &&
     !grepl("Matched after", match_sentence(m)))

wrong <- match_figures(apiclus1, no_clusters, vignette)
ok("with clusters left out it fails, on the SE alone",
   status(wrong) == "failed" && wrong$estimate_result == "reproduced" &&
     wrong$se_result == "not reproduced")
log1 <- keep_attempt(list(), wrong, no_clusters)
ok("the failure is kept with its figure, design and data",
   length(log1) == 1 && log1[[1]]$design_id == no_clusters$design_id &&
     log1[[1]]$data_id == data_id(apiclus1) &&
     log1[[1]]$figures$published_se == "23.542" && !is.na(log1[[1]]$results$our_se))
again <- match_figures(apiclus1, right, vignette, attempts = log1)
ok("the corrected design matches, after 1 failed attempt",
   status(again) == "matched" && grepl("Matched after 1 failed attempt[.]",
                                       match_sentence(again, log1)))
ok("and the count is printed when the attempts are not passed again",
   grepl("Matched after 1 failed attempt[.]", match_sentence(again)))
lifted <- vignette
lifted$withdrawn <- "TRUE"
lifted$reason <- "different definition"
back <- match_figures(apiclus1, right, lifted, attempts = log1)
ok("a withdrawal left on a figure that is now fully reproduced is ignored",
   status(back) == "matched" && !back$withdrawn && back$reason == "")
ok("but stays while the failed SE is not reproduced",
   {
     lifted$published_se <- ""
     status(match_figures(apiclus1, right, lifted, attempts = log1)) == "not_reproduced"
   })
jack <- vignette
jack$published_se <- "26.59"
jack$variance_method <- "jackknife"
j <- match_figures(apiclus1, right, jack)
ok("a jackknife SE of 26.59 is not comparable and does not fail a right design",
   status(j) == "matched_estimates_only" && j$se_result == "not comparable: different method")
fpc_no <- vignette
fpc_no$fpc_used <- "no"
ok("a different fpc use is not comparable either",
   match_figures(apiclus1, right, fpc_no)$se_result == "not comparable: different fpc")
unsaid <- vignette
unsaid$variance_method <- "not_stated"
u <- match_figures(apiclus1, right, unsaid)
ok("an unstated method is compared and the sentence says so",
   u$se_result == "reproduced" && grepl("does not state", match_sentence(u)))

# A failed SE is not escaped by no longer comparing it.
blanked <- vignette
blanked$published_se <- ""
ok("after a failure, calling the SE a jackknife or blanking it stays failed",
   status(match_figures(apiclus1, right, jack, attempts = log1)) == "failed" &&
     status(match_figures(apiclus1, right, blanked, attempts = log1)) == "failed")
renamed <- figure("apiclus1_api00_mean", list(variable = "api99", stat = "mean"), "606.98",
                  "24.225")
r99 <- match_figures(apiclus1, right, renamed)
ok("another figure under the same id does not clear the failure",
   status(match_figures(apiclus1, right, renamed, attempts = log1)) == "failed" &&
     r99$estimate_result == "reproduced" && r99$se_result == "reproduced")

other_weight <- vignette
other_weight$weight <- "another"
w <- match_figures(apiclus1, right, other_weight)
ok("a different weight column is refused as not comparable",
   status(w) == "not_attempted" && grepl("different weight column", w$refused) &&
     is.na(w$our_estimate) &&
     grepl("1 published figure entered and could not be compared", match_sentence(w)))

high <- figure("high", list(variable = "api00", stat = "mean", domain = list(
  list(var = "stype", op = "==", value = "H"))), "618.6", "38.0")
h <- match_figures(apiclus1, right, high)
seen <- paste(c(unlist(lapply(h, as.character)), match_sentence(h),
                unlist(match_attempt(h, right))), collapse = " ")
ok("the high-school group is refused, with the reason",
   status(h) == "not_attempted" && grepl("held back: too few cases", h$refused))
ok("and our value and SE appear nowhere",
   is.na(h$our_estimate) && is.na(h$our_se) && is.na(h$our_status) &&
     is.null(match_attempt(h, right)) &&
     !grepl("618[.]5|38[.]0[0-9]{2}", paste(seen, collapse = " ")))
failed_high <- list(list(failed = tibble(key = h$key, component = "estimate")))
ok("a figure that has failed stays failed even when it is now refused",
   status(match_figures(apiclus1, right, high, attempts = failed_high)) == "failed")

ok("a percent and a value unit both work",
   {
     share <- list(variable = "stype", stat = "proportion",
                   event = list(op = "==", value = "E"))
     pct <- match_figures(apiclus1, right, figure("p", share, "79", unit = "percent"))
     val <- match_figures(apiclus1, right, figure("v", share, "0.79"))
     pct$estimate_result == "reproduced" && val$estimate_result == "reproduced" &&
       abs(pct$our_estimate - 100 * val$our_estimate) < 1e-9 &&
       status(pct) == "matched_estimates_only"
   })

meals <- figure("meals", list(variable = "meals", stat = "mean"), "50.5",
                unit = "percent")
pm <- match_figures(apiclus1, right, meals)
ok("a mean in percent is refused before comparing, and logs no attempt",
   status(pm) == "not_attempted" && grepl("unit 'value'", pm$refused) &&
     is.na(pm$our_estimate) && is.null(match_attempt(pm, right)))

# --- strata with an fpc ---------------------------------------------------------
# The design without strata also loses the fpc, so its larger SE proves nothing.
strat <- decl_api(cluster = character(), strata = "stype")
s <- match_figures(apistrat, strat, figure("s", list(variable = "api00", stat = "mean"),
                                           "662.29", "9.4"))
ok("apistrat: SE 9.4 does not rule out missing strata when only the lost fpc differs",
   s$se_result == "reproduced" && s$also_without_strata == "could not be tested" &&
     s$also_without_fpc == "no")
ok("and the sentence does not say it rules them out",
   !grepl("rule out [^.]*missing strata", sub("could not be tested whether[^.]*[.]", "",
                                             match_sentence(s))) &&
     grepl("could not be tested whether they rule out [^.]*missing strata",
           match_sentence(s)))

# --- choices, limits and ids --------------------------------------------------
none <- match_figures(apiclus1, right, NULL, choice = "none_exists")
looked <- match_figures(apiclus1, right, NULL, choice = "did_not_look")
ok("the two empty choices give their status and sentence",
   status(none) == "no_published_figure" && status(looked) == "not_attempted" &&
     grepl("No published figure was found", match_sentence(none)) &&
     grepl("No published figure was looked for", match_sentence(looked)))
ok("and neither is available once a figure has failed",
   status(match_figures(apiclus1, right, NULL, "none_exists", log1)) == "failed" &&
     status(match_figures(apiclus1, right, NULL, "did_not_look", log1)) == "failed")
ok_error("'figures' with none typed is not complete",
         match_figures(apiclus1, right, NULL), "at least one")
ok_error("four figures are too many",
         match_figures(apiclus1, right, bind_rows(vignette, vignette, vignette, vignette)),
         "up to 3")
withdrawn <- vignette
withdrawn$withdrawn <- "TRUE"
ok_error("a withdrawal needs a listed reason",
         match_figures(apiclus1, right, withdrawn), "reason")
withdrawn$reason <- "I cannot explain it"
ok("a figure that never failed cannot be withdrawn",
   status(match_figures(apiclus1, right, withdrawn)) == "matched")
at_once <- match_figures(apiclus1, no_clusters, withdrawn)
ok("a miss withdrawn at once still goes on record",
   status(at_once) == "not_reproduced" && length(keep_attempt(list(), at_once,
                                                               no_clusters)) == 1)
ok("match_id changes with a figure, a withdrawal or the choice, not with column types",
   match_id(vignette) == match_id(vignette) && match_id(vignette) != match_id(jack) &&
     match_id(vignette) != match_id(withdrawn) &&
     match_id(vignette) != match_id(vignette, "none_exists") &&
     attr(m, "match_id") == match_id(vignette))

# --- NHANES -------------------------------------------------------------------
nhanes_file <- nhanes_path()
if (!is.null(nhanes_file) && file.exists("tests/fixtures/nhanes/published.csv")) {
  nhanes <- survey_read(nhanes_file)
  nhanes$crossed <- paste(nhanes$SDMVSTRA, nhanes$SDMVPSU)
  decl_nh <- function(...) {
    decl_new(sampling = "probability", weight = "WTMEC2YR", weight_sums_to = "population",
             ...)
  }
  full <- decl_nh(strata = "SDMVSTRA", cluster = "SDMVPSU", nest = TRUE)
  figures <- read_figures("tests/fixtures/nhanes/published.csv")
  # Match takes three figures at a time.
  all_cells <- function(decl) {
    map(split(seq_len(nrow(figures)), (seq_len(nrow(figures)) - 1) %/% 3), function(i) {
      match_figures(nhanes, decl, figures[i, ])
    })
  }
  found <- all_cells(full)
  cells <- bind_rows(found)
  ok("NHANES: all 18 cells are reproduced, estimate and SE",
     nrow(cells) == 18 && all(cells$estimate_result == "reproduced") &&
       all(cells$se_result == "reproduced") && all(map_chr(found, status) == "matched"))
  cat("    of 18, would also be reproduced without clusters:",
      sum(cells$also_without_clusters == "yes"), "; without strata:",
      sum(cells$also_without_strata == "yes"), "\n")

  only <- list(weight_only_reason = "test")
  by_user <- list(weight_only_reason = "user")
  wrong_designs <- list(
    "weight only" = decl_nh(answers = only, evidence = by_user),
    "no clusters" = decl_nh(strata = "SDMVSTRA"),
    "no strata, cluster ids crossed with strata" = decl_nh(cluster = "crossed"))
  counts <- design_counts(nhanes, wrong_designs[[3]])
  ok("the design without strata has 30 clusters and 29 df",
     counts$n_clusters == 30 && counts$df == 29)
  iwalk(wrong_designs, function(decl, name) {
    failing <- sum(bind_rows(all_cells(decl))$se_result == "not reproduced")
    ok(paste0("NHANES ", name, ": ", failing, " of 18 SEs fail (at least 15)"),
       failing >= 15)
  })

  adjusted <- read_figures("tests/fixtures/nhanes/age_adjusted.csv")
  a <- match_figures(nhanes, full, adjusted)
  ok("the age-adjusted 12.4 (0.86) for adults 20 and over fails",
     status(a) == "failed" && a$estimate_result == "not reproduced")
  log_nh <- keep_attempt(list(), a, full)
  adjusted$withdrawn <- "TRUE"
  adjusted$reason <- "different definition"
  b <- match_figures(nhanes, full, adjusted, attempts = log_nh)
  ok("withdrawn with 'different definition' gives not_reproduced",
     status(b) == "not_reproduced" && b$withdrawn &&
       grepl("1 published figure tried and not reproduced [(]different definition",
             match_sentence(b, log_nh)))
  gone <- match_figures(nhanes, full, adjusted[0, ], attempts = log_nh)
  none_nh <- match_figures(nhanes, full, NULL, "none_exists", log_nh)
  ok("deleting it instead keeps the attempt and does not give no_published_figure",
     length(log_nh) == 1 && status(gone) == "failed" && status(none_nh) == "failed")
} else {
  cat("SKIPPED: the NHANES checks\n")
}

cat("All checks passed.\n")
