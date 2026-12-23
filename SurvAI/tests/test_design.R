# test_design.R: the declaration, the verifying of documented counts, R's checks
# and the design object. No model is called. From inside Surv_estimatoR/:
#   Rscript --no-init-file tests/test_design.R

source("tests/load.R")
data(api, package = "survey")

fired <- function(found, check, action = "STOP") {
  any(found$check == check & found$action == action)
}
open_stops <- function(found) found$check[found$action == "STOP"]
builds <- function(data, decl) inherits(design_build(data, decl), "survey.design2")
refused <- function(data, decl) {
  tryCatch({
    design_build(data, decl)
    FALSE
  }, error = function(e) grepl("cannot be built", conditionMessage(e)))
}
said <- function(found, check) paste(found$card[found$check == check], collapse = " ")

base <- function(...) {
  given <- list(...)
  defaults <- list(sampling = "probability", weight = "pw", weight_sums_to = "population")
  do.call(decl_new, c(given, defaults[setdiff(names(defaults), names(given))]))
}
strat <- function(...) base(strata = "stype", fpc = "fpc", variance_method = "taylor_fpc", ...)
clus1 <- function(..., answers = list(all_taken = "yes"), evidence = list(all_taken = "user")) {
  base(cluster = "dnum", fpc = "fpc", variance_method = "taylor_fpc",
       answers = answers, evidence = evidence, ...)
}
clus2 <- function(...) {
  base(cluster = c("dnum", "snum"), fpc = c("fpc1", "fpc2"), variance_method = "taylor_fpc", ...)
}

# --- right designs ----------------------------------------------------------
right <- list(apistrat = list(apistrat, strat()), apiclus1 = list(apiclus1, clus1()),
              apiclus2 = list(apiclus2, clus2()))
walk(names(right), function(name) {
  data <- right[[name]][[1]]
  decl <- right[[name]][[2]]
  ok(paste(name, "leaves no open STOP"), !length(open_stops(design_checks(data, decl))))
  ok(paste(name, "builds and keeps every row"),
     nrow(design_build(data, decl)$variables) == nrow(data))
})
direct <- list(
  apistrat = survey::svydesign(id = ~1, strata = ~stype, weights = ~pw, data = apistrat,
                               fpc = ~fpc),
  apiclus1 = survey::svydesign(id = ~dnum, weights = ~pw, data = apiclus1, fpc = ~fpc),
  apiclus2 = survey::svydesign(id = ~dnum + snum, weights = ~pw, data = apiclus2,
                               fpc = ~fpc1 + fpc2))
ok("each built design gives survey's own mean, SE and degrees of freedom",
   all(map_lgl(names(direct), function(name) {
     ours <- design_build(right[[name]][[1]], right[[name]][[2]])
     figures <- function(d) {
       m <- survey::svymean(~api00, d)
       c(stats::coef(m), survey::SE(m), survey::degf(d))
     }
     isTRUE(all.equal(unname(figures(ours)), unname(figures(direct[[name]]))))
   })))
ok("apiclus1: F4 is shown as CLEARED", fired(design_checks(apiclus1, clus1()), "F4", "CLEARED"))
ok("apiclus2: the last stage is single schools, so F4 does not fire",
   !any(design_checks(apiclus2, clus2())$check == "F4"))

nhanes_decl <- function(documented = list(), evidence = list(), ...) {
  decl_new(sampling = "probability", weight = "WTMEC2YR", weight_sums_to = "population",
           strata = "SDMVSTRA", cluster = "SDMVPSU", nest = TRUE, documented = documented,
           evidence = evidence, ...)
}
nhanes_file <- nhanes_path()
if (!is.null(nhanes_file)) {
  nhanes <- survey_read(nhanes_file)
  decl <- nhanes_decl(documented = list(n_cases = 9544, n_strata = 15, n_clusters = 30),
                      evidence = list(n_cases = "user", n_strata = "user", n_clusters = "user"))
  found <- design_checks(nhanes, decl)
  ok("NHANES: no open STOP, and every count agrees",
     !length(open_stops(found)) && !any(found$check == "C1"))
  counts <- design_counts(nhanes, decl)
  design <- design_build(nhanes, decl)
  ok("NHANES: 9,544 cases, 15 strata, 30 clusters, 15 degrees of freedom",
     counts$n_cases == 9544 && counts$n_strata == 15 && counts$n_clusters == 30 &&
       counts$df == 15 && survey::degf(design) == 15)
  ok("NHANES: rows with weight zero are kept", nrow(design$variables) == nrow(nhanes) &&
       nrow(nhanes) > counts$n_cases)
  crossed <- nhanes_decl()
  crossed$nest <- FALSE
  found <- design_checks(nhanes, crossed)
  ok("S2: NHANES cluster codes repeat across strata, so nest FALSE stops",
     fired(found, "S2") && refused(nhanes, crossed))
  ok("S2: and nest TRUE clears it",
     !any(design_checks(nhanes, nhanes_decl())$check == "S2"))
}

# --- cleared and not cleared ------------------------------------------------
without <- clus1(answers = list(), evidence = list())
ok("F4: apiclus1 without all_taken stops",
   fired(design_checks(apiclus1, without), "F4") && refused(apiclus1, without))
no <- clus1(answers = list(all_taken = "no"))
ok("F4: all_taken 'no' stops too", refused(apiclus1, no))
ok("F4: with all_taken 'yes' it builds", builds(apiclus1, clus1()))

weight_only <- base()
found <- design_checks(apistrat, weight_only)
ok("A1: unequal weights and nothing else stops without a reason",
   fired(found, "A1") && refused(apistrat, weight_only))
reasoned <- base(answers = list(weight_only_reason = "The producer says so."),
                 evidence = list(weight_only_reason = "user"))
found <- design_checks(apistrat, reasoned)
ok("A1: with a reason it builds and the finding stays as CLEARED",
   fired(found, "A1", "CLEARED") && builds(apistrat, reasoned))
equal <- base()
ok("A1: equal weights with the clusters left out stops as well",
   fired(design_checks(apiclus1, equal), "A1") &&
     fired(design_checks(apiclus1, base(answers = list(no_design_documented = "yes"))), "A1"))

off <- function(...) strat(documented = list(n_cases = 210, n_strata = 3, n_clusters = 200), ...)
found <- design_checks(apistrat, off())
ok("C1: a difference without a reason stops", fired(found, "C1") && refused(apistrat, off()))
ok("C1: the card gives both figures",
   grepl("210 cases", said(found, "C1")) && grepl("200", said(found, "C1")))
by_user <- off(answers = list(count_difference_reason = "Public file leaves cases out."),
               evidence = list(count_difference_reason = "user"))
ok("C1: the user's reason clears it",
   fired(design_checks(apistrat, by_user), "C1", "CLEARED") && builds(apistrat, by_user))
by_chunk <- off(answers = list(count_difference_reason = "Public file leaves cases out."),
                evidence = list(count_difference_reason = "c1"))
ok("C1: a reason whose evidence is a chunk does not clear it",
   fired(design_checks(apistrat, by_chunk), "C1") && refused(apistrat, by_chunk))
ok("C1: strata and clusters are compared too", {
  one <- clus1(documented = list(n_cases = 183, n_strata = 3, n_clusters = 40))
  found <- design_checks(apiclus1, one)
  sum(found$check == "C1" & found$action == "STOP") == 2
})

# --- documented counts are checked ------------------------------------------
chunks <- tibble::tibble(
  chunk_id = c("c1", "c2", "c3", "c4"),
  text = c("The file holds 9,544 examined persons.", "In all, 9544.",
           "Strata: 15; units: 30. Response was 9,5441 or 19,544 or 954.4 in WT954.",
           "Every person in the cluster was taken."))
one_count <- function(n, chunk) {
  decl_verify(decl_new(documented = list(n_cases = n), evidence = list(n_cases = chunk)), chunks)
}
ok("a count is found as '9,544' and as '9544'",
   one_count(9544, "c1")$documented$n_cases == 9544 &&
     one_count(9544, "c2")$documented$n_cases == 9544)
ok("954 is not found in '9544' or '9,544'",
   is.na(one_count(954, "c2")$documented$n_cases) && is.na(one_count(954, "c1")$documented$n_cases))
ok("nor inside longer numbers, decimals or names",
   all(map_lgl(c(954, 9, 544), function(n) is.na(one_count(n, "c3")$documented$n_cases))))
ok("a number before a full stop or a semicolon is found",
   one_count(15, "c3")$documented$n_cases == 15 && one_count(30, "c3")$documented$n_cases == 30)
invented <- decl_verify(
  strat(documented = list(n_cases = 200, n_strata = 3, n_clusters = 200),
        evidence = list(n_cases = "c1", n_strata = "nowhere")), chunks)
ok("invented and unsourced counts become NA and are listed",
   all(is.na(unlist(invented$documented))) &&
     setequal(invented$dropped, c("n_cases", "n_strata", "n_clusters")))
found <- design_checks(apistrat, invented)
ok("an invented count gives the 'not compared' WARN, naming which",
   fired(found, "C1", "WARN") && !fired(found, "C1") &&
     grepl("not compared: cases, strata, clusters", said(found, "C1")))
partly <- strat(documented = list(n_cases = 200, n_strata = 3))
found <- design_checks(apistrat, partly)
ok("a missing count gives the same WARN",
   fired(found, "C1", "WARN") && grepl("not compared: clusters.", said(found, "C1"), fixed = TRUE))
by_user_count <- decl_verify(decl_new(documented = list(n_cases = 7),
                                      evidence = list(n_cases = "user")), chunks)
ok("a count from the user is kept", by_user_count$documented$n_cases == 7)
taken <- function(cited) {
  decl_verify(clus1(answers = list(all_taken = "yes", no_design_documented = "yes"),
                    evidence = list(all_taken = cited, no_design_documented = cited)), chunks)
}
ok("all_taken and no_design_documented need a chunk that exists, or the user",
   taken("c4")$answers$all_taken == "yes" && taken("user")$answers$all_taken == "yes" &&
     taken("c99")$answers$all_taken == "not_known" &&
     taken("c99")$answers$no_design_documented == "not_known" &&
     refused(apiclus1, taken("c99")))
verified <- decl_verify(off(answers = list(count_difference_reason = "x",
                                           weight_only_reason = "y"),
                            evidence = list(count_difference_reason = "c1",
                                            weight_only_reason = "c99")), chunks)
ok("decl_verify() drops reasons without a right source",
   is.null(verified$answers$count_difference_reason) &&
     is.null(verified$answers$weight_only_reason))

# --- planted faults ---------------------------------------------------------
plant <- function(data, column, rows, value) {
  data[[column]][rows] <- value
  data
}
checks <- function(data, decl = strat()) design_checks(data, decl)

bad <- plant(apistrat, "pw", 1:12, NA)
ok("W1: a missing weight stops", fired(checks(bad), "W1") && refused(bad, strat()))
bad <- plant(apistrat, "pw", 1, -1)
ok("W2: a negative weight stops", fired(checks(bad), "W2") && refused(bad, strat()))
bad <- apistrat
bad$pw <- as.character(bad$pw)
ok("W4: a text weight stops", fired(checks(bad), "W4") && refused(bad, strat()))
bad <- plant(apistrat, "pw", 1:2, 0)
ok("W3: zero weights warn, and the design still builds",
   fired(checks(bad), "W3", "WARN") && builds(bad, strat()) &&
     nrow(design_build(bad, strat())$variables) == nrow(bad))
bad <- plant(apistrat, "pw", apistrat$stype == "H", 0)
ok("W3: a whole stratum at zero is said", grepl("whole stratum", said(checks(bad), "W3")))
bad <- apistrat
bad$pw <- bad$pw / sum(bad$pw) * nrow(bad)
ok("W5: weights that add to the sample size, declared population, stop", fired(checks(bad), "W5"))
ok("W6: equal weights warn", fired(design_checks(apiclus1, clus1()), "W6", "WARN"))
bad <- plant(apiclus1, "dnum", 3, NA)
ok("S1: a missing cluster code stops",
   fired(checks(bad, clus1()), "S1") && refused(bad, clus1()))
bad <- plant(apistrat, "stype", 3, NA)
ok("S1: a missing stratum code stops", fired(checks(bad), "S1"))
bad <- apiclus1
bad$half <- rep(c("a", "b"), length.out = nrow(bad))
crossed <- clus1(strata = "half")
nested <- clus1(strata = "half", nest = TRUE)
ok("S2: cluster codes repeated across strata stop with nest FALSE, not with TRUE",
   fired(checks(bad, crossed), "S2") && !any(checks(bad, nested)$check == "S2"))
bad <- apistrat[apistrat$stype != "H" | !duplicated(apistrat$stype), ]
ok("S3: a stratum with one case stops", fired(checks(bad), "S3") && refused(bad, strat()))
bad <- apiclus1[1:11, ]
bad <- bad[bad$dnum == bad$dnum[1], ]
ok("S3: a file with one cluster stops", fired(checks(bad, clus1()), "S3"))
bad <- apiclus2
bad$snum[bad$dnum == unique(bad$dnum)[2]][1] <- bad$snum[1]
ok("S4: a later unit inside two earlier units stops",
   fired(checks(bad, clus2()), "S4") && refused(bad, clus2()))
bad <- apistrat
bad$fpc <- as.numeric(table(bad$stype)[as.character(bad$stype)]) - 1
ok("F1: a population below the sample stops", fired(checks(bad), "F1") && refused(bad, strat()))
bad <- plant(apistrat, "fpc", apistrat$stype == "H", 0.5)
ok("F1: sizes mixed with fractions stop", fired(checks(bad), "F1"))
bad <- plant(apistrat, "fpc", 1, apistrat$fpc[1] + 5)
ok("F2: a size that varies inside a stratum stops",
   fired(checks(bad), "F2") && refused(bad, strat()))
one_stage <- base(cluster = c("dnum", "snum"), fpc = "fpc1", variance_method = "taylor_fpc")
ok("F3: sizes for fewer stages than declared stop", fired(checks(apiclus2, one_stage), "F3"))
bad <- plant(apistrat, "fpc", 2, NA)
ok("F3: a missing size stops", fired(checks(bad), "F3"))
ok("W1: no weight column at all stops", fired(checks(apistrat, strat(weight = NULL)), "W1"))
ok("a column that is not there stops",
   fired(checks(apistrat, strat(weight = "nope")), "COL"))

# --- refusals of this slice -------------------------------------------------
ok("a nonprobability sample, 'not_known' selection and replicate weights are refused in words",
   all(map_lgl(list(strat(sampling = "nonprobability"), strat(sampling = "not_known"),
                    strat(replicate_weights = TRUE)),
               function(d) fired(checks(apistrat, d), "SCOPE") && refused(apistrat, d))))
ok("a variance method that does not fit the fpc is refused",
   fired(checks(apistrat, base(strata = "stype", fpc = "fpc")), "SCOPE") &&
     fired(checks(apistrat, base(strata = "stype", variance_method = "taylor_fpc")), "SCOPE"))
ok("more stratum columns than stages are refused, not ignored",
   fired(checks(apistrat, base(strata = c("stype", "sch.wide"))), "SCOPE"))
ok_error("decl_new() refuses an unknown answer",
         decl_new(answers = list(all_taken = "maybe")), "must be one of")
ok_error("decl_new() refuses an unknown entry", decl_new(documented = list(n_case = 1)),
         "unknown entry")
ok("S5: a misspelt svydesign() argument is found",
   identical(design_unknown_arguments(c("ids", "stratum", "calibration.formula")),
             c("stratum", "calibration.formula")))

# --- what gets out ----------------------------------------------------------
secret <- apistrat
secret$region <- "ZZCODE77"
secret$region[1] <- "QQCODE88"
found <- design_checks(secret, base(strata = "region"))
ok("S3: the card may name the stratum", grepl("QQCODE88", said(found, "S3")))
bad <- apiclus2
bad$dnum <- paste0("DIST", bad$dnum)
bad$snum <- paste0("SCH", bad$snum)
bad$snum[bad$dnum == unique(bad$dnum)[2]][1] <- bad$snum[1]
chat <- c(found$chat, design_checks(bad, clus2())$chat)
ok("chat messages hold no codes", !any(grepl("CODE|DIST[0-9]|SCH[0-9]", chat)))
few <- design_checks(plant(apistrat, "pw", 1:3, -1), strat())
many <- design_checks(plant(apistrat, "pw", 1:12, -1), strat())
ok("chat gives a count only when it is at least 10",
   !grepl("3", few$chat[few$check == "W2"]) && grepl("12", many$chat[many$check == "W2"]))
message <- tryCatch(design_build(bad, clus2()), error = function(e) conditionMessage(e))
ok("design_build()'s error names checks only", !grepl("DIST|SCH[0-9]", message))
before <- options(survey.lonely.psu = "adjust")
invisible(design_build(apistrat, strat()))
ok("the lonely-PSU option is restored", getOption("survey.lonely.psu") == "adjust")
options(before)
printed <- capture.output(print(design_build(apistrat, strat())))
ok("the design's stored call holds no data", sum(nchar(printed)) < 500)

# --- identity ---------------------------------------------------------------
start <- strat(documented = list(n_cases = 200))
changed <- list(
  sampling = strat(sampling = "not_known", documented = list(n_cases = 200)),
  weight = strat(weight = "api00", documented = list(n_cases = 200)),
  weight_sums_to = strat(weight_sums_to = "other", documented = list(n_cases = 200)),
  strata = base(strata = "sch.wide", fpc = "fpc", variance_method = "taylor_fpc",
                documented = list(n_cases = 200)),
  cluster = strat(cluster = "dnum", documented = list(n_cases = 200)),
  nest = strat(nest = TRUE, documented = list(n_cases = 200)),
  fpc = base(strata = "stype", fpc = "api00", variance_method = "taylor_fpc",
             documented = list(n_cases = 200)),
  replicate_weights = strat(replicate_weights = TRUE, documented = list(n_cases = 200)),
  variance_method = base(strata = "stype", fpc = "fpc", documented = list(n_cases = 200)),
  n_cases = strat(documented = list(n_cases = 201)),
  n_strata = strat(documented = list(n_cases = 200, n_strata = 3)),
  n_clusters = strat(documented = list(n_cases = 200, n_clusters = 3)),
  all_taken = strat(documented = list(n_cases = 200), answers = list(all_taken = "yes")),
  no_design_documented = strat(documented = list(n_cases = 200),
                               answers = list(no_design_documented = "yes")))
ids <- map_chr(changed, "design_id")
ok("the design id changes with every statistical field",
   !any(ids == start$design_id) && !anyDuplicated(ids))
same <- strat(documented = list(n_cases = 200L),
              answers = list(weight_only_reason = "a", count_difference_reason = "b"),
              evidence = list(n_cases = "c1"), passages = "p1", report_chunks = "c1",
              reasons = "because", questions = list(list(id = "q", explain = "e", ask = "a")))
ok("not with reasons, evidence or passages", same$design_id == start$design_id)
ok("the id has the stated form and design_id() gives it",
   grepl("^d-[0-9a-f]{10}$", start$design_id) && design_id(start) == start$design_id)

cat("All checks passed.\n")
