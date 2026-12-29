# The sampled pages read by claude-haiku-5-5, claude-sonnet-5-5 and claude-sonnet-5-6 on the Claude API.
#   PAID, approved by Kevin on 2026-12-28 with a cap of $1 for Haiku and $3 for each Sonnet. The page images and
#   the prompt are those of verify_read.R. Writes store/verify/haiku/, sonnet/ or sonnet_5_6/ (<key>.md, <key>.json) and a
#   line a batch to verify/<the same name>_spend.csv.
# Run from store/:  Rscript --no-init-file build/verify_claude.R haiku|sonnet|sonnet_5_6 test|all
#   test sends one page and caches nothing; all sends the pages that have no .json yet.
# Needs ANTHROPIC_API_KEY in the environment (see verify_openrouter.R for R_ENVIRON_USER). It is never printed.
# Set here and not in the other runs: 4,000 output tokens, effort low. Thinking is off, as in the other runs;
#   Sonnet 5.5 refuses "disabled" and turns thinking off with "between_tools" (no tools are sent).
#   Sonnet 5.6 cannot turn thinking off at all: it runs at effort low, and its thinking counts as output.
#   None of them takes a temperature or a seed. Prompt caching is off: it would add to the price of each call.

suppressPackageStartupMessages(library(tidyverse))

# price: dollars a million tokens, standard; Haiku's is for prompts up to 100,000 tokens.
MODELS <- list(haiku = list(id = "claude-haiku-5-5", cap = 1, price = c(input = 0.10, output = 0.50), thinking = "disabled"),
               sonnet = list(id = "claude-sonnet-5-5", cap = 3, price = c(input = 2, output = 10), thinking = "between_tools"),
               sonnet_5_6 = list(id = "claude-sonnet-5-6", cap = 3, price = c(input = 2, output = 10), thinking = NULL))
who <- commandArgs(TRUE)[1]
mode <- commandArgs(TRUE)[2]
stopifnot(who %in% names(MODELS), mode %in% c("test", "all"), nzchar(Sys.getenv("ANTHROPIC_API_KEY")))
MODEL <- MODELS[[who]]$id
CAP_USD <- MODELS[[who]]$cap
PRICE <- MODELS[[who]]$price
BASE_URL <- "https://api.anthropic.com/v1"
BATCH <- 40L
AT_A_TIME <- 8L
MAX_TOKENS <- 4000L
INPUT_GUESS <- 6000L                         # more than a page can take (4,784 for an image, and the prompt)
SPEND <- file.path("verify", paste0(who, "_spend.csv"))
OUT <- file.path("verify", who)

dir.create(OUT, showWarnings = FALSE)
options(ellmer_timeout_s = 600)

# The prompt and unwrap() as verify_read.R has them, taken from the file so that they cannot drift.
local({
  e = parse("build/verify_read.R")
  keep(as.list(e), function(x) is.call(x) && identical(x[[1]], as.name("<-")) && as.character(x[[2]])[1] %in% c("CONVERT_PROMPT", "unwrap")) |>
    walk(eval, envir = globalenv())
})

spent <- function() if (file.exists(SPEND)) sum(read_csv(SPEND, show_col_types = FALSE)$usd) else 0
worst <- (INPUT_GUESS * PRICE[["input"]] + MAX_TOKENS * PRICE[["output"]]) / 1e6
# The same piece of 2 to 60 characters, with a letter or digit in it, 15 times or more in a row.
repeats <- function(x) { m = str_extract_all(x, "(?s)(.{2,60}?)\\1{14,}")[[1]]; any(str_detect(m, "[\\p{L}\\p{N}]")) }

as_row <- function(key, r) {
  if (!inherits(r, "Chat")) {
    e = if (is.null(r)) "not sent" else conditionMessage(r)
    return(tibble(key, text = NA_character_, error = str_trunc(e, 300), refused = str_detect(e, "429|503|529|Too Many|[Oo]verloaded"), finish = NA_character_, served = NA_character_,
                  input = NA_real_, output = NA_real_, thinking = NA_real_, usd = 0, seconds = NA_real_))
  }
  t = r$last_turn(); j = t@json; u = j$usage
  input = u$input_tokens + (u$cache_creation_input_tokens %||% 0) + (u$cache_read_input_tokens %||% 0)
  tibble(key, text = paste(t@text, collapse = ""), error = NA_character_, refused = FALSE, finish = j$stop_reason %||% "?", served = j$model %||% NA_character_, input = input, output = u$output_tokens,
         thinking = u$output_tokens_details$thinking_tokens %||% 0, usd = (input * PRICE[["input"]] + u$output_tokens * PRICE[["output"]]) / 1e6, seconds = t@duration)
}
send <- function(keys, active) {
  if (spent() + length(keys) * worst > CAP_USD) stop("The worst case of this batch would pass the cap; nothing was sent.")
  chat = ellmer::chat_anthropic(system_prompt = CONVERT_PROMPT, model = MODEL, base_url = BASE_URL, cache = "none", echo = "none", params = ellmer::params(max_tokens = MAX_TOKENS),
    api_args = compact(list(thinking = if (!is.null(MODELS[[who]]$thinking)) list(type = MODELS[[who]]$thinking), output_config = list(effort = "low"))))
  prompts = map(keys, function(k) list("Convert this page.", ellmer::content_image_file(file.path("verify/png", paste0(k, ".png")), resize = "none")))
  t0 = Sys.time()
  r = ellmer::parallel_chat(chat, prompts, max_active = active, on_error = "continue")
  wall = as.numeric(difftime(Sys.time(), t0, units = "secs"))
  d = map2(keys, r, as_row) |> list_rbind() |> mutate(wall = wall, repeated = map_lgl(text, function(x) !is.na(x) && repeats(x)))
  write_csv(tibble(at = format(t0), model = MODEL, mode, pages = length(keys), at_a_time = active, wall_s = wall, failed = sum(!is.na(d$error)), refused = sum(d$refused), usd = sum(d$usd)),
            SPEND, append = file.exists(SPEND))
  d
}
cache <- function(d, active) pwalk(d, function(key, text, ...) {
  x = list(...)
  if (x$refused) return(invisible())          # not a reading: sent again by the next run
  jsonlite::write_json(c(list(key = key), x, list(truncated = identical(x$finish, "max_tokens"), empty = is.na(x$error) && !nzchar(str_trim(text)), at_a_time = active)),
                       file.path(OUT, paste0(key, ".json")), auto_unbox = TRUE, na = "null", digits = NA)
  if (identical(x$finish, "refusal")) cat("declined by the model:", key, "\n")
  if (is.na(x$error)) write_file(enc2utf8(unwrap(text)), file.path(OUT, paste0(key, ".md")))
})
say <- function(d) {
  cat(sprintf("%d pages, %.0f s wall, %.1f s a page (longest %.1f), input median %.0f, $%.5f, failed %d, refused %d, repeated %d, thinking tokens %.0f; stops: %s\n", nrow(d), d$wall[1], median(d$seconds, na.rm = TRUE),
    max(c(0, d$seconds), na.rm = TRUE), median(d$input, na.rm = TRUE), sum(d$usd), sum(!is.na(d$error)), sum(d$refused), sum(d$repeated), sum(d$thinking, na.rm = TRUE), paste(names(table(d$finish)), table(d$finish), collapse = ", ")))
  if (any(!is.na(d$error))) print(count(d, error))
}

pages <- read_csv("verify/sample.csv", show_col_types = FALSE) |> arrange(order)
if (mode == "test") {
  d <- send(pages$key[1], 1L)
  say(d); print(select(d, finish, served, input, output, thinking, usd)); cat(str_sub(d$text, 1, 300), "\n")
} else {
  todo <- pages$key[!file.exists(file.path(OUT, paste0(pages$key, ".json")))]
  cat(length(todo), "pages to send;", sprintf("worst case $%.2f, spent so far $%.4f\n", length(todo) * worst, spent()))
  # A batch with refusals halves the number sent at a time for the ones after it.
  reduce(unname(split(todo, ceiling(seq_along(todo) / BATCH))), function(active, keys) {
    d = send(keys, active)
    cache(d, active); say(d)
    if (any(d$refused)) max(1L, active %/% 2L) else active
  }, .init = AT_A_TIME)
}
cat(sprintf("Spent in total: $%.5f of $%.2f\n", spent(), CAP_USD))
