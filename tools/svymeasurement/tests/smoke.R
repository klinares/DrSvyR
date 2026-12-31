# smoke.R: the quick test of the whole tool, with no model call. Run from inside
#   svymeasurement/, without the user profile so it is closer to a server:
#     Rscript --no-init-file tests/smoke.R
# 1. The app loads as a server loads it, and its code keeps the repository's rules.
# 2. Nothing is left of the tool this one was copied from.
# 3. The shared contract test. Rules listed in KNOWN are printed as KNOWN and do not stop the
#    test; any other failing rule does. So does a KNOWN rule failing for a new reason.
# 4. The demonstration survey from the file to the report: six items, two correlated
#    factors, one comparison. Then Start over, which keeps that report.
# 5. A bifactor on a weight-only design, where the data leave values undetermined.
# The language model is replaced, and a request that reached the real one would stop the test.
# Set SMOKE_OUT to a folder to keep the reports.

stopifnot("Run from inside svymeasurement/" = file.exists("app.R") && file.exists("R/engine.R"))
began <- Sys.time()
section <- function(txt) cat(sprintf("\n[%4.0f s] %s\n", as.numeric(difftime(Sys.time(), began, units = "secs")), txt))
ok <- function(label, cond) {
  if (!isTRUE(cond)) stop("FAIL: ", label, call. = FALSE)
  cat("ok   ", label, "\n", sep = "")
}

# ---- 1. the app loads, and the code rules ------------------------------------------------
section("The app loads, and the code rules")
app <- suppressMessages(source("app.R"))$value
ok("app.R returns a Shiny app", inherits(app, "shiny.appobj"))
# Built before the language model is replaced: building it reads the files again.
ok("the app builds from its folder, as a server builds it",
   inherits(shiny::shinyAppDir("."), "shiny.appobj"))

r_files <- list.files("R", pattern = "[.]R$", full.names = TRUE)
own_tests <- setdiff(list.files("tests", pattern = "[.]R$", full.names = TRUE), "tests/contract.R")
loops <- keep(c("app.R", r_files, own_tests), function(f)
  any(getParseData(parse(f, keep.source = TRUE))$token %in% c("FOR", "WHILE", "REPEAT")))
ok("no for, while or repeat", !length(loops))
exprs <- list_c(map(r_files, function(f) as.list(parse(f))))
ok("files in R/ hold only assignments with <-", every(exprs, function(e) is.call(e) && identical(e[[1]], as.name("<-"))))
defined <- map_chr(exprs, function(e) paste(deparse(e[[2]]), collapse = ""))
ok("no name is defined twice in R/", !anyDuplicated(defined))

# ---- 2. leftovers --------------------------------------------------------------------------
section("Leftovers")
shared <- c("shell.R", "fields.R", "chat.R", "llm.R", "report.R")
own_files <- c("app.R", r_files[!basename(r_files) %in% shared], "www/reporting_style.md", "www/svymeasurement.css",
               "www/reflexes/svymeasurement.md", "www/reflexes/svymeasurement_chat.md")
has <- function(f, pattern) any(str_detect(readLines(f, encoding = "UTF-8", warn = FALSE), pattern))
ok("no name of the earlier tool's code", !some(own_files, has, "seg_[a-z]|SEG_[A-Z]|SVYSEGMENT|svysegment[_-]"))
ok("the writing style speaks of factors", !has("www/reporting_style.md", regex("segment|latent class", ignore_case = TRUE)))

# ---- 3. the contract test ------------------------------------------------------------------
section("The contract test")
# What is known to fail, and the words it fails with.
KNOWN <- c(
  "13" = "^No gated field has two values that pass its check")   # needs a change in the template
source("tests/contract.R")
res <- contract_check(".") |>
  mutate(known = !ok & map2_lgl(rule, detail, function(r, d) r %in% names(KNOWN) && str_detect(d, KNOWN[[r]])))
pwalk(res, function(rule, what, ok, detail, known)
  cat(if (ok) "ok   " else if (known) "KNOWN" else "FAIL ", " contract ", rule, ": ", what,
      if (!ok) paste0("\n        ", detail), "\n", sep = ""))
ok("the contract test ran its seventeen rules", nrow(res) == 17L)
ok(paste0("no contract rule fails but the known ones (", sum(res$known), " known now)"), all(res$ok | res$known))

# ---- the analyst, by hand ------------------------------------------------------------------
MEAS_FIXED$n_pa <- 10L
llm_api_key <- function() "not a key"
llm_complete <- function(...) stop("A live call was attempted.")
meas_llm_complete <- function(...) stop("A live call was attempted.")
now <- function(expr) shiny::isolate(expr)
put <- function(state, ...) iwalk(list(...), function(v, id) {
  p = field_set(state, APP_FIELDS, id, v, by = "analyst")
  if (length(p)) stop(id, ": ", paste(p, collapse = " "), call. = FALSE)
})
approve <- function(state, stage) {
  approval_shown(state, stage, approval_rows(APP_FIELDS, state, stage, meas_summary))
  p = field_approve(state, APP_FIELDS, stage, meas_summary)
  if (length(p)) stop("Approve of ", stage, " was refused: ", paste(p, collapse = " "), call. = FALSE)
  line = meas_approved(stage, state)
  approval_keep(state, APP_FIELDS, stage)
  line
}
two_factors <- list(support = c("b3", "b4", "b6"), trust = c("b13", "b21", "b31"))
analyse <- function(design, model, names, items = c("b3", "b4", "b6", "b13", "b21", "b31")) now({
  state = new_state()
  .wise$work_dir <- NULL
  put(state, data = fs::path_file(demo_survey_path()), survey = "AmericasBarometer 2023", population = "Adults in Ecuador",
      topic = "Trust in institutions", question = "Who trusts </script> institutions?", design = design)
  approve(state, "design")
  put(state, battery = list(items = items, na_codes = detect_na_codes(meas_raw(state), items)$code, complete = "yes"),
      k_range = list(from = "1", to = "2"))
  approve(state, "survey")
  put(state, model = model)
  approve(state, "model")
  put(state, keep_items = items)
  approve(state, "items")
  put(state, names = names, classification = "UNCLASSIFIED")
  approve(state, "groups")
  state
})
# groups: one group for each value of the variable, in the file's order.
compare <- function(state, v, hypothesis, groups) now({
  put(state, domain = v, hypothesis = hypothesis)
  apply_fields(state)
  vals = filter(state$domain_draft$values, !nonresponse)
  put(state, recode = as.list(set_names(groups, vals$value)))
  approve(state, "groups")
})
keep_out <- function(path, name) if (nzchar(Sys.getenv("SMOKE_OUT")))
  fs::file_copy(path, fs::path(Sys.getenv("SMOKE_OUT"), name), overwrite = TRUE)

# ---- reading a report ----------------------------------------------------------------------
read_report <- function(path) paste(readLines(path, encoding = "UTF-8", warn = FALSE), collapse = "\n")
# What a reader sees: no script, no style, no picture and no tag.
visible <- function(html) html |>
  str_remove_all("(?s)<(style|script)\\b.*?</\\1>") |>
  str_replace_all("(?s)<[^>]*>", " ") |>
  str_squish()
headings <- function(html) str_squish(str_remove_all(str_match_all(html, "(?s)<h[1-4][^>]*>(.*?)</h[1-4]>")[[1]][, 2], "<[^>]*>"))
payload <- function(html) jsonlite::fromJSON(str_match(html, '(?s)<script[^>]*id="svymeasurement-data"[^>]*>(.*?)</script>')[, 2])
# What every report must hold and must not. named: names of factors.
check_report <- function(html, named) {
  txt = visible(html)
  h = headings(html)
  d = payload(html)
  ok("it has the loadings, fit, reliability and comparison sections, and its limits",
     all(c("Summary", "The survey and its design", "How many factors", "The factors", "The model", "Loadings", "Fit in detail",
           "Reliability", "What is left over between items", "How groups compare", "What not to overclaim", "Decision log",
           "Limits") %in% h))
  ok("it uses the names given to the factors", all(str_detect(txt, fixed(named))))
  ok("no number is missing in print",
     !str_detect(txt, "NA \\[|\\[NA|, NA\\]|\\bNaN\\b|\\bNULL\\b|character\\(0\\)|\\bInf\\b"))
  ok("no word is left of the earlier tool", !str_detect(txt, regex("segment|latent class|Shapiro", ignore_case = TRUE)))
  ok("the software and the estimators are named in the method section only",
     !str_detect(str_remove(txt, "How the numbers were made.*?What was checked, and what was not"), "lavaan|WLSMV|\\bMLR\\b"))
  ok("the ratio of widths is not called a design effect",
     !str_detect(str_remove_all(txt, fixed("It is not a design effect.")), regex("design effect", ignore_case = TRUE)))
  ok("nothing is loaded from elsewhere, and no path on this computer is in it",
     !str_detect(html, "<(script|img|link)[^>]*(src|href)=\"http") && !str_detect(html, fixed(fs::path_file(.wise$work_dir))))
  ok("no table in it has standard errors or a row for a respondent",
     !some(d, function(x) any(names(x) %in% c("se", "id", "weight", "psu", ".w"))) &&
       max(map_int(d[names(d) != "__long"], nrow)) < 200)
  wanted = str_match_all(html, 'data-dl="([a-z_]+)"')[[1]][, 2]
  ok(paste(length(wanted) - 1L, "tables can be saved, and each button has its rows"),
     length(wanted) > 15 && all(setdiff(wanted, "all_tables") %in% names(d)))
  d
}

# ---- 4. from the file to the report --------------------------------------------------------
section("Two correlated factors, strata and clusters")
documented <- list(kind = "documented", quota = "no", id = "idnum", strata = "estratopri", psu = "upm", weight = "wt")
state <- analyse(documented, c(list(.type = "correlated"), two_factors), list(
  support = c("Pride in the system", "What the items about the system share.", "More pride"),
  trust = c("Trust in institutions", "What the items about institutions share.", "More trust")))
ok("the search, the model and the names are in place",
   now(!is.null(state$search) && isTRUE(state$model_check$ok) && !is.null(state$measure) && !is.null(state$scored)))
section("One comparison")
# Schooling: enough people gave no answer to be shown as a group of their own, untested.
compare(state, "edre", "People with more schooling trust institutions less.",
        rep(c("Secondary or less", "Higher"), c(5, 2)))
e <- now(state$domains$edre)
ok("the comparison was made, with Not stated shown and not tested",
   NOT_STATED %in% e$dom$level && !any(c(e$pairs$a, e$pairs$b) %in% NOT_STATED))
latent <- filter(e$dom, estimator == "Latent")
mean_of <- function(f, l) latent$est[match(paste(f, l), paste(latent$factor, latent$level))]
ok("each pair is tested once for each factor, and its difference is that of the two groups it names",
   identical(e$pairs$factor, unique(latent$factor)) &&
     isTRUE(all.equal(e$pairs$delta, mean_of(e$pairs$factor, e$pairs$a) - mean_of(e$pairs$factor, e$pairs$b))))

section("Its report")
path <- now(build_report_html(state, "Example summary.", "Example of what it does not answer."))
keep_out(path, "correlated.html")
html <- read_report(path)
d <- check_report(html, c("Pride in the system", "Trust in institutions"))
txt <- visible(html)
printed <- now(c(loading_rows(state$model, state$measure)$shown, correlation_rows(state$measure)$shown,
                 filter(state$domains$edre$dom, estimator == "Latent")$shown))
ok("every loading, correlation and latent mean is printed as the tool shows it", all(str_detect(txt, fixed(str_squish(printed)))))
ok("the hypothesis, the drafted summary and its mark are there",
   all(str_detect(txt, fixed(c("People with more schooling trust institutions less.", "Example summary.", "[Drafted by AI, not reviewed.]")))))
ok("the latent mean comes before the other two",
   str_detect(txt, "Factor Group Interviews Latent Design-based Unweighted"))
ok("the figures are in the file, the diagram among them", str_count(html, "src=\"data:image/png;base64,") == 4L && str_detect(html, "The model as a diagram"))
h2 <- str_squish(str_remove_all(str_match_all(html, "(?s)<h2[^>]*>(.*?)</h2>")[[1]][, 2], "<[^>]*>"))
ok("it opens as a dashboard: tiles, a brief on each part, and a tab that takes every section",
   str_count(html, 'class="tile"') == 6L && str_count(html, 'class="brief"') == 5L && str_detect(html, fixed("const TABS = ")) &&
     all(h2 %in% unlist(REPORT_TABS)) && all(unlist(REPORT_TABS) %in% h2) &&
     all(str_match_all(html, 'data-go="([^"]+)"')[[1]][, 2] %in% names(REPORT_TABS)))
ok("with no brief from the adviser, each part has the tool's own sentences",
   all(str_detect(txt, fixed(str_squish(unlist(now(report_briefs_default(state))))))))
now(state$report_briefs <- list(model = "The adviser's brief on the model.", design = ""))
html_brief <- visible(read_report(now(build_report_html(state, "Example summary."))))
ok("a brief the adviser wrote takes its place, marked until reviewed, and an empty one does not",
   str_detect(html_brief, fixed("The adviser's brief on the model. [Drafted by AI, not reviewed.]")) &&
     str_detect(html_brief, fixed(str_squish(now(report_briefs_default(state))$design))) &&
     !str_detect(visible(read_report(now(build_report_html(state)))), fixed("The adviser's brief")))
now(state$report_briefs <- NULL)
ok("a script tag in the analyst's words is only words", str_detect(html, fixed("Who trusts &lt;/script&gt; institutions?")))

ok("the sibling no data can settle is shown as such, without a fit",
   str_detect(txt, "Bifactor not fitted") && str_detect(txt, "No data can settle a bifactor model with only two specific factors"))

section("Variables renamed for the report")
# b2 is not in this battery, so its name is not used.
now(state$item_names <- c(b3 = "Rights are protected", b21 = "Trust in parties", b2 = "Not in the battery"))
ok("names are checked before they are used",
   is.null(check_item_names(c(b2 = "Respect", b3 = ""), c("b2", "b3"))) &&
     str_detect(check_item_names(c(b2 = "Same", b3 = "same"), c("b2", "b3")), "same name") &&
     str_detect(check_item_names(c(b2 = "b3", b3 = ""), c("b2", "b3")), "another variable") &&
     is.null(check_item_names(c(b2 = "b3", b3 = "b2"), c("b2", "b3"))) &&
     identical(rename_text("b2, b21 and b2. Not ab2 or b2x.", c(b2 = "X", b21 = "Y")), "X, Y and X. Not ab2 or b2x."))
html_named <- read_report(now(build_report_html(state, "Example summary about b3 and b2.", "Example of what it does not answer.")))
txt_named <- visible(html_named)
battery <- str_match(html_named, "(?s)The questions analysed(.*?)<h2")[, 2]
data_named <- payload(html_named)
ok("the report uses the new names, in its words and its tables",
   str_detect(txt_named, "Example summary about Rights are protected and b2") &&
     "Rights are protected" %in% data_named$loadings$item && !"b3" %in% data_named$loadings$item &&
     "Trust in parties" %in% data_named$items$item && "b4" %in% data_named$loadings$item)
ok("the table of questions pairs each new name with its code",
   str_detect(battery, "Name in this report") && str_detect(battery, "<td[^>]*> *b3 *</td>") &&
     identical(data_named$questions$Code, d$questions$Code) && "Trust in parties" %in% data_named$questions$`Name in this report`)
ok("nothing but the names changed: the figures and the script are whole",
   str_count(html_named, "src=\"data:image/png;base64,") == 4L && str_detect(html_named, fixed("document.querySelectorAll('[data-dl]')")))
now(state$item_names <- NULL)

section("Start over keeps the report")
now({ fields_restart(state, APP_FIELDS); meas_restarted(state) })
kept <- now(state$before_restart$report)
ok("the earlier report is kept, and says it is the earlier one",
   isTRUE(fs::file_exists(kept)) && str_detect(read_report(kept), "Trust in institutions") &&
     str_detect(read_report(kept), "(?s)<main[^>]*>.{0,400}before you started over"))

# ---- 5. values the data do not determine ---------------------------------------------------
section("A bifactor on a weight-only design, with values not determined")
state <- analyse(list(kind = "groups", quota = "no", id = "idnum", weight = "wt"),
                 # Four items on each: with three on each, no data could settle it.
                 list(.type = "bifactor", .general = "g", support = c("b2", "b3", "b4", "b6"), trust = c("b13", "b18", "b21", "b31")),
                 list(g = c("Standing of the state", "", ""), support = c("Pride beyond that", "", ""),
                      trust = c("Trust beyond that", "", "")),
                 items = c("b2", "b3", "b4", "b6", "b13", "b18", "b21", "b31"))
rel <- now(reliability_rows(state$measure))
ok("there is a value the data do not determine, and one they do", any(rel$undetermined) && !all(rel$undetermined))
cau <- now(paste(model_cautions(state$model, state$measure, state$model_check, labels = factor_labels(state)), collapse = " "))
ok("the caution names the factor by its name, not its key",
   str_detect(cau, "do not determine: .*(Pride|Trust) beyond that") && !str_detect(cau, "\\((support|trust|g)\\)"))
path <- now(build_report_html(state))
keep_out(path, "bifactor.html")
html <- read_report(path)
d <- check_report(html, c("Standing of the state", "Pride beyond that", "Trust beyond that"))
ok("the report says not determined, and the file leaves the number out",
   str_detect(visible(html), "not determined") &&
     with(d$reliability, all(is.na(estimate[shown == "not determined"])) && any(shown == "not determined")))
ok("with no comparison it says so", str_detect(visible(html), "No groups were compared"))

cat(sprintf("\nAll of tests/smoke.R passed in %.1f minutes. Known contract failures: %s.\n",
            as.numeric(difftime(Sys.time(), began, units = "mins")),
            if (any(res$known)) paste("rule", res$rule[res$known], collapse = ", ") else "none"))
