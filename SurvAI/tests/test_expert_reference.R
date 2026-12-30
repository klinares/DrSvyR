# test_expert_reference.R: ExpeRt's engine asks the models exactly what it asked from its old folder
# (tests/expert_reference.json: hashes, counts, model ids and kinds, recorded there before the move,
# with the three rewordings of the system texts and without the fields json and schema), and, with the
# cleaner on, no request names where the library's material comes from.
# The three answer requests' hashes and lengths were recorded again when the sources' labels became
# LIBRARY_KINDS' words (only the label at the head of a source's line differs), and the four plan requests'
# system hashes again when the plan's instructions came to call the library "notes, worked examples,
# readings and textbooks" (only that sentence differs). The short report's request was recorded again when
# R came to send a PDF's text as markdown (headings marked, blank lines between).
# When the library became the checked one with short ids (store/export_v2_e5), the hashes that hold the
# library's ids and text were recorded again: the columns of the gathered sources, formulas and code, and
# the answer and re-rank requests' user text. All 147 other values (every system text, model, kind and
# count) were the same before and after. No model and no network.
# Run from inside SurvAI/:  Rscript --no-init-file tests/test_expert_reference.R

Sys.unsetenv(c("SURVAI_PROFILE", "ANTHROPIC_API_KEY", "OPENROUTER_API_KEY", "SURVAI_EMBED_API_KEY", "SURVAI_WORK_API_KEY"))
source("tests/load.R")
source("tests/scripted_chat.R")
source("tests/expert_requests.R")

con <- store_open("data/store")

# ---- 1. the same requests as before ---------------------------------------------------------------------------

cleaner <- neutral_text
as_is <- function(x, ...) x
built <- function() {
  assign("neutral_text", as_is, envir = globalenv())
  on.exit(assign("neutral_text", cleaner, envir = globalenv()))
  x <- expert_requests(con, "home", ref_pdf())
  ref_json(ref_reduce(x, ref_chat_plan("home")))
}
recorded <- paste(readLines("tests/expert_reference.json", warn = FALSE), collapse = "\n")
now <- jsonlite::fromJSON(built(), simplifyVector = FALSE)
was <- jsonlite::fromJSON(recorded, simplifyVector = FALSE)
invisible(iwalk(was, function(x, case) ok(paste("1. as recorded in the old folder:", case), identical(now[[case]], x))))
ok(paste("1. all", length(was), "cases, nothing added or missing"), length(was) == 6L && identical(now, was))
ok("1. the cleaner is back", identical(neutral_text, cleaner))

local({
  real <- read_reflex
  assign("read_reflex", function(name) sub("the", "THE", real(name), fixed = TRUE), envir = globalenv())
  other <- jsonlite::fromJSON(built(), simplifyVector = FALSE)
  assign("read_reflex", real, envir = globalenv())
  ok("1. one word of a prompt changed in memory is seen", !identical(other, was))
})

# ---- 2. no request names a source -----------------------------------------------------------------------------

# The pattern test_voice.R reads the store's text with.
invisible(lapply(Filter(function(e) is.call(e) && identical(e[[1]], as.name("<-")) && identical(e[[2]], as.name("VOICE_STORE")),
                        as.list(parse("tests/test_voice.R"))), eval, envir = globalenv()))
hits <- function(x) unlist(regmatches(x, gregexpr(VOICE_STORE, enc2utf8(x), perl = TRUE)))

ok("2. no prompt under www/pipeline names a source",
   length(list.files(PIPELINE_DIR)) == 10L && !length(hits(unlist(map(list.files(PIPELINE_DIR, full.names = TRUE), read_md)))))

# Every request of a scripted question (a lookup and an advice one, each planned, re-ranked and answered),
# of an agent search and of the report reader, as the endpoint would receive it.
strings <- function(x) as.character(unlist(x, use.names = FALSE))
sent <- function(run) {
  seen <- new.env()
  seen$bodies <- list()
  plans <- list(ref_plan(), ref_plan_advice())
  reply <- function(req) {
    system <- paste(strings(req$body$data$system), collapse = "\n")
    seen$bodies <- c(seen$bodies, list(req$body$data))
    starts <- function(file) grepl(substr(read_md(file.path(PIPELINE_DIR, file)), 1, 60), system, fixed = TRUE)
    text <- if (starts("rerank.md")) "{\"best\": [\"P2\", \"P1\"]}" else
      if (starts("plan.md")) "{\"intents\": [\"concept\"], \"tags\": {}, \"parts\": [], \"more_than_four\": false}" else
      if (starts("manager.md")) "{\"action\": \"search\", \"kind\": \"formulas\", \"query\": \"variance of the ratio estimator\"}" else
      "A point [S1]."
    httr2::response_json(body = scripted_body(say(text), 1, "anthropic"))
  }
  httr2::with_mocked_responses(reply, suppressMessages(run(plans)))
  seen$bodies
}
questions <- function(plans) {
  walk(plans, function(p) ask(p$question, "home", "k", con, plan = p))
  chat_plan(EXPERT_QUESTION, "home", "k")
  agent_gather(con, plans[[1]], "home", "k")
  read_report(list(pages = "A stratified multistage cluster sample with jackknife replicate weights and raking.", paged = TRUE), "home", "k", con)
}
with_settings <- function(code) {
  old <- mget(c("RERANK", "RETRIEVAL_MODE"), envir = globalenv())
  list2env(list(RERANK = TRUE, RETRIEVAL_MODE = "keyword"), envir = globalenv())
  on.exit(list2env(old, envir = globalenv()))
  code
}
clean_bodies <- with_settings(sent(questions))
assign("neutral_text", as_is, envir = globalenv())
raw_bodies <- with_settings(sent(questions))
assign("neutral_text", cleaner, envir = globalenv())

# Which call a request is, from how its system text starts: the report's starts with the persona too, so it
# is looked for first, anywhere in the text.
kind_of <- function(b) {
  system <- paste(map_chr(b$system, "text"), collapse = "\n")
  head_of <- function(file) substr(read_md(file.path(PIPELINE_DIR, file)), 1, 60)
  if (grepl(head_of("report.md"), system, fixed = TRUE)) return("report")
  first <- c(plan = "plan.md", rerank = "rerank.md", manager = "manager.md", answer = "persona.md")
  names(first)[map_lgl(first, function(file) startsWith(system, head_of(file)))][1]
}
covered <- function(bodies) setequal(c("plan", "rerank", "answer", "report", "manager"), map_chr(bodies, kind_of))
ok("2. the requests cover the plan, the re-ranking, the answer, the report and the manager", covered(clean_bodies))
ok("2. without the manager's requests that check fails", !covered(discard(clean_bodies, function(b) identical(kind_of(b), "manager"))))
found <- unique(hits(strings(clean_bodies)))
if (length(found)) cat("found:", paste(head(found, 10), collapse = " | "), "\n")
cat("requests scanned:", length(clean_bodies), "| names found without the cleaner:", length(hits(strings(raw_bodies))), "\n")
ok("2. no request names a source", length(clean_bodies) > 8L && !length(found))
ok("2. without the cleaner the same requests do name one, so the check can fail", length(hits(strings(raw_bodies))) > 0L)

marks <- function(bodies) map(bodies, function(b) {
  text <- paste(strings(b$messages), collapse = "\n")
  list(str_extract_all(text, "\\[S[0-9]+\\]")[[1]], str_extract_all(text, "\\{\\{F:[^}]*\\}\\}")[[1]],
       str_extract_all(text, "(?<![A-Za-z0-9])F[0-9]+(?![A-Za-z0-9])")[[1]], str_extract_all(text, "\\[P[0-9]+\\]")[[1]])
})
ok("2. every [S..] and [P..] label, {{F:..}} and formula id is still there after cleaning",
   length(unlist(marks(raw_bodies))) > 20L && identical(marks(clean_bodies), marks(raw_bodies)))
