# live_check.R: the live runs, real calls (home only; they cost a little, and run only with Kevin's
#   yes). One profile per run, from SurvAI_Expert/:
#   SURVAI_PROFILE=test   Rscript --no-init-file tests/live_check.R     the T4 run, at most 16 calls (Haiku 5.5;
#                                                                         SURVAI_PROFILE=sonnet for Sonnet 5.6)
#   SURVAI_PROFILE=public Rscript --no-init-file tests/live_check.R     the T8 run on Llama 4 Maverick,
#                                                                         at most 40 calls (plan T8, section 3)
#   The key is the variable the profile names (ANTHROPIC_API_KEY for test and sonnet, OPENROUTER_API_KEY for
#   public); it is never printed. test and sonnet search by keywords unless SURVAI_EMBED_API_KEY is set. Every
#   pipeline call and every embedding request is counted, and nothing is sent past the cap.
#   LIVE_DRY=1 runs the same steps with the models stubbed and no network, to check the script.
#
# The public run, before the hosted copy is published:
#   1. One conversation: a greeting (which should cost one call and search nothing), a question, a
#      follow-up and a situation (which the plan should answer as advice). It prints every answer and
#      R's check, and counts the calls.
#   2. Five library questions, four from tests/gold.csv (a design-effect formula, a weighting step, a
#      variance method, a nonresponse adjustment) and one the library does not cover. For each it
#      prints the answer and checks that every citation is a passage it was given, that every
#      formula shown is the store's character for character, and that the uncovered one says the
#      library does not cover it.

suppressPackageStartupMessages(app <- shiny::shinyAppDir("."))
suppressPackageStartupMessages({ library(DBI); library(duckdb) })   # app.R no longer attaches them; only the checks below use SQL
LIVE_CAP <- c(test = 16L, sonnet = 16L, public = 40L)
if (!MODEL_PROFILE %in% names(LIVE_CAP)) stop("Set SURVAI_PROFILE to test, sonnet or public.", call. = FALSE)
DRY <- identical(Sys.getenv("LIVE_DRY"), "1")
if (DRY) do.call(Sys.setenv, as.list(setNames("dry-run-not-a-key", MODEL_PROFILES[[MODEL_PROFILE]]$key_env)))
if (!nzchar(Sys.getenv(MODEL_PROFILES[[MODEL_PROFILE]]$key_env)))
  stop("No key: set ", MODEL_PROFILES[[MODEL_PROFILE]]$key_env, " in the environment.", call. = FALSE)
KEY <- profile_key(MODEL_PROFILE)
no_key_in <- function(x) gsub(KEY, "[key]", paste(as.character(x), collapse = " "), fixed = TRUE)
# A dry run keeps its calls out of the machine's daily count (CALLS_PER_DAY).
if (DRY) assign("daily_file", local({ f = tempfile(fileext = ".txt"); function(day = NULL) f }), envir = globalenv())

live <- new.env()
live$n <- 0L
live$turn <- 0L
count_call <- function(what) {
  if (live$n >= LIVE_CAP[[MODEL_PROFILE]]) stop(sprintf("The live cap of %d calls is reached (%s not sent).", LIVE_CAP[[MODEL_PROFILE]], what), call. = FALSE)
  live$n <- live$n + 1L
  live$turn <- live$turn + 1L
}

CONVERSATION <- c("Hello. Who are you?",
                  "How do I compute a nonresponse adjustment factor within weighting classes?",
                  "And how would I do that in R?",
                  "Only 12% of my sample answered, and the client wants estimates by region next week. What should I do?")

DRY_STUBS <- list(
  call_model = function(...) structure("{}", usage = list(tokens = c(input = 0, output = 0, cached = 0), sec = 0, usd = 0)),
  embed_batch = function(...) stop("dry run: no embedding"))
wrap <- function(name, what) {
  real = if (DRY) DRY_STUBS[[name]] else get(name, envir = globalenv())
  assign(name, function(...) { count_call(what); real(...) }, envir = globalenv())
}
wrap("call_model", "pipeline call")
wrap("embed_batch", "embedding request")

say <- function(...) cat(..., "\n", sep = "")
# The answer's text, with each formula named rather than drawn.
answer_as_shown <- function(r) {
  rn = renumber_sources(r$answer, r$gathered)
  Fm = r$gathered$formulas
  stringr::str_replace_all(if (isTRUE(SHOW_SOURCES)) rn$answer else hide_sources(rn$answer), FORMULA_TOKEN_RX, function(m) purrr::map_chr(m, function(one) {
    id = stringr::str_match(one, FORMULA_TOKEN_RX)[, 2]
    paste0("[the library's formula: ", if (!is.null(Fm) && nrow(Fm) && id %in% Fm$fid) Fm$name[match(id, Fm$fid)] else "a formula", "]")
  }))
}
show_answer <- function(r) {
  if (is.null(r)) return(say("No answer: the question was not asked."))
  if (!is.null(r$error)) return(say("The question could not be answered: ", no_key_in(r$error)))
  if (!is.null(r$reply)) return(say("\nA plain reply, no search: ", r$reply))
  say("\nThe answer (", r$mode, "):\n\n", answer_as_shown(r))
  say("\nR's check: ", if (length(flag_notes(r$checks))) paste(flag_notes(r$checks), collapse = " ") else "nothing flagged")
}

con <- store_con()                  # what the app searches
db <- store_connect(STORE_PATH)     # the SQL checks of the public run
say("# SurvAI live check, profile ", MODEL_PROFILE, " (cap ", LIVE_CAP[[MODEL_PROFILE]], ")", if (DRY) ", DRY RUN: no network, models stubbed")
say("\n## 1. A conversation")
invisible(purrr::reduce(CONVERSATION, function(context, q) {
  live$turn <- 0L
  r = tryCatch(converse(q, MODEL_PROFILE, KEY, con, context = context), error = function(e) list(error = no_key_in(conditionMessage(e))))
  say("\n> ", q, "\n\n(", live$turn, " calls and embedding requests; ", live$n, " in all)")
  show_answer(r)
  if (is.null(r$error)) add_turn(context, q, r$reply %||% r$answer) else context
}, .init = NULL))

if (MODEL_PROFILE == "public") local({
  say("\n## 2. Five library questions")
  gold = utils::read.csv(file.path("tests", "gold.csv"), stringsAsFactors = FALSE, encoding = "UTF-8")
  picks = c("design-effect formula" = "equation_008", "weighting step" = "concept_010",
            "variance method" = "equation_027", "nonresponse adjustment" = "equation_012")
  in_store = function(doc) nrow(DBI::dbGetQuery(db, "SELECT id FROM docs WHERE id = ?", params = list(doc))) > 0L
  qs = c(purrr::imap(picks, function(id, what) {
           g = gold[gold$item_id == id, ][1, ]
           list(what = what, question = g$question, covered = TRUE, doc = g$doc_id, in_store = in_store(g$doc_id))
         }),
         list(list(what = "not in the library", covered = FALSE, doc = "", in_store = NA,
                   question = "What response rate did the 2031 wave of the European Social Survey reach in Iceland?")))
  NOT_COVERED_RX = "(?i)passages found do not cover|not from the library|library does not|not in the library|do not cover"
  store_latex = function(gid) DBI::dbGetQuery(db, "SELECT latex FROM formulas WHERE group_id = ? ORDER BY formula_id LIMIT 1",
                                              params = list(gid))$latex
  res = purrr::map(qs, function(q) {
    live$turn <- 0L
    say("\n### ", q$what, "\n\n> ", q$question)
    if (q$covered) say("(gold source ", q$doc, if (isTRUE(q$in_store)) ", in the public store)" else ", NOT in the public store)")
    r = tryCatch(ask(q$question, MODEL_PROFILE, KEY, con = con), error = function(e) list(error = no_key_in(conditionMessage(e))))
    say("(", live$turn, " calls; ", live$n, " in all)")
    show_answer(r)
    if (!is.null(r$error)) return(tibble::tibble(what = q$what, cites = NA, formulas = NA, uncovered = NA))
    used = unique(stringr::str_match_all(r$answer, FORMULA_TOKEN_RX)[[1]][, 2])
    Fm = r$gathered$formulas
    shown = if (length(used) && !is.null(Fm) && nrow(Fm)) Fm[Fm$fid %in% used, ] else NULL
    same = if (is.null(shown) || !nrow(shown)) TRUE else
      all(purrr::map2_lgl(shown$group_id, shown$latex, function(gid, lx) identical(store_latex(gid), lx)))
    t = tibble::tibble(what = q$what, cites = isTRUE(r$checks$cites_valid),
                       formulas = isTRUE(r$checks$tokens_valid) && !isTRUE(r$checks$display_math) && same,
                       uncovered = if (q$covered) NA else grepl(NOT_COVERED_RX, r$answer, perl = TRUE))
    say("Checks: every citation a passage given: ", t$cites, " (", r$checks$cites, " cited",
        if (length(r$checks$bad_cites)) paste0("; not given: ", paste(r$checks$bad_cites, collapse = ", ")), ")",
        "; every formula the store's, character for character: ", t$formulas, " (", length(used), " shown)",
        if (!q$covered) paste0("; says the library does not cover it: ", t$uncovered,
                               if (r$checks$cites) paste0(" (it cites ", r$checks$cites, " passages: read whether they say this)")))
    t
  })
  tab = purrr::list_rbind(res)
  say("\n## Summary\n")
  purrr::pwalk(tab, function(what, cites, formulas, uncovered)
    say("- ", what, ": citations ", cites, ", formulas ", formulas, if (!is.na(uncovered)) paste0(", not in the library said ", uncovered)))
})
DBI::dbDisconnect(db)
say("\nCalls made: ", live$n, " of ", LIVE_CAP[[MODEL_PROFILE]], ".")
