# Part 3c of the conversion trust test: each sampled page read by qwen4 on this machine through Ollama.
#   One call at a time, no other endpoint, no key. Every page is cached in store/verify/qwen/, so a
#   rerun sends only pages it does not have; a failed call is not cached as a reading.
# Run from store/:  Rscript --no-init-file build/verify_read.R pilot   # the first 10 pages of the draw
#                   Rscript --no-init-file build/verify_read.R all     # every sampled page; sends failed ones again
#                   Rscript --no-init-file build/verify_read.R textbook   # the textbook pages only
# The call is convert_page() of SurvAI_Expert/build/inbox.R (git 8e1665d^): the same system prompt, user
#   turn, 150 dpi PNG, unresized, 8000 output tokens. Set here and not there: temperature 0, a seed,
#   and reasoning_effort "none", because qwen4 thinks by default and the thinking counts as output.

suppressPackageStartupMessages(library(tidyverse))

MODEL <- "qwen4"                      # ellmer lists qwen4:latest under this name
BASE_URL <- "http://localhost:11434"
DPI <- 150
MAX_TOKENS <- 8000L
SEED <- 20261228L
TIMEOUT_S <- 600
PILOT_N <- 10L
CONVERT_PROMPT <- paste(
  "Convert this page image to markdown. Write all mathematics in LaTeX: inline as $...$, and each displayed",
  "equation as $$...$$ on its own lines. Copy any R code exactly into fenced ```r blocks, character for character,",
  "including every ~ (tilde); do not correct or complete it. Keep headings, bullet points and tables (as markdown",
  "tables). Add nothing that is not on the page: no summary, no commentary, no description of pictures. Output only the markdown.")

unwrap <- function(txt) {
  m = str_match(str_trim(txt), "(?s)^```(?:markdown|md)[ \t]*\n(.*)\n```$")
  if (is.na(m[1, 1])) str_trim(txt) else str_trim(m[1, 2])
}
digest_now <- function() {
  t = jsonlite::fromJSON(paste0(BASE_URL, "/api/tags"))$models
  t$digest[t$name == paste0(MODEL, ":latest")]
}

read_page <- function(key, path, page, digest) {
  md = file.path("verify/qwen", paste0(key, ".md"))
  js = file.path("verify/qwen", paste0(key, ".json"))
  png = file.path("verify/png", paste0(key, ".png"))
  if (!file.exists(png)) pdftools::pdf_convert(path, format = "png", pages = page, filenames = png, dpi = DPI, verbose = FALSE)
  if (file.exists(md)) return(invisible())
  chat = ellmer::chat_ollama(system_prompt = CONVERT_PROMPT, base_url = BASE_URL, model = MODEL, echo = "none",
    params = ellmer::params(temperature = 0, seed = SEED, max_tokens = MAX_TOKENS, reasoning_effort = "none"))
  t0 = Sys.time()
  txt = tryCatch(suppressWarnings(chat$chat("Convert this page.", ellmer::content_image_file(png, resize = "none"))),
                 error = function(e) structure(conditionMessage(e), class = "failed"))
  sec = as.numeric(difftime(Sys.time(), t0, units = "secs"))
  err = if (inherits(txt, "failed")) unclass(txt) else NA_character_
  turn = if (is.na(err)) chat$last_turn()
  finish = if (is.na(err)) turn@finish_reason else NA_character_
  tok = if (is.na(err)) chat$get_tokens() else tibble(input = NA, output = NA)
  jsonlite::write_json(list(key = key, seconds = sec, finish = finish, truncated = identical(finish, "max_tokens"),
    error = err, empty = is.na(err) && !nzchar(str_trim(txt)), input = sum(tok$input), output = sum(tok$output), digest = digest, dpi = DPI,
    at = format(Sys.time())), js, auto_unbox = TRUE, na = "null")
  if (is.na(err)) write_file(enc2utf8(unwrap(txt)), md)
  cat(sprintf("%s  %.0f s  %s  %s tokens %s\n", key, sec, finish, sum(tok$output), coalesce(err, "")))
}

mode <- commandArgs(TRUE)[1]
stopifnot(mode %in% c("pilot", "all", "textbook"))
walk(c("verify/qwen", "verify/png"), dir.create, recursive = TRUE, showWarnings = FALSE)
options(ellmer_timeout_s = TIMEOUT_S)
pages <- read_csv("verify/sample.csv", show_col_types = FALSE) |> arrange(order)
if (mode == "pilot") pages <- pages |> filter(order <= PILOT_N)
if (mode == "textbook") pages <- pages |> filter(stratum == "textbook")
d <- digest_now()
cat("digest", d, "\n")
pwalk(list(pages$key, pages$path, pages$page), read_page, digest = d)
r <- map(file.path("verify/qwen", paste0(pages$key, ".json")), jsonlite::read_json) |>
  map(function(x) tibble(seconds = x$seconds, bad = x$truncated || isTRUE(x$empty) || !is.null(x$error))) |> list_rbind()
cat(sprintf("DONE %d pages: median %.0f s, mean %.0f s, longest %.0f s; %d failed (error, empty or cut off)\n",
            nrow(r), median(r$seconds), mean(r$seconds), max(r$seconds), sum(r$bad)))
