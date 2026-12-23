# The HTML report, from contexts built by hand. No model is called. Run from inside Surv_estimatoR/:
#   Rscript --no-init-file tests/test_report.R
# EST_REPORT_EXAMPLE=<folder> also keeps the reports there, to be looked at.
source("tests/load.R")

data(api, package = "survey")

keep_dir <- Sys.getenv("EST_REPORT_EXAMPLE")
out_dir <- if (nzchar(keep_dir)) keep_dir else tempfile("report")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

# --- a context by hand ---------------------------------------------------------

verdict <- function(decl, data, requests, stage, decision = "approve", ...) {
  given <- list(decision = decision, bias = "Strata follow the report, so no bias is added.",
                variance = "The margin of error is honest for this design.",
                weight_only = "not_applicable",
                issues = tibble(field = character(), problem = character(),
                                consequence = character()),
                cited = character(), stage = stage, design_id = decl$design_id,
                data_id = data_id(data),
                request_hash = if (stage == "results") request_hash(requests) else NA_character_,
                match_id = if (stage == "results") {
                  match_id(NULL, "did_not_look")
                } else {
                  NA_character_
                },
                reviewer = "scripted-reviewer", at = "2026-12-23T01:00:00Z")
  changed <- list(...)
  given[names(changed)] <- changed
  given
}

passages <- tibble(
  passage_id = c("practools/practical_tools_textbook#0001", "course/lecture#0002"),
  title = c("Practical Tools for Designing and Weighting Survey Samples", "Variance lecture"),
  heading_path = c("Chapter 3 > Stratified sampling", "Week 4"),
  ref = library_ref(c("practools/practical_tools_textbook#0001", "course/lecture#0002")),
  kind = c("Textbook", "Lecture notes"),
  pages = c("pp. 41-43", "p. 12"), show_text = c(FALSE, TRUE),
  text = c("BOOKPASSAGETEXT never shown", "LECTUREPASSAGETEXT never shown"))

make_ctx <- function(data, decl, requests, ...) {
  estimates <- bind_rows(map(requests, function(r) {
    apply_report_rules(estimate_request(data, decl, r))
  }))
  ctx <- list(
    data = data, decl = decl, requests = requests, estimates = estimates,
    checks = design_checks(data, decl), match = NULL, attempts = list(),
    verdicts = list(design = verdict(decl, data, requests, "design"),
                    results = verdict(decl, data, requests, "results")),
    passages = passages, log = list(),
    chunks = tibble(chunk_id = "apistrat.md#c002", heading = "Sample", page = NA_integer_),
    store_version = store_version(list(meta = list(exported = as.POSIXct("2026-12-20", tz = "UTC")))),
    data_id = data_id(data), survey_title = "California schools (apistrat)")
  changed <- list(...)
  ctx[names(changed)] <- changed
  if (!is.null(ctx$match)) ctx$verdicts$results$match_id <- attr(ctx$match, "match_id")
  ctx
}

strat_decl <- function(...) {
  given <- list(...)
  defaults <- list(sampling = "probability", weight = "pw", weight_sums_to = "population",
                   strata = "stype", fpc = "fpc", variance_method = "taylor_fpc",
                   documented = list(n_cases = 200, n_strata = 3),
                   evidence = list(n_cases = "apistrat.md#c002", n_strata = "apistrat.md#c002"),
                   report_chunks = "apistrat.md#c002", passages = passages$passage_id,
                   reasons = "Schools were drawn within school type (apistrat.md#c002).")
  do.call(decl_new, c(given, defaults[setdiff(names(defaults), names(given))]))
}

mean_request <- list(id = "r1", variable = "api00", stat = "mean", label = "Mean school score")
share_request <- list(id = "r2", variable = "stype", stat = "proportion",
                      event = list(op = "==", value = "E"), label = "Elementary share")

# --- reading a report ------------------------------------------------------------

write_report <- function(ctx, name) {
  path <- file.path(out_dir, name)
  unlink(path)
  estimator_report(ctx, path)
  path
}
page <- function(path) paste(readLines(path, encoding = "UTF-8", warn = FALSE), collapse = "\n")
# The text a reader sees, plus the alt texts; the images themselves are left out.
seen <- function(path) {
  doc <- xml2::read_html(path, encoding = "UTF-8")
  paste(c(xml2::xml_text(xml2::xml_find_all(doc, "//body//text()")),
          xml2::xml_attr(xml2::xml_find_all(doc, "//img"), "alt")), collapse = " ")
}
# The results tables, each a list of rows of cell texts.
result_tables <- function(path) {
  doc <- xml2::read_html(path, encoding = "UTF-8")
  tables <- xml2::xml_find_all(doc, "//table[.//th[text()='Unweighted n']]")
  map(tables, function(t) {
    map(xml2::xml_find_all(t, "./tbody/tr"), function(r) {
      xml2::xml_text(xml2::xml_find_all(r, "./td"))
    })
  })
}
blocked <- function(ctx) {
  path <- file.path(out_dir, "blocked.html")
  unlink(path)
  message <- tryCatch({
    estimator_report(ctx, path)
    ""
  }, est_report_blocked = function(e) conditionMessage(e))
  if (file.exists(path)) return("")
  message
}

# TRUE when every number of every printed row is the estimate table's, rounded.
table_matches <- function(rows, estimates) {
  percent <- estimates$stat[1] == "proportion"
  digits <- if (percent) 1 else estrep_decimals(estimates$se)
  scale <- if (percent) 100 else 1
  same <- function(text, value) abs(as.numeric(text) - round(scale * value, digits)) < 1e-9
  all(map_lgl(seq_along(rows), function(i) {
    cells <- rows[[i]]
    e <- estimates[i, ]
    if (e$status != "shown") return(length(cells) == 2L)
    ends <- strsplit(cells[4], " to ", fixed = TRUE)[[1]]
    cells[1] == e$group && same(cells[2], e$estimate) && same(cells[3], e$moe) &&
      same(ends[1], e$ci_low) && same(ends[2], e$ci_high) && same(cells[5], e$se) &&
      cells[6] == as.character(e$n) && cells[7] == as.character(e$n_missing)
  }))
}

# --- apistrat -------------------------------------------------------------------

decl <- strat_decl()
ctx <- make_ctx(apistrat, decl, list(mean_request, share_request))
path <- write_report(ctx, "example_apistrat.html")
html <- page(path)
text <- seen(path)

ok("one file: no script, no outside stylesheet, link or image",
   !grepl("<script|<link|@import|url\\(", html) &&
     !grepl("(src|href)=[\"'](?!data:)", html, perl = TRUE) &&
     length(gregexpr("src=\"data:image/png;base64,", html)[[1]]) == 2L)
tables <- result_tables(path)
ok("every number in the results tables equals the estimate table after rounding",
   length(tables) == 2L &&
     table_matches(tables[[1]], filter(ctx$estimates, request_id == "r1")) &&
     table_matches(tables[[2]], filter(ctx$estimates, request_id == "r2")))
ok("the elementary share is 71.4 with a margin of 6.8 points and a standard error of 0",
   tables[[2]][[1]][2] == "71.4" && tables[[2]][[1]][3] == "6.8" && tables[[2]][[1]][5] == "0.0")
ok("the apistrat mean row holds the typed values",
   identical(tables[[1]][[1]][2:6], c("662.3", "18.6", "643.7 to 680.8", "9.4", "200")))
ok("a standard error of 0 on a share is explained",
   grepl(ESTREP_FLAT_SHARE, text, fixed = TRUE))
ok("rounding noise in a standard error does not set the decimals",
   estrep_decimals(c(1e-14, 9.4), c(600, 660)) == 1L && estrep_decimals(c(1e-14, 9.4)) == 1L)
few <- apistrat
few$api00[1:3] <- NA
few_ctx <- make_ctx(few, decl, list(mean_request))
ok("a missing count from 1 to 9 is printed as fewer than 10",
   result_tables(write_report(few_ctx, "few_missing.html"))[[1]][[1]][7] == "fewer than 10")
labels <- map(c("r1", "r2"), function(id) {
  e <- filter(ctx$estimates, request_id == id)
  estrep_chart_data(e, estrep_decimals(e$se))$text
})
ok("the chart labels are the table's estimates, as printed",
   identical(labels[[1]], tables[[1]][[1]][2]) &&
     identical(labels[[2]], paste0(tables[[2]][[1]][2], "%")))
ok("the margin column of a percentage is explained",
   grepl("larger distance to the interval", text))
ok("status line first, and no assumed-design line for a stratified design",
   grepl("<h1>[^<]*</h1>\\s*<h2>Working analysis, not cleared for release</h2>", html) &&
     !grepl(ESTREP_ASSUMED, text, fixed = TRUE) && !grepl("NOT REVIEWED", text))
ok("design id, data id, version and verdict appear",
   grepl(decl$design_id, text, fixed = TRUE) && grepl(data_id(apistrat), text, fixed = TRUE) &&
     grepl(EST_VERSION, text, fixed = TRUE) && grepl("Review of the design: approve", text) &&
     grepl("Review of the results: approve", text) && grepl("On variance:", text))
ok("the store version row is filled with an unversioned export",
   grepl("unversioned export of 2026-12-20", text, fixed = TRUE))
ok("a passage is named by ref, kind and pages only: no text, title, heading or id",
   !grepl("PASSAGETEXT", html) &&
     grepl(paste0(passages$ref[1], ": Textbook, pp. 41-43 (reference only)"), text, fixed = TRUE) &&
     grepl(paste0(passages$ref[2], ": Lecture notes, p. 12"), text, fixed = TRUE) &&
     !grepl("Practical Tools for Designing|Variance lecture|Chapter 3|Week 4|practools/|course/lecture",
            text))
ok("counts in the document: compared and not given",
   grepl("Strata: compared; the document gives 3, the declared design 3", text) &&
     grepl("First-stage clusters: not given in the document", text))
ok("no count of clusters and no figure: the report says nothing could find a missing cluster",
   grepl(ESTREP_NO_DETECTION, text, fixed = TRUE))

# --- apiclus1 by school type: held rows ------------------------------------------

clus_decl <- decl_new(sampling = "probability", weight = "pw", weight_sums_to = "population",
                      cluster = "dnum", fpc = "fpc", variance_method = "taylor_fpc",
                      documented = list(n_clusters = 99), answers = list(all_taken = "yes"),
                      evidence = list(all_taken = "user"))
clus_decl$dropped <- "n_cases"
by_type <- list(id = "r3", variable = "api00", stat = "mean", by = "stype",
                label = "Mean school score by school type")
# The documented count differs on purpose only where a test needs it.
clus_decl$documented$n_clusters <- NA_real_
clus_decl$design_id <- design_id(clus_decl)
clus <- make_ctx(apiclus1, clus_decl, list(by_type),
                 survey_title = "California schools (apiclus1)", chunks = NULL)
path <- write_report(clus, "example_apiclus1_by_type.html")
text <- seen(path)
rows <- result_tables(path)[[1]]
raw <- estimate_request(apiclus1, clus_decl, by_type)
held <- clus$estimates$group[clus$estimates$status == "held"]
ok("a report grouped by stype is written, with rows both shown and held",
   length(rows) == 3L && length(held) >= 1L && any(clus$estimates$status == "shown") &&
     table_matches(rows, clus$estimates))
ok("a held row shows its reason", all(map_lgl(rows[map_lgl(rows, function(r) r[1] %in% held)],
                                              function(r) grepl("^Held back: too few", r[2]))))
# Every way a held number could be printed: as the table prints its column, and with 0, 1 and 2
# decimals; a share is searched in percent. A form that equals a number the report prints
# legitimately (a shown row's cell, a count) is left out, because it cannot tell the two apart.
held_forms <- function(raw, clus) {
  percent <- raw$stat[1] == "proportion"
  shown <- clus$estimates[clus$estimates$status == "shown", ]
  digits <- if (percent) 1L else estrep_decimals(shown$se, shown$estimate)
  fields <- c("estimate", "se", "ci_low", "ci_high", "moe")
  values <- unlist(map(fields, function(f) {
    raw[[f]][!raw$group %in% shown$group] * if (percent) 100 else 1
  }))
  forms <- unlist(map(unique(c(digits, 0L, 1L, 2L)), function(d) estrep_num(values, d)))
  legitimate <- c(unlist(map(fields, function(f) estrep_format(shown, f, digits))),
                  as.character(c(shown$n, shown$n_missing)), "95", "100", "10", "0", "0.0")
  setdiff(unique(forms), legitimate)
}
# The forms found in a text. Dates and times are removed first.
found_forms <- function(text, forms) {
  text <- gsub("[0-9]{4}-[0-9]{2}-[0-9]{2}([ T][0-9:]{8}(Z| [+-][0-9]{4})?)?", " ", text)
  keep(forms, function(x) {
    grepl(paste0("(?<![0-9A-Za-z.])", gsub(".", "[.]", x, fixed = TRUE),
                 "(?![0-9A-Za-z]|[.][0-9])"), text, perl = TRUE)
  })
}
forms <- held_forms(raw, clus)
ok("no number of a held row appears anywhere, at any precision, alt text included",
   length(forms) >= 10L && !length(found_forms(text, forms)))
leak <- clus
at <- which(leak$estimates$status == "held")[1]
planted <- estrep_num(raw$estimate[raw$group == leak$estimates$group[at]],
                      estrep_decimals(clus$estimates$se, clus$estimates$estimate))
leak$estimates$note[at] <- paste0("too few cases, was ", planted)
ok("the search finds a held number planted at the table's own precision",
   planted %in% found_forms(seen(write_report(leak, "leak.html")), forms))

wide_request <- list(id = "r4", variable = "sch.wide", stat = "proportion",
                     event = list(op = "==", value = "Yes"), by = "stype",
                     label = "Share meeting the school-wide target")
wide <- make_ctx(apiclus1, clus_decl, list(wide_request), chunks = NULL)
wide_raw <- estimate_request(apiclus1, clus_decl, wide_request)
wide_text <- seen(write_report(wide, "held_share.html"))
wide_forms <- held_forms(wide_raw, wide)
ok("no number of a held share appears anywhere, searched in percent",
   any(wide$estimates$status == "held") && length(wide_forms) >= 5L &&
     !length(found_forms(wide_text, wide_forms)))
ok("the chart's caption names the rows it leaves out",
   grepl("Not drawn, because held back: ", text) &&
     all(map_lgl(held, function(g) grepl(paste0(g, " (too few cases"), text, fixed = TRUE))))
ok("a count that was proposed and not found says so",
   grepl("Cases: a count was proposed but could not be found", text))

review <- clus
at <- which(review$estimates$status == "shown")[1]
review$estimates$status[at] <- "review"
review$estimates$note[at] <- "few clusters: the standard error is itself uncertain"
shown_number <- sprintf("%.2f", review$estimates$estimate[at])
digits <- estrep_decimals(review$estimates$se)
cell <- estrep_num(review$estimates$estimate[at], digits)
review$verdicts$results$bias <- paste0("The score of ", shown_number, " looks high.")
text <- seen(write_report(review, "review_waiting.html"))
ok("a row waiting for review is held back, and a reviewer's quote of it is not printed",
   grepl("Held back until the analyst has reviewed it", text) && !grepl(cell, text, fixed = TRUE) &&
     !grepl(shown_number, text, fixed = TRUE) && grepl(ESTREP_WITHHELD, text, fixed = TRUE))
whole <- sprintf("%.0f", review$estimates$estimate[at])
review$verdicts$results$bias <- paste0("The score of ", whole, " looks high.")
text <- seen(write_report(review, "review_whole.html"))
ok("a whole-number quote of a waiting row is not printed either",
   !grepl(paste("score of", whole), text) && grepl(ESTREP_WITHHELD, text, fixed = TRUE))
review$show_review <- paste("r3", review$estimates$group[at], sep = "|")
ok("and printed once the analyst chooses it",
   grepl(cell, seen(write_report(review, "review_chosen.html")), fixed = TRUE))

# --- blocked and escaped -----------------------------------------------------------

long_id <- as.character(apistrat$cds[1])
school <- as.character(apistrat$sname[nchar(as.character(apistrat$sname)) > 10][1])
with_label <- function(label) {
  request <- mean_request
  request$label <- label
  make_ctx(apistrat, decl, list(request))
}
message <- blocked(with_label(paste("Score of school", long_id)))
ok("a planted long identifier in a label is blocked, and the message does not repeat it",
   grepl("export scan", message) && grepl("request labels", message) &&
     !grepl(long_id, message, fixed = TRUE))
ok("a school name in the interpretation is blocked",
   grepl("interpretation", blocked(make_ctx(apistrat, decl, list(mean_request),
                                            interpretation = paste("Led by", school)))))
ok("an identifier in the decision log is blocked",
   grepl("decision log", blocked(make_ctx(apistrat, decl, list(mean_request), log = list(
     list(time = "t", label = "Domain", value = long_id, by = "analyst", event = "confirmed"))))))
logged <- make_ctx(apistrat, decl, list(mean_request), log = list(
  list(time = "t1", label = "Weight", value = "pw", by = "analyst", event = "confirmed"),
  list(time = "t2", label = "Domain", value = long_id, by = "chat", event = "refused: no")))
ok("a refused value is left out of the log",
   !grepl(long_id, page(write_report(logged, "log.html")), fixed = TRUE))

script <- with_label("<script>alert('x')</script> \"quoted\"")
html <- page(write_report(script, "escaped.html"))
ok("script text in a label is escaped", !grepl("<script", html) && grepl("&lt;script&gt;", html))

# --- the interpretation --------------------------------------------------------------

estimate <- estrep_num(ctx$estimates$estimate[1], estrep_decimals(ctx$estimates$se[1]))
ctx$interpretation <- paste0("The mean api00 score is ", estimate, ", from 200 schools.")
ok("an interpretation with R's numbers is printed",
   grepl(ctx$interpretation, seen(write_report(ctx, "interpreted.html")), fixed = TRUE))
ctx$interpretation <- "The mean api00 score is 701.5, well above the rest."
text <- seen(write_report(ctx, "invented.html"))
ok("an interpretation with an invented number is dropped, with a note",
   !grepl("701.5", text, fixed = TRUE) && grepl(ESTREP_DROPPED, text, fixed = TRUE))

# --- a weight and nothing else -------------------------------------------------------

weight_only <- function(...) {
  strat_decl(strata = character(), fpc = character(), variance_method = "taylor_wr",
             documented = list(), ...)
}
assumed <- weight_only(answers = list(weight_only_reason = "The file has no design columns."),
                       evidence = list(weight_only_reason = "user"))
html <- page(write_report(make_ctx(apistrat, assumed, list(mean_request)), "assumed.html"))
ok("a weight-only design has the assumed-design line on the second line, with its reason",
   grepl(paste0("<h2>Working analysis, not cleared for release</h2>\\s*<p>\\s*<strong>",
                "The sample design was assumed, not documented\\. ",
                "The standard errors are probably too small\\.</strong>\\s*",
                "Recorded reason: The file has no design columns\\."), html))
described <- weight_only(
  answers = list(no_design_documented = "yes", weight_only_reason = "The report says so."),
  evidence = list(no_design_documented = "apistrat.md#c002",
                  weight_only_reason = "apistrat.md#c002"))
text <- seen(write_report(make_ctx(apistrat, described, list(mean_request)), "described.html"))
ok("when the document describes no strata or clusters, the other wording cites the chunk",
   grepl("describes a sample with no strata or clusters (report chunk apistrat.md#c002)", text,
         fixed = TRUE) && !grepl(ESTREP_ASSUMED, text, fixed = TRUE))

# --- published figures: a failed attempt and a withdrawal ------------------------------

clus_published <- decl_new(sampling = "probability", weight = "pw", weight_sums_to = "population",
                           cluster = "dnum", fpc = "fpc", variance_method = "taylor_fpc",
                           answers = list(all_taken = "yes"), evidence = list(all_taken = "user"))
score <- list(id = "f1", variable = "api00", stat = "mean", label = "Mean of api00")
figure <- function(se, ...) {
  given <- list(figure_id = "f1", request = list(score), published_estimate = "644.17",
                published_se = se, unit = "value", source = "survey package vignette", page = "2",
                variance_method = "taylor", fpc_used = "yes", weight = "pw", withdrawn = FALSE,
                reason = "")
  changed <- list(...)
  given[names(changed)] <- changed
  as_tibble(given)
}
failed <- match_figures(apiclus1, clus_published, figure("99.999"))
attempts <- list(match_attempt(failed, clus_published))
withdrawn <- match_figures(apiclus1, clus_published,
                           figure("99.999", withdrawn = TRUE, reason = "different definition"),
                           attempts = attempts)
published <- make_ctx(apiclus1, clus_published, list(mean_request), match = withdrawn,
                      attempts = attempts, chunks = NULL,
                      survey_title = "California schools (apiclus1)")
text <- seen(write_report(published, "withdrawn.html"))
ok("the failed attempt and the withdrawn figure are both printed, with the reason",
   grepl("Failed attempt 1", text) && grepl("Withdrawn: different definition", text) &&
     grepl("not reproduced", text) && grepl("99.999", text, fixed = TRUE) &&
     grepl(match_sentence(withdrawn, attempts), text, fixed = TRUE))
matched <- match_figures(apiclus1, clus_published, figure("23.542"))
published$match <- matched
published$attempts <- list()
published$verdicts$results$match_id <- attr(matched, "match_id")
text <- seen(write_report(published, "matched.html"))
ok("a matched figure prints our values and what it does not rule out",
   grepl("rule out missing clusters", text) && grepl(ESTREP_MATCH_LIMIT, text, fixed = TRUE) &&
     grepl(sprintf("%.3f", matched$our_estimate), text, fixed = TRUE) && !grepl(ESTREP_NO_DETECTION, text, fixed = TRUE))
ok("a withdrawn, unreproduced standard error is not followed by the sentence about reproduced ones",
   !grepl(ESTREP_MATCH_LIMIT, seen(file.path(out_dir, "withdrawn.html")), fixed = TRUE))
ok("an approval of these figures counts", !grepl("NOT REVIEWED", text))
ok("an approval of another figure set does not",
   grepl("NOT REVIEWED", seen(write_report(
     modifyList(published, list(verdicts = list(results = list(match_id = "m-0000000000")))),
     "other_figures.html"))))
entered <- published
entered$figures <- figure("23.5")
ok("a Match of figures other than those now entered is refused",
   grepl("figures now entered", blocked(entered)))
weight_design <- decl_new(sampling = "probability", weight = "pw", weight_sums_to = "population",
                          answers = list(weight_only_reason = "none known"),
                          evidence = list(weight_only_reason = "user"))
ok("a Match made with another design is refused, and no file is written",
   grepl("not made with this data file and design",
         blocked(make_ctx(apiclus1, weight_design, list(mean_request), match = matched))))
ok("a Match made with another data file is refused",
   grepl("not made with this data file and design",
         blocked(make_ctx(apiclus1[-1, ], clus_published, list(mean_request), match = matched))))
published$match <- failed
ok("no report is made while a figure is not reproduced",
   grepl("not reproduced", blocked(published)))

# --- refusals --------------------------------------------------------------------------

other <- ctx
other$data <- apistrat[-1, ]
other$data_id <- NULL
ok("estimates from another file or design are refused",
   grepl("not made from this data", blocked(other)))
changed_figures <- ctx
changed_figures$figures <- figure("23.542")
changed_figures$figures_choice <- "figures"
ok("without a Match, a changed figure set voids the results approval",
   grepl("NOT REVIEWED", seen(write_report(changed_figures, "changed_figures.html"))))
noted <- ctx
noted$interpretation <- NULL
noted$verdicts$results$note <- paste("school", long_id)
ok("an identifier in a verdict's note is blocked", grepl("faculty review", blocked(noted)))
unreviewed <- ctx
unreviewed$verdicts <- list()
ok("without approvals the report says it is not reviewed",
   grepl("NOT REVIEWED", seen(write_report(unreviewed, "unreviewed.html"))))
issued <- ctx
issued$verdicts <- list(
  verdict(decl, apistrat, ctx$requests, "design", "revise", design_id = "d-0000000000",
          issues = tibble(field = "strata", problem = "Strata were left out.",
                          consequence = "variance")),
  verdict(decl, apistrat, ctx$requests, "design"),
  verdict(decl, apistrat, ctx$requests, "results"))
text <- seen(write_report(issued, "issues.html"))
ok("an issue is printed with how it was settled",
   grepl("Strata were left out.", text, fixed = TRUE) &&
     grepl("the design was changed and a later review approved it", text) &&
     !grepl("NOT REVIEWED", text))

# --- few clusters -------------------------------------------------------------------

ok("the 15-district report cautions above the table and in the notes",
   any(clus$estimates$df < 30) &&
     grepl("Caution, the margin of error is likely too small: only [0-9]+ degrees of freedom",
           seen(write_report(clus, "few_clusters.html"))) &&
     grepl("caution, the margin of error is likely too small: only [0-9]+ degrees of freedom",
           seen(write_report(clus, "few_clusters.html"))))
ok("the stratified report carries no such caution",
   !grepl("likely too small: only", seen(write_report(ctx, "no_caution.html")), fixed = TRUE))

cat("All checks passed.\n")
