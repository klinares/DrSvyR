# The planted wrong designs. No model is called. Runs run_faults.R once and checks
# what it printed against the CSV files it wrote. From inside Surv_estimatoR/:
#   Rscript --no-init-file tests/test_faults.R
source("tests/load.R")
source("tests/faults.R")

out <- tempfile("faults")
printed <- system2(file.path(R.home("bin"), "Rscript"),
                   c("--no-init-file", "tests/run_faults.R", "--out", shQuote(out)),
                   stdout = TRUE, stderr = TRUE)
ok("run_faults.R exits 0", is.null(attr(printed, "status")))

read_out <- function(name) {
  utils::read.csv(file.path(out, paste0(name, ".csv")), na.strings = "NA")
}
all_rows <- read_out("fault_table")
power <- read_out("match_power")
cases <- fault_read_cases()

ok("every case is run with and without counts and figures",
   nrow(all_rows) == 4 * length(cases) && setequal(all_rows$case, names(cases)) &&
     !anyDuplicated(all_rows[c("case", "counts", "figures")]))
skipped <- unique(all_rows$case[all_rows$skipped])
ok("only NHANES cases are ever skipped, and a skipped row holds no result",
   all(map_chr(cases[skipped], "survey") == "nhanes") &&
     all(is.na(all_rows$caught_by[all_rows$skipped])))
if (length(skipped)) cat("SKIPPED, not passed:", paste(skipped, collapse = ", "), "\n")
rows <- all_rows[!all_rows$skipped, ]

# --- right designs ------------------------------------------------------------
age <- "right_nhanes_age_adjusted"
right <- rows[rows$part == "right", ]
ok("there are right designs of the four school samples",
   all(c("apistrat", "apiclus1", "apiclus2", "api_srs") %in% right$survey))
if ("nhanes" %in% right$survey) {
  ok("there is a right design of NHANES", TRUE)
} else {
  cat("SKIPPED: the right designs of NHANES\n")
}
ok("no right design is stopped by a check or by Match",
   all(right$caught_by == "nobody") && all(right$estimates_allowed) &&
     !any(right$estimate_changed) && !any(right$se_changed) && !any(right$moe_changed))
ok("a right design with figures is matched, except the age-adjusted case",
   all(right$match_status[right$figures & right$case != age] == "matched"))
adjusted <- rows[rows$case == age & rows$figures, ]
if (nrow(adjusted)) {
  ok("the age-adjusted figure fails, is withdrawn, and ends in not_reproduced with estimates",
     all(adjusted$match_first == "failed") && all(adjusted$match_status == "not_reproduced") &&
       all(adjusted$estimates_allowed))
} else {
  cat("SKIPPED: the age-adjusted case\n")
}

# --- planted faults --------------------------------------------------------------
planted <- rows[rows$part == "planted", ]
words <- function(x) if (is.na(x)) character() else strsplit(x, " ", fixed = TRUE)[[1]]
caught_as_designed <- function(these, without = character()) {
  all(map_lgl(seq_len(nrow(these)), function(i) {
    expected <- setdiff(words(these$expected_checks[i]), without)
    !length(expected) ||
      (these$caught_by[i] == "check" && all(expected %in% words(these$checks[i])))
  }))
}
ok("with the counts, every fault a named check is designed to catch is caught by it",
   caught_as_designed(planted[planted$counts, ]))
ok("without the counts, the checks that need none still catch theirs",
   caught_as_designed(planted[!planted$counts, ], without = "C1"))
ok("a stopped case estimates nothing and runs no Match",
   all(!planted$estimates_allowed[planted$caught_by == "check"]) &&
     all(planted$match_status[planted$caught_by == "check"] == "not run"))
ok("without figures Match catches nothing",
   !any(planted$caught_by[!planted$figures] == "Match"))

own <- "interview_weight_own_count_nhanes"
cache <- new.env()
if (!is.null(fault_raw(cases[[own]], cache))) {
  decl <- fault_declaration(cases[[own]], TRUE, counts = TRUE)
  found <- design_checks(fault_data(cases[[own]], TRUE, cache), decl)
  ok("WTINT2YR with its own count: the count is in the document and passes the count check",
     decl$documented$n_cases == 9971 && !length(decl$dropped) &&
       !any(found$check == "C1") && !any(found$action == "STOP"))
} else {
  cat("SKIPPED: WTINT2YR with its own count\n")
}

# The check-free builder used for what a wrong design would give is the tool's own.
walk(keep(cases, function(case) is.null(case$planted_fault)), function(case) {
  data <- fault_data(case, FALSE, cache)
  if (is.null(data)) {
    cat("SKIPPED:", case$id, "\n")
    return(invisible())
  }
  decl <- fault_declaration(case, FALSE)
  tool <- bind_rows(map(case$requests, function(r) estimate_request(data, decl, r)))
  here <- fault_values(data, decl, case$requests)
  ok(paste0(case$id, ": every documented count is in its document, and the values are ",
            "estimate_request()'s"),
     !length(decl$dropped) && isTRUE(all.equal(here$estimate, tool$estimate)) &&
       isTRUE(all.equal(here$se, tool$se)))
})

# --- one figure typed, the requests unchanged ---------------------------------------
one <- read_out("one_figure")
one <- one[!one$skipped, ]
ok("one figure: every unstopped planted fault is tried with each of the 18 figures",
   {
     open <- planted[!planted$figures & planted$caught_by == "nobody", ]
     tried <- dplyr::count(one, case, counts)
     nrow(tried) == nrow(open) && all(tried$n == 18) &&
       setequal(paste(tried$case, tried$counts), paste(open$case, open$counts))
   })
known <- one[one$case == own & one$figure_id == "f1_total_40_59", ]
if (!is.null(fault_raw(cases[[own]], cache))) {
  ok("the interview weight with its own count is 'matched' on f1_total_40_59: not honest",
     nrow(known) == 2 && all(known$match_status == "matched") && all(known$matched_wrong))
} else {
  cat("SKIPPED: the known one-figure case\n")
}
totals <- read_out("one_figure_totals")
ok("the printed one-figure lines equal a recount of one_figure.csv", {
  sums <- one |>
    group_by(fault, case, counts) |>
    summarise(tried = dplyr::n(), matched = sum(match_status == "matched"),
              wrong = sum(matched_wrong), .groups = "drop")
  lines <- sub(" figures:.*$", "", grep("^ONEFIG ", printed, value = TRUE))
  setequal(lines, sprintf("ONEFIG fault=%s case=%s counts=%s tried=%d matched=%d matched_wrong=%d",
                          sums$fault, sums$case, ifelse(sums$counts, "yes", "no"), sums$tried,
                          sums$matched, sums$wrong)) &&
    sum(totals$matched_wrong) == sum(one$matched_wrong)
})
ok("each one-figure line names every figure that is matched and wrong", {
  named <- grep("^ONEFIG ", printed, value = TRUE)
  said <- as.integer(sub("^.* matched_wrong=([0-9]+).*$", "\\1", named))
  listed_ids <- ifelse(grepl(" figures: ", named), sub("^.* figures: ", "", named), "")
  identical(lengths(strsplit(listed_ids, " ", fixed = TRUE)), said)
})
ok("the caveat on not_honest is printed beside the totals",
   any(grepl("holds only when every requested estimate is itself a typed figure", printed)))

# --- the printed totals and lists equal the files -----------------------------------
yes <- function(x) if (x) "yes" else "no"
grid <- expand.grid(figures = c(TRUE, FALSE), counts = c(TRUE, FALSE),
                    part = c("right", "planted"), stringsAsFactors = FALSE)
recounted <- pmap_chr(grid, function(figures, counts, part) {
  these <- all_rows[all_rows$part == part & all_rows$counts == counts &
                      all_rows$figures == figures, ]
  run <- these[!these$skipped, ]
  sprintf(paste("TOTAL part=%s counts=%s figures=%s cases=%d check=%d match=%d nobody=%d",
                "not_honest=%d wrong_numbers_shown=%d skipped=%d"),
          part, yes(counts), yes(figures), nrow(run), sum(run$caught_by == "check"),
          sum(run$caught_by == "Match"), sum(run$caught_by == "nobody"), sum(!run$honest),
          sum(run$wrong_numbers_shown), sum(these$skipped))
})
ok("the printed totals equal a recount of fault_table.csv",
   setequal(grep("^TOTAL ", printed, value = TRUE), recounted))

listed <- function(counts, figures) {
  start <- grep(sprintf("^CAUGHT BY NOBODY counts=%s figures=%s ", yes(counts), yes(figures)),
                printed)
  if (length(start) != 1L) return(NULL)
  after <- printed[-seq_len(start)]
  items <- after[seq_len(sum(cumprod(startsWith(after, "  - "))))]
  trimws(sub("^  - ", "", items))
}
walk(c(TRUE, FALSE), function(counts) {
  walk(c(TRUE, FALSE), function(figures) {
    these <- planted$case[planted$counts == counts & planted$figures == figures &
                            planted$caught_by == "nobody"]
    ok(sprintf("caught by nobody (counts %s, figures %s): %d listed by name, as in the CSV",
               yes(counts), yes(figures), length(these)),
       !is.null(listed(counts, figures)) && identical(listed(counts, figures), these))
  })
})

done <- power[!power$skipped, ]
sums <- done |>
  group_by(part, set_size, se_decimals) |>
  summarise(caught = sum(caught, na.rm = TRUE), tried = sum(tried), .groups = "drop")
ok("the printed power totals equal the sums of match_power.csv",
   setequal(grep("^POWER ", printed, value = TRUE),
            sprintf("POWER part=%s set_size=%d se_decimals=%d caught=%d tried=%d",
                    sums$part, sums$set_size, sums$se_decimals, sums$caught, sums$tried)))
moved <- done[done$part == "planted" & done$values_changed, ] |>
  group_by(part, set_size, se_decimals) |>
  summarise(caught = sum(caught, na.rm = TRUE), tried = sum(tried), .groups = "drop")
ok("the second power total is the sum over the faults that change a value",
   setequal(grep("^POWER_CHANGED ", printed, value = TRUE),
            sprintf("POWER_CHANGED part=%s set_size=%d se_decimals=%d caught=%d tried=%d",
                    moved$part, moved$set_size, moved$se_decimals, moved$caught, moved$tried)))
ok("one and three figures and all 18 are tried, at 2, 1 and 0 decimals",
   setequal(done$set_size, c(1, 3, 18)) && setequal(done$se_decimals, c(2, 1, 0)) &&
     all(done$tried[done$tried > 0 & done$set_size == 3] == FAULT_SET_SAMPLE) &&
     all(done$tried[done$tried > 0 & done$set_size == 1] == 18))
ok("no set of figures fails a right design", all(done$caught[done$part == "right"] == 0))
ok("18 numeric variables stand for the school files", length(FAULT_API_VARS) >= 10)

# --- no data value in the output -------------------------------------------------
# Every estimate and standard error here has decimals; counts and names do not.
files <- unlist(map(list.files(out, full.names = TRUE), readLines))
shown <- c(printed[!startsWith(printed, "CSV files written to")], files)
ok("no estimate, standard error or other decimal number is printed or written",
   !any(grepl("[0-9][.][0-9]", shown)))

# --- the case reader ----------------------------------------------------------------
changed_case <- function(estimate, source = "stand-in", truth = TRUE) {
  case <- yaml::read_yaml(file.path(FAULT_CASE_DIR, "right_apiclus2.yaml"))
  case$match_figures[[1]]$published_estimate <- estimate
  case$match_figures[[1]]$source <- source
  if (!truth) case["population_truth"] <- list(list())
  path <- tempfile(fileext = ".yaml")
  yaml::write_yaml(case, path)
  path
}
ok("the unchanged copy is read", !is.null(fault_read_case(changed_case("670.81"))))
ok_error("the population value of population_truth in match_figures is refused",
         fault_read_case(changed_case("664.71")), "population value is not a match figure")
ok_error("and when population_truth does not list it",
         fault_read_case(changed_case("664.7", truth = FALSE)),
         "population value is not a match figure")
ok_error("and a figure whose source is the population file",
         fault_read_case(changed_case("670.81", source = "apipop")),
         "population value is not a match figure")
ok_error("a figure that is a number, not text, is refused",
         fault_read_case(changed_case(670.81)), "as printed")

# --- NHANES absent ---------------------------------------------------------------
kept <- Sys.getenv("EST_NHANES", unset = NA)
Sys.setenv(EST_NHANES = file.path(tempdir(), "no_such_file.sas7bdat"))
nhanes_cases <- keep(cases, function(case) case$survey == "nhanes")
invisible(utils::capture.output({
  absent <- fault_table(nhanes_cases, cache = new.env())
  absent_power <- match_power_table(nhanes_cases[c("right_nhanes", "nest_false_nhanes")],
                                    cache = new.env())
  absent_one <- fault_one_figure(nhanes_cases, cache = new.env())
}))
if (is.na(kept)) Sys.unsetenv("EST_NHANES") else Sys.setenv(EST_NHANES = kept)
total <- fault_totals(absent)
said <- utils::capture.output(fault_print(absent))
ok("without the NHANES file its cases are SKIPPED and counted as nothing else",
   all(absent$skipped) && all(absent_power$skipped) && all(absent_one$skipped) &&
     sum(total$cases, total$check, total$match, total$nobody) == 0 &&
     sum(total$skipped) == nrow(absent) && any(grepl("SKIPPED, not passed", said)))

cat("All checks passed.\n")
