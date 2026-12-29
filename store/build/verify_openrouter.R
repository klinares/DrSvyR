# The sampled pages read by two models on OpenRouter: google/gemma-4-31b-it and qwen/qwen4-35b-a3b.
#   PAID, approved by Kevin on 2026-12-28 with a cap of $2 in total. The page images, the prompt and the
#   settings are those of verify_read.R. Writes store/verify/or_gemma/ and or_qwen/ (<key>.md, <key>.json),
#   and adds a line to verify/or_spend.csv for every batch.
# Run from store/:  Rscript --no-init-file build/verify_openrouter.R gemma|qwen test|all [at a time]
#   test sends one page and caches nothing; all sends the pages that have no .json yet.
# Needs OPENROUTER_API_KEY in the environment. The key is never printed. On this machine it is in R's
#   user file, which Git Bash does not point to: set R_ENVIRON_USER to that file.
# Requests go out together from this one R process, by ellmer::parallel_chat(). It works in batches, so that
#   the cap is checked between them and one broken reply cannot lose more than a batch.

suppressPackageStartupMessages(library(tidyverse))

CAP_USD <- 2
BATCH <- 40L
MAX_TOKENS <- 8000L
INPUT_GUESS <- 4000L          # more than a page and the prompt take; for the worst case only
SEED <- 20261228L
SPEND <- "verify/or_spend.csv"
# max_price: dollars a million tokens; dearer providers are not used, so the worst case is known.
MODELS <- list(gemma = list(id = "google/gemma-4-31b-it", max_price = list(prompt = 0.4, completion = 0.6)),
               qwen = list(id = "qwen/qwen4-35b-a3b", max_price = list(prompt = 0.12, completion = 0.72)))

args <- commandArgs(TRUE)
who <- args[1]; mode <- args[2]; at_a_time <- as.integer(coalesce(args[3], "8"))
stopifnot(who %in% names(MODELS), mode %in% c("test", "all"), nzchar(Sys.getenv("OPENROUTER_API_KEY")))
m <- MODELS[[who]]
OUT <- file.path("verify", paste0("or_", who))
dir.create(OUT, showWarnings = FALSE)
options(ellmer_timeout_s = 600)

# The prompt and unwrap() as verify_read.R has them, taken from the file so that they cannot drift.
local({
  e = parse("build/verify_read.R")
  keep(as.list(e), function(x) is.call(x) && identical(x[[1]], as.name("<-")) && as.character(x[[2]])[1] %in% c("CONVERT_PROMPT", "unwrap")) |>
    walk(eval, envir = globalenv())
})

spent <- function() if (file.exists(SPEND)) sum(read_csv(SPEND, show_col_types = FALSE)$usd) else 0
worst <- (INPUT_GUESS * m$max_price$prompt + MAX_TOKENS * m$max_price$completion) / 1e6

send <- function(keys, active) {
  if (spent() + length(keys) * worst > CAP_USD) stop("The worst case of this batch would pass the cap; nothing was sent.")
  chat = ellmer::chat_openrouter(system_prompt = CONVERT_PROMPT, model = m$id, echo = "none",
    params = ellmer::params(temperature = 0, seed = SEED, max_tokens = MAX_TOKENS),
    api_args = list(reasoning = list(enabled = FALSE), provider = list(max_price = m$max_price, require_parameters = TRUE)))
  prompts = map(keys, function(k) list("Convert this page.", ellmer::content_image_file(file.path("verify/png", paste0(k, ".png")), resize = "none")))
  t0 = Sys.time()
  r = ellmer::parallel_chat(chat, prompts, max_active = active, on_error = "continue")
  wall = as.numeric(difftime(Sys.time(), t0, units = "secs"))
  d = map2(keys, r, as_row) |> list_rbind() |> mutate(wall = wall)
  write_csv(tibble(at = format(t0), model = m$id, mode, pages = length(keys), at_a_time = active, wall_s = wall, failed = sum(!is.na(d$error)),
                   refused = sum(d$refused), usd = sum(d$usd, na.rm = TRUE)), SPEND, append = file.exists(SPEND))
  d
}
as_row <- function(key, r) {
  if (!inherits(r, "Chat")) {
    e = if (is.null(r)) "not sent" else conditionMessage(r)
    return(tibble(key, text = NA_character_, error = str_trunc(e, 300), refused = str_detect(e, "429|503|Too Many"), finish = NA_character_, provider = NA_character_,
                  served = NA_character_, input = NA_real_, output = NA_real_, thinking = NA_real_, usd = 0, seconds = NA_real_))
  }
  t = r$last_turn(); u = t@json$usage
  text = paste(t@text, collapse = "")
  tibble(key, text, error = NA_character_, refused = FALSE, finish = coalesce(t@finish_reason, "?"), provider = t@json$provider %||% NA_character_, served = t@json$model %||% NA_character_,
         input = u$prompt_tokens %||% NA_real_, output = u$completion_tokens %||% NA_real_, thinking = u$completion_tokens_details$reasoning_tokens %||% 0,
         usd = as.numeric(t@cost), seconds = t@duration)
}
cache <- function(d, active) pwalk(d, function(key, text, ...) {
  x = list(...)
  if (x$refused) return(invisible())          # not a reading: sent again by the next run
  jsonlite::write_json(c(list(key = key), x, list(truncated = x$finish %in% c("max_tokens", "length"), empty = is.na(x$error) && !nzchar(str_trim(text)), at_a_time = active)),
                       file.path(OUT, paste0(key, ".json")), auto_unbox = TRUE, na = "null", digits = NA)
  if (is.na(x$error)) write_file(enc2utf8(unwrap(text)), file.path(OUT, paste0(key, ".md")))
})
say <- function(d) cat(sprintf("%d pages, %.0f s wall, %.1f s a page (longest %.0f), $%.5f, failed %d, refused %d, cut off %d, thinking tokens %.0f, providers: %s\n", nrow(d), d$wall[1],
  median(d$seconds, na.rm = TRUE), max(c(0, d$seconds), na.rm = TRUE), sum(d$usd), sum(!is.na(d$error)), sum(d$refused), sum(d$finish %in% c("max_tokens", "length")), sum(d$thinking, na.rm = TRUE),
  paste(names(table(d$provider)), table(d$provider), collapse = ", ")))

pages <- read_csv("verify/sample.csv", show_col_types = FALSE) |> arrange(order)
if (mode == "test") {
  d <- send(pages$key[1], 1L)
  say(d); print(select(d, error, finish, provider, served, input, output, usd)); cat(str_sub(d$text, 1, 300), "\n")
} else {
  todo <- pages$key[!file.exists(file.path(OUT, paste0(pages$key, ".json")))]
  cat(length(todo), "pages to send;", sprintf("worst case $%.2f, spent so far $%.4f\n", length(todo) * worst, spent()))
  batches <- unname(split(todo, ceiling(seq_along(todo) / BATCH)))
  # A batch with refusals halves the number sent at a time for the ones after it.
  reduce(batches, function(active, keys) {
    d = send(keys, active)
    cache(d, active)
    say(d)
    if (any(!is.na(d$error))) print(count(d, error))
    if (any(d$refused)) max(1L, active %/% 2L) else active
  }, .init = at_a_time)
}
cat(sprintf("Spent in total: $%.5f of $%.2f\n", spent(), CAP_USD))
