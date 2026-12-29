# Step 5 of the 2026-12-28 brief: every PDF page of the library read a second time, by claude-sonnet-5-6 through
#   the Message Batches API of the Claude API (half the standard price). PAID. Approved by Kevin on 2026-12-28
#   with a cap of $70.
# The call is that of verify_claude.R for sonnet_5_6: the prompt of verify_read.R, the 150 dpi PNG unresized,
#   4,000 output tokens, effort low, no thinking setting (Sonnet 5.6 cannot turn thinking off).
# Run from store/:
#   Rscript --no-init-file build/second_read.R plan     # no call: renders the page images, cuts the chunks, projects the cost
#   Rscript --no-init-file build/second_read.R test     # one batch of 5 pages, kept as readings
#   Rscript --no-init-file build/second_read.R run      # the rest; run it again after a stop, it goes on where it was
#   Rscript --no-init-file build/second_read.R retry    # once, after run: pages with no reading are sent one more time;
#                                                       #   a stopped retry is gone on with by run, not by retry
# Everything is under verify/full/ (git-ignored): png/, sonnet_5_6/<key>.md and .json, batches/ (one state file and
#   the raw result lines a chunk), spend.csv, pages.csv.
# The 120 pages of the trust test were read with the same call; their readings are copied, not sent again.
# The cap: see may_send(). The first chunk is small and goes alone. A stop leaves the folder verify/full/lock,
#   to be removed by hand once it is sure that no run is alive.
# Needs ANTHROPIC_API_KEY in the environment (R_ENVIRON_USER points at the .Renviron that has it). It is never printed.

suppressPackageStartupMessages(library(tidyverse))

MODEL <- "claude-sonnet-5-6"
CAP_USD <- 70
PRICE <- c(input = 2, output = 10) / 1e6 / 2          # dollars a token, standard price halved for a batch
MAX_TOKENS <- 4000L
DPI <- 150
API <- "https://api.anthropic.com/v1/messages/batches"
API_VERSION <- "2023-06-01"                            # the version ellmer sent in the trust test
FIRST_CHUNK <- 300L
CHUNK_PAGES <- 400L
CHUNK_BYTES <- 60e6                                    # of PNG; base64 adds a third, the limit of a batch is 256 MB
MARGIN <- 1.25
POLL_S <- 60
MAX_OPEN <- 4L                                          # batches out at the same time
ROOT <- "verify/full"
PNG <- file.path(ROOT, "png"); OUT <- file.path(ROOT, "sonnet_5_6"); BATCHES <- file.path(ROOT, "batches")
SPEND <- file.path(ROOT, "spend.csv")
TEST_DIR <- "verify/sonnet_5_6"

mode <- commandArgs(TRUE)[1]
stopifnot(mode %in% c("plan", "test", "run", "retry"))
walk(c(PNG, OUT, BATCHES), dir.create, recursive = TRUE, showWarnings = FALSE)

# The prompt and unwrap() as verify_read.R has them, taken from the file so that they cannot drift.
local({
  e = parse("build/verify_read.R")
  keep(as.list(e), function(x) is.call(x) && identical(x[[1]], as.name("<-")) && as.character(x[[2]])[1] %in% c("CONVERT_PROMPT", "unwrap")) |>
    walk(eval, envir = globalenv())
})
repeats <- function(x) { m = str_extract_all(x, "(?s)(.{2,60}?)\\1{14,}")[[1]]; any(str_detect(m, "[\\p{L}\\p{N}]")) }

# ---- the pages -------------------------------------------------------------------------------------------------
pages <- read_csv("verify/frame.csv", show_col_types = FALSE) |> distinct(sha256, path, page) |>
  mutate(key = sprintf("%s_p%04d", str_sub(sha256, 1, 12), page), png = file.path(PNG, paste0(key, ".png")), js = file.path(OUT, paste0(key, ".json")))
stopifnot(!anyDuplicated(pages$key), all(file.exists(unique(pages$path))))

copy_test <- function() {
  have = pages |> filter(!file.exists(js), file.exists(file.path(TEST_DIR, paste0(key, ".json"))))
  walk(have$key, function(k) {
    j = jsonlite::read_json(file.path(TEST_DIR, paste0(k, ".json")))
    jsonlite::write_json(c(j, list(source = "trust test, standard price")), file.path(OUT, paste0(k, ".json")), auto_unbox = TRUE, null = "null", digits = NA)
    if (file.exists(file.path(TEST_DIR, paste0(k, ".md")))) file.copy(file.path(TEST_DIR, paste0(k, ".md")), file.path(OUT, paste0(k, ".md")))
  })
  nrow(have)
}
render <- function() {
  todo = pages |> filter(!file.exists(png), !file.exists(js))
  if (!nrow(todo)) return(0L)
  todo |> group_by(path) |> group_walk(function(d, g) {
    tmp = file.path(PNG, paste0(d$key, ".tmp.png"))
    pdftools::pdf_convert(g$path, format = "png", pages = d$page, filenames = tmp, dpi = DPI, verbose = FALSE)
    file.rename(tmp, d$png)
  })
  nrow(todo)
}

# ---- the chunks. Fixed once cut: a chunk is a file of keys; the state of its batch is written beside it. ------------
state_file <- function(n) file.path(BATCHES, sprintf("chunk_%03d.json", n))
read_state <- function(f) jsonlite::read_json(f, simplifyVector = TRUE)
write_state <- function(s) jsonlite::write_json(s, state_file(s$chunk), auto_unbox = TRUE, null = "null", pretty = TRUE)
states <- function() map(sort(list.files(BATCHES, "^chunk_\\d+\\.json$", full.names = TRUE)), read_state)
# At most CHUNK_PAGES pages and CHUNK_BYTES (plus a page) a chunk: cut by pages, then by bytes inside each cut.
cut_chunks <- function(attempt) {
  done = states()
  taken = unlist(map(keep(done, function(s) s$attempt == attempt), "keys"))
  todo = pages |> filter(!file.exists(js), !key %in% taken) |> mutate(bytes = file.size(png))
  if (!nrow(todo)) return(0L)
  first = if (attempt == 1L && !any(map_int(done, "chunk") > 0L)) FIRST_CHUNK else 0L
  todo = todo |> mutate(rest = row_number() > first, p = if_else(rest, (cumsum(rest) - 1L) %/% CHUNK_PAGES, -1L)) |> group_by(p) |>
    mutate(b = cumsum(bytes) %/% CHUNK_BYTES) |> ungroup() |> mutate(g = consecutive_id(p, b))
  base = max(c(0L, map_int(done, "chunk")))
  todo |> group_by(g) |> group_walk(function(d, k) write_state(list(chunk = base + k$g, attempt = attempt, keys = d$key, id = NULL, status = "cut", submitted = NULL, usd = NULL, paid = NULL)))
  n_distinct(todo$g)
}

# ---- the API -----------------------------------------------------------------------------------------------------
# patient: for the GETs, which may be repeated without harm. The POST is never sent again by itself.
req <- function(url, patient = FALSE) {
  r = httr2::request(url) |> httr2::req_headers(`x-api-key` = Sys.getenv("ANTHROPIC_API_KEY"), `anthropic-version` = API_VERSION, .redact = "x-api-key") |> httr2::req_timeout(1800)
  if (patient) httr2::req_retry(r, max_tries = 10, retry_on_failure = TRUE, is_transient = function(resp) httr2::resp_status(resp) %in% c(429, 500, 502, 503, 504, 529)) else httr2::req_retry(r, max_tries = 4)
}
one_request <- function(key) list(custom_id = key, params = list(model = MODEL, max_tokens = MAX_TOKENS, system = CONVERT_PROMPT, output_config = list(effort = "low"),
  messages = list(list(role = "user", content = list(list(type = "text", text = "Convert this page."),
    list(type = "image", source = list(type = "base64", media_type = "image/png", data = base64enc::base64encode(file.path(PNG, paste0(key, ".png"))))))))))
# The state says "sending" before the POST. A chunk found in that state after a stop may be with the API already.
submit <- function(s) {
  stopifnot(sum(file.size(file.path(PNG, paste0(s$keys, ".png")))) * 4 / 3 < 240e6)
  s$status = "sending"; s$submitted = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"); write_state(s)
  r = req(API) |> httr2::req_body_json(list(requests = map(s$keys, one_request)), auto_unbox = TRUE) |> httr2::req_perform() |> httr2::resp_body_json()
  s$id = r$id; s$status = "sent"; write_state(s)
  cat(sprintf("chunk %d sent: %d pages, batch %s\n", s$chunk, length(s$keys), s$id))
  s
}
# After a stop during submit: the batch of this size made since then is the chunk's, if there is exactly one.
adopt <- function(s) {
  b = req(paste0(API, "?limit=50"), patient = TRUE) |> httr2::req_perform() |> httr2::resp_body_json()
  known = unlist(map(states(), "id"))
  mine = keep(b$data, function(x) x$created_at >= s$submitted && sum(unlist(x$request_counts)) == length(s$keys) && !x$id %in% known)
  if (length(mine) > 1) stop(sprintf("chunk %d: %d batches could be it (%s). Put the right id in its state file with status sent.", s$chunk, length(mine), paste(map_chr(mine, "id"), collapse = ", ")))
  if (!length(mine)) { s$status = "cut"; write_state(s); cat(sprintf("chunk %d: the stopped send did not reach the API; it is cut again\n", s$chunk)); return(s) }
  s$id = mine[[1]]$id; s$status = "sent"; write_state(s)
  cat(sprintf("chunk %d: batch %s of the stopped send is taken up\n", s$chunk, s$id))
  s
}
wait_for <- function(s) {
  b = req(paste0(API, "/", s$id), patient = TRUE) |> httr2::req_perform() |> httr2::resp_body_json()
  if (identical(b$processing_status, "ended")) return(b)
  cat(sprintf("  %s chunk %d: %s, %d still in work\n", format(Sys.time(), "%H:%M"), s$chunk, b$processing_status, b$request_counts$processing))
  Sys.sleep(POLL_S)
  wait_for(s)
}
as_reading <- function(line, s) {
  r = jsonlite::fromJSON(line, simplifyVector = FALSE)
  m = r$result$message; u = m$usage
  ok = identical(r$result$type, "succeeded")
  text = if (ok) paste(map_chr(keep(m$content, function(b) identical(b$type, "text")), "text"), collapse = "") else NA_character_
  input = if (ok) u$input_tokens + (u$cache_creation_input_tokens %||% 0) + (u$cache_read_input_tokens %||% 0) else 0
  output = if (ok) u$output_tokens else 0
  error = if (ok) NULL else str_squish(paste(r$result$type, r$result$error$error$type %||% r$result$error$type %||% "", str_trunc(r$result$error$error$message %||% r$result$error$message %||% "", 200)))
  list(key = r$custom_id, error = error, finish = if (ok) m$stop_reason else NULL, served = if (ok) m$model else NULL, input = input, output = output,
       usd = input * PRICE[["input"]] + output * PRICE[["output"]], truncated = ok && identical(m$stop_reason, "max_tokens"), empty = ok && !nzchar(str_trim(text)),
       repeated = ok && repeats(text), batch = s$id, chunk = s$chunk, attempt = s$attempt, at = format(Sys.time()), text = text)
}
collect <- function(s) {
  b = wait_for(s)
  raw = file.path(BATCHES, sprintf("chunk_%03d_results.jsonl", s$chunk))
  req(b$results_url, patient = TRUE) |> httr2::req_perform(path = raw)
  d = map(read_lines(raw), as_reading, s = s)
  stopifnot(all(map_chr(d, "key") %in% s$keys))
  # A page that errored or expired on the first attempt keeps no reading, so that retry sends it again.
  walk(d, function(x) {
    if (!is.null(x$error) && s$attempt == 1L) return(invisible())
    jsonlite::write_json(x[names(x) != "text"], file.path(OUT, paste0(x$key, ".json")), auto_unbox = TRUE, null = "null", digits = NA)
    if (is.null(x$error)) write_file(enc2utf8(unwrap(x$text)), file.path(OUT, paste0(x$key, ".md")))
  })
  failed = sum(!map_lgl(d, function(x) is.null(x$error)))
  row = tibble(at = format(Sys.time()), chunk = s$chunk, attempt = s$attempt, batch = s$id, pages = length(s$keys), returned = length(d), failed = failed,
               truncated = sum(map_lgl(d, "truncated")), input = sum(map_dbl(d, "input")), output = sum(map_dbl(d, "output")), usd = sum(map_dbl(d, "usd")))
  write_csv(row, SPEND, append = file.exists(SPEND))          # a log; the money is counted from the state files
  s$status = "collected"; s$usd = row$usd; s$paid = length(d) - failed; write_state(s)
  cat(sprintf("chunk %d collected: %d of %d returned, %d failed, %d cut off at the token limit, $%.2f\n", row$chunk, row$returned, row$pages, row$failed, row$truncated, row$usd))
  if (failed > length(s$keys) / 2) stop(sprintf("chunk %d: %d of %d pages failed. Nothing more is sent.", s$chunk, failed, length(s$keys)))
  s
}

# ---- the cap -------------------------------------------------------------------------------------------------------
WORST <- 6000 * PRICE[["input"]] + MAX_TOKENS * PRICE[["output"]]      # the most a page can cost
spent <- function() sum(map_dbl(states(), function(x) x$usd %||% 0))
# A chunk may go out when (1) what is spent, plus every page out and this chunk at the most a page can cost, stays
#   under the cap, and (2) what is spent plus all pages not yet paid at MARGIN times the mean price so far does too.
#   Until FIRST_CHUNK pages are paid there is no mean to trust, and one chunk is out at a time.
may_send <- function(s) {
  st = states()
  n_in = function(which) sum(map_int(keep(st, function(x) x$status %in% which), function(x) length(x$keys)))
  open = n_in(c("sent", "sending")); cut = n_in("cut")
  paid = sum(map_dbl(st, function(x) x$paid %||% 0)); usd = spent()
  hard = usd + (open + length(s$keys)) * WORST
  if (paid < FIRST_CHUNK) return(open == 0 && hard <= CAP_USD)
  need = usd + (open + cut) * usd / paid * MARGIN
  need <= CAP_USD && hard <= CAP_USD
}
# One chunk after another in order. Before waiting for a chunk, the chunks after it go out as far as the cap allows.
top_up <- function() walk(keep(states(), function(x) x$status == "cut"), function(s) if (sum(map_chr(states(), "status") %in% c("sent", "sending")) < MAX_OPEN && may_send(s)) submit(s))
work <- function(n) {
  s = read_state(state_file(n))
  if (s$status == "collected") return(TRUE)
  if (s$status == "sending") s = adopt(s)
  top_up()
  s = read_state(state_file(n))
  if (s$status != "sent") {
    cat(sprintf("STOP before chunk %d: spent $%.2f; sending it could pass the cap of $%.0f. Nothing more is sent.\n", n, spent(), CAP_USD))
    return(FALSE)
  }
  collect(s)
  TRUE
}
work_all <- function() {
  n = map_int(states(), "chunk")
  ok = reduce(n, function(go, i) go && work(i), .init = TRUE)
  cat(sprintf("Spent so far: $%.2f of $%.0f. Pages with a reading: %d of %d.\n", spent(), CAP_USD, sum(file.exists(file.path(OUT, paste0(pages$key, ".md")))), nrow(pages)))
  invisible(ok)
}

# ---- the modes ----------------------------------------------------------------------------------------------------
if (mode == "plan") {
  cat(copy_test(), "readings copied from the trust test\n")
  cat(render(), "page images rendered\n")
  todo <- pages |> filter(!file.exists(js))
  test <- map(list.files(TEST_DIR, "\\.json$", full.names = TRUE), jsonlite::read_json) |> map_dbl(function(j) (j$input %||% 0) * PRICE[["input"]] + (j$output %||% 0) * PRICE[["output"]])
  cat(sprintf("%d pages in the library, %d to send, %.1f GB of images\n", nrow(pages), nrow(todo), sum(file.size(todo$png)) / 1e9))
  cat(sprintf("Batch price a page in the trust test: mean $%.5f, highest $%.5f. Projected: $%.2f; with the margin: $%.2f; cap $%.0f.\n", mean(test), max(test), nrow(todo) * mean(test), nrow(todo) * mean(test) * MARGIN, CAP_USD))
  write_csv(select(pages, key, path, page), file.path(ROOT, "pages.csv"))
} else {
  stopifnot(nzchar(Sys.getenv("ANTHROPIC_API_KEY")))
  LOCK <- file.path(ROOT, "lock")
  if (!suppressWarnings(dir.create(LOCK))) stop("verify/full/lock exists: another run is alive, or one was stopped. Check, then remove the folder by hand.")
  if (mode == "test") {
    stopifnot(!length(states()))
    s <- list(chunk = 0L, attempt = 1L, keys = head(pages$key[!file.exists(pages$js) & file.exists(pages$png)], 5), id = NULL, status = "cut", submitted = NULL, usd = NULL, paid = NULL)
    write_state(s)
    collect(submit(s))
    cat(sprintf("Spent so far: $%.4f\n", spent()))
  }
  if (mode == "run") {
    stopifnot(all(file.exists(pages$png) | file.exists(pages$js)))
    if (!any(map_int(states(), "attempt") == 2L)) cat(cut_chunks(1L), "chunks cut\n")
    work_all()
  }
  if (mode == "retry") {
    stopifnot(all(map_chr(states(), "status") == "collected"), !any(map_int(states(), "attempt") == 2L))
    cat(cut_chunks(2L), "chunks cut for the second attempt\n")
    work_all()
  }
  unlink(LOCK, recursive = TRUE)
}
