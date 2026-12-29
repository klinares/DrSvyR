# Scores and report of the paid readers: Gemma and Qwen4 on OpenRouter, Haiku and Sonnet on the Claude API. No model call.
#   Every pair of existing, local (qwen4 through Ollama), gemma, qwen, haiku, sonnet (5.5) and sonnet_5_6, by the rules of verify_render.R.
#   Writes verify/or_pairs.csv (a row a page and pair), verify/or_readers.csv (a row a page and reader),
#   verify/or_sides.csv (what each Sonnet has where the existing reading and Haiku differ) and
#   ../planning/checks_2026-12-28/openrouter_readers.md. Reads the review pack's files and changes none.
# Run from store/:  Rscript --no-init-file build/verify_openrouter_score.R          # about 3 minutes
#                   Rscript --no-init-file build/verify_openrouter_score.R report   # the report alone, from the .csv files

suppressPackageStartupMessages(library(tidyverse))
source("build/verify_text.R")
source("build/verify_render.R")

OUT <- "../planning/checks_2026-12-28/openrouter_readers.md"
LABEL <- c(existing = "existing", local = "local Qwen4", gemma = "Gemma 4 31B", qwen = "Qwen4 35B-A3B", haiku = "Haiku 5.5", sonnet = "Sonnet 5.5", sonnet_5_6 = "Sonnet 5.6")
PAIRS <- tribble(~a, ~b, "existing", "gemma", "existing", "qwen", "existing", "local", "local", "gemma", "local", "qwen", "gemma", "qwen",
                 "existing", "haiku", "qwen", "haiku", "local", "haiku", "gemma", "haiku",
                 "existing", "sonnet", "haiku", "sonnet", "qwen", "sonnet", "local", "sonnet", "gemma", "sonnet",
                 "existing", "sonnet_5_6", "haiku", "sonnet_5_6", "sonnet", "sonnet_5_6", "qwen", "sonnet_5_6", "local", "sonnet_5_6", "gemma", "sonnet_5_6")
DIRS <- c(local = "verify/qwen", gemma = "verify/or_gemma", qwen = "verify/or_qwen", haiku = "verify/haiku", sonnet = "verify/sonnet", sonnet_5_6 = "verify/sonnet_5_6")
STRATA <- c("lecture", "lab", "assignment", "reading_slides", "first 90 pages", "textbook", "all sampled")

cell_text <- function(x) map_chr(x, function(x) stream_of(segments(x)))
# Letters typed one by one inside a formula: "t a k i n g". Three or more, each a letter alone.
SPACED_RX <- "(?<![A-Za-z\\\\])[A-Za-z](?:[ ~]+[A-Za-z]){2,}(?![A-Za-z])"
# The same piece of 2 to 60 characters, with a letter or digit in it, 15 times or more in a row.
repeats <- function(x) { m = str_extract_all(x, "(?s)(.{2,60}?)\\1{14,}")[[1]]; any(str_detect(m, "[\\p{L}\\p{N}]")) }
# An equation number: (9.38) or (4) at the right end of a line of the text layer, after a gap.
EQ_LAYER_RX <- "(?m)\\S[ ]{3,}\\((\\d{1,2}(?:\\.\\d+)*[a-z]?)\\)[ ]*$|^[ ]{20,}\\((\\d{1,2}(?:\\.\\d+)*[a-z]?)\\)[ ]*$"
labels_in <- function(md, k) str_count(md, fixed(paste0("(", k, ")"))) + str_count(md, fixed(paste0("\\tag{", k, "}")))

prepare <- function(md) {
  seg = segments(md)
  tex = seg$tex[seg$kind == "math"]
  list(md = md, seg = seg, num = numbers_in(unlist(seg$tok)), cells = cells_of(md, cell_text),
       katex_fail = sum(is.na(seg$html[seg$kind == "math"])), spaced = sum(str_detect(tex, SPACED_RX)))
}
meta_of <- function(who, key) {
  if (who == "existing") return(tibble(failed = FALSE))
  j = jsonlite::read_json(file.path(DIRS[[who]], paste0(key, ".json")))
  tibble(failed = !is.null(j$error) || isTRUE(j$truncated) || isTRUE(j$empty), cut_off = isTRUE(j$truncated), input = j$input %||% NA, output = j$output %||% NA,
         usd = j$usd %||% NA, seconds = j$seconds %||% NA, provider = j$provider %||% NA)
}
read_all <- function(key, path, page, markdown, ...) {
  base = readings(key, path, page, markdown)
  ks = counter_here(layer_of(path), page)
  or = map(DIRS[names(DIRS) != "local"], function(d) { f = file.path(d, paste0(key, ".md")); if (file.exists(f)) drop_page_number(read_utf8(f), page, ks) else "" })
  c(list(existing = base$e, local = base$q), or)
}
score_pair <- function(a, b) {
  fa = formulas_against(a$seg, b$seg); fb = formulas_against(b$seg, a$seg)
  nt = c(n_distinct(a$cells$table), n_distinct(b$cells$table))
  j = if (nt[1] == nt[2]) full_join(a$cells, b$cells, by = c("table", "row", "col"), suffix = c("_a", "_b"))
  none = cell_text("")
  tibble(math_a = nrow(fa), math_b = nrow(fb), math_a_only = sum(fa$differs), math_b_only = sum(fb$differs),
         num_a = length(a$num), num_b = length(b$num), num_a_only = length(left_over(a$num, b$num)), num_b_only = length(left_over(b$num, a$num)),
         tables_a = nt[1], tables_b = nt[2], structure_differs = nt[1] != nt[2], cells = if (is.null(j)) 0L else nrow(j),
         cells_agreed = if (is.null(j)) 0L else sum(coalesce(j$cell_a, none) == coalesce(j$cell_b, none)))
}
# Where e (existing) and h (Haiku) differ, item by item, what s (Sonnet) has. A formula or number that only one
#   of them has: does Sonnet have it too? A cell that differs: whose is Sonnet's? Cells need the same number of tables in all three.
sides_of <- function(e, h, s) {
  has = function(a, b) { x = formulas_against(a$seg, b$seg); y = formulas_against(a$seg, s$seg); c(sum(x$differs), sum(x$differs & !y$differs)) }
  fe = has(e, h); fh = has(h, e)
  ne = left_over(e$num, h$num); nh = left_over(h$num, e$num)
  nt = map_int(list(e, h, s), function(x) n_distinct(x$cells$table))
  none = cell_text("")
  k = if (n_distinct(nt) == 1) reduce(list(rename(e$cells, e = cell), rename(h$cells, h = cell), rename(s$cells, s = cell)), full_join, by = c("table", "row", "col")) |>
    mutate(across(c(e, h, s), function(x) coalesce(x, none))) |> filter(e != h)
  tibble(formula_e = fe[1], formula_e_too = fe[2], formula_h = fh[1], formula_h_too = fh[2],
         number_e = length(ne), number_e_too = n_shared(ne, left_over(s$num, h$num)), number_h = length(nh), number_h_too = n_shared(nh, left_over(s$num, e$num)),
         cell = if (is.null(k)) 0L else nrow(k), cell_as_e = if (is.null(k)) 0L else sum(k$s == k$e), cell_as_h = if (is.null(k)) 0L else sum(k$s == k$h))
}
one_page <- function(key, path, page, markdown, ...) {
  md = read_all(key, path, page, markdown)
  meta = map(set_names(names(md)), meta_of, key = key)
  # A reply cut off in a loop is not compared: its thousands of repeats say nothing about the page.
  p = imap(md, function(x, who) prepare(if (meta[[who]]$failed) "" else x))
  eq = str_match_all(layer_of(path)[page], EQ_LAYER_RX)[[1]]
  k = coalesce(eq[, 2], eq[, 3])
  uk = unique(k)
  need = map_int(uk, function(k) str_count(layer_of(path)[page], fixed(paste0("(", k, ")"))))
  readers = imap(p, function(x, who) bind_cols(tibble(key, reader = who, repeated = repeats(md[[who]])), meta[[who]],
    tibble(formulas = sum(x$seg$kind == "math"), katex_fail = x$katex_fail, spaced = x$spaced, eq_numbers = length(uk), eq_dropped = sum(map_int(uk, function(k) labels_in(x$md, k)) < need)))) |> list_rbind()
  pairs = pmap(PAIRS, function(a, b) bind_cols(tibble(key, a, b, failed = meta[[a]]$failed || meta[[b]]$failed), score_pair(p[[a]], p[[b]]))) |> list_rbind()
  list(readers = readers, pairs = pairs, sides = map(c("sonnet", "sonnet_5_6"), function(s) bind_cols(tibble(key, third = s), sides_of(p$existing, p$haiku, p[[s]]))) |> list_rbind())
}

smp <- read_csv("verify/sample.csv", show_col_types = FALSE)
score_all <- function() {
  r = pmap(select(smp, key, path, page, markdown), one_page)
  add = function(d) left_join(d, select(smp, key, stratum, weight), by = "key")
  write_csv(add(list_rbind(map(r, "readers"))), "verify/or_readers.csv")
  write_csv(add(list_rbind(map(r, "sides"))), "verify/or_sides.csv")
  add(list_rbind(map(r, "pairs"))) |> mutate(flagged = failed | math_a_only + math_b_only > 0 | structure_differs | cells_agreed < cells | num_a_only + num_b_only > 0) |>
    write_csv("verify/or_pairs.csv")
}
if (!identical(commandArgs(TRUE)[1], "report")) score_all()
readers <- read_csv("verify/or_readers.csv", show_col_types = FALSE); pairs <- read_csv("verify/or_pairs.csv", show_col_types = FALSE)
sides <- read_csv("verify/or_sides.csv", show_col_types = FALSE)

# ---- the report -----------------------------------------------------------------------------------------------

pct <- function(x) if_else(is.finite(x), sprintf("%.0f%%", 100 * x), "-")
md_table <- function(d) c(paste0("| ", paste(names(d), collapse = " | "), " |"), paste0("|", strrep("---|", ncol(d))),
                          pmap_chr(mutate(d, across(everything(), as.character)), function(...) paste0("| ", paste(c(...), collapse = " | "), " |")))
all_too <- function(d) bind_rows(d, mutate(filter(d, stratum != "textbook"), stratum = "first 90 pages"), mutate(d, stratum = "all sampled")) |> mutate(stratum = factor(stratum, STRATA))
wmean <- function(x, w) sum(x * w) / sum(w)

ok <- readers |> summarise(ok = !any(failed), .by = key) |> filter(ok) |> pull(key)
spend <- read_csv("verify/or_spend.csv", show_col_types = FALSE)
spend_haiku <- read_csv("verify/haiku_spend.csv", show_col_types = FALSE); spend_sonnet <- read_csv("verify/sonnet_spend.csv", show_col_types = FALSE)
spend_sonnet_5_6 <- read_csv("verify/sonnet_5_6_spend.csv", show_col_types = FALSE)
runs <- bind_rows(spend, spend_haiku, spend_sonnet, spend_sonnet_5_6) |> filter(mode == "all") |> mutate(reader = str_replace_all(str_extract(model, "gemma|qwen|haiku|sonnet-5-6|sonnet"), "-", "_")) |> summarise(wall = sum(wall_s), at_a_time = min(at_a_time), refused = sum(refused), .by = reader)
n_all <- nrow(read_csv("verify/frame.csv", show_col_types = FALSE, col_select = "page"))
engine <- function(d) d |> filter(reader != "existing") |>
  summarise(pages = n(), cut = sum(cut_off), repeated = sum(repeated), failed = sum(failed), input = median(input, na.rm = TRUE), output = median(output, na.rm = TRUE), usd_w = wmean(usd, weight), usd = sum(usd), sec_med = median(seconds), sec_mean = mean(seconds),
            sec_max = max(seconds), sec_w = wmean(seconds, weight), sec_sum = sum(seconds), .by = reader) |> left_join(runs, by = "reader") |>
  mutate(in_flight = sec_sum / wall, hours = if_else(reader == "local", n_all * sec_w / 3600, n_all * sec_w / in_flight / 3600))
eng <- engine(readers)
pr <- function(d) d |> all_too() |> summarise(pages = n(),
    `pages with a difference` = pct(mean(flagged)),
    `formulas in one only` = sprintf("%d + %d of %d + %d", sum(math_a_only), sum(math_b_only), sum(math_a), sum(math_b)),
    `formulas agreed` = pct(1 - sum(math_a_only + math_b_only) / sum(math_a + math_b)),
    `numbers in one only` = sprintf("%d + %d of %d + %d", sum(num_a_only), sum(num_b_only), sum(num_a), sum(num_b)),
    `numbers agreed` = pct(1 - sum(num_a_only + num_b_only) / sum(num_a + num_b)),
    `table structure differs` = sum(structure_differs), `cells agreed` = sprintf("%d of %d (%s)", sum(cells_agreed), sum(cells), pct(sum(cells_agreed) / sum(cells))), .by = c(a, b, stratum))
agree <- pr(filter(pairs, key %in% ok)) |> arrange(match(paste(a, b), paste(PAIRS$a, PAIRS$b)), stratum)
name_pair <- function(a, b) paste(LABEL[a], "/", LABEL[b])
cell <- function(who, col, x, st) if (who == x) "-" else as.character(filter(agree, stratum == st, a == x & b == who | a == who & b == x)[[col]])
who3 <- c("gemma", "qwen", "haiku", "sonnet", "sonnet_5_6", "local")
paid <- 1:5
e <- function(col) set_names(eng[[col]], eng$reader)[who3]
# The pictures as they are sent, in base64, and how many batches of at most 256 MB they make.
png_mb <- sum(file.size(file.path("verify/png", paste0(smp$key, ".png")))) / nrow(smp) * n_all * 4 / 3 / 1e6
n_batches <- ceiling(png_mb / 250)
# Tokens an image takes on the Claude API at full size: a token for each 28 x 28 pixels, at most 4,784 and 2,576 pixels a side.
size <- map(file.path("verify/png", paste0(smp$key, ".png")), function(f) { b = readBin(f, "raw", 24); c(sum(as.integer(b[17:20]) * 256^(3:0)), sum(as.integer(b[21:24]) * 256^(3:0))) })
tiles <- map_dbl(size, function(x) prod(ceiling(x / 28)))
whole <- tiles <= 4784 & map_dbl(size, max) <= 2576
library_n <- format(n_all, big.mark = ",")
half <- function(who) sprintf("$%.2f", n_all * e("usd_w")[[who]] / 2)
batch_h <- sprintf("not measured; %d batches, most end within 1 h, limit 24 h", as.integer(n_batches))
wide <- function(d) d |> mutate(as_tibble(set_names(map(seq_along(who3), function(i) map_chr(v, i)), LABEL[who3]))) |> select(` ` = measure, all_of(unname(LABEL[who3])))
# The rows for one stratum: all sampled pages, or the textbook. The clock and the projections are for all.
rows_for <- function(st) {
  whole_run = st == "all sampled"
  d = if (whole_run) readers else filter(readers, stratum == st)
  g = engine(d); q = filter(d, key %in% ok)
  n = n_distinct(d$key)
  v = function(col) set_names(g[[col]], g$reader)[who3]
  total = function(col, who) sum(q[[col]][q$reader == who])
  agree_row = function(label, col, x) tibble(measure = label, v = list(map_chr(who3, cell, col = col, x = x, st = st)))
  bind_rows(tribble(~measure, ~v,
    "model", c("`google/gemma-4-31b-it`, OpenRouter", "`qwen/qwen4-35b-a3b`, OpenRouter", "`claude-haiku-5-5`, Claude API", "`claude-sonnet-5-5`, Claude API", "`claude-sonnet-5-6`, Claude API", "`qwen4:latest`, Ollama"),
    sprintf("cost, %d pages", n), c(sprintf("$%.4f", v("usd")[paid]), "0"),
    "cost a page", c(sprintf("$%.5f", v("usd")[paid] / n), "0"),
    "input / output tokens a page, median", sprintf("%.0f / %.0f", v("input"), v("output")),
    "seconds a page: median, mean, longest", sprintf("%.1f, %.1f, %.0f", v("sec_med"), v("sec_mean"), v("sec_max"))),
    if (whole_run) tribble(~measure, ~v,
    "wall clock, 120 pages", c(sprintf("%.0f s, %d at a time", v("wall")[paid], as.integer(v("at_a_time")[paid])), sprintf("%.0f min, one at a time", v("sec_sum")[["local"]] / 60)),
    "output limit, tokens", c("8,000", "8,000", "4,000", "4,000", "4,000", "8,000")),
    tribble(~measure, ~v,
    "failed (of these, cut off at the output limit)", sprintf("%d (%d)", as.integer(v("failed")), as.integer(v("cut"))),
    "repeated itself", as.character(v("repeated"))),
    agree_row("formulas agreed with existing", "formulas agreed", "existing"), agree_row("numbers agreed with existing", "numbers agreed", "existing"),
    agree_row("table structure differs from existing, pages", "table structure differs", "existing"), agree_row("cells agreed with existing", "cells agreed", "existing"),
    agree_row("pages with a difference from existing", "pages with a difference", "existing"),
    map(c("local", "qwen", "gemma", "haiku", "sonnet"), function(x) map(c("formulas", "numbers", "cells"), function(k) agree_row(paste(k, "agreed with", LABEL[[x]]), paste(k, "agreed"), x)) |> list_rbind()) |> list_rbind(),
    tribble(~measure, ~v,
    "formulas that do not render", map_chr(who3, function(w) sprintf("%d of %d", total("katex_fail", w), total("formulas", w))),
    "formulas with spaced-out letters", map_chr(who3, function(w) as.character(total("spaced", w))),
    "equation numbers dropped", map_chr(who3, function(w) sprintf("%d of %d", total("eq_dropped", w), total("eq_numbers", w)))),
    if (whole_run) tribble(~measure, ~v,
    sprintf("projected cost, %s pages, standard price", library_n), c(sprintf("$%.2f", n_all * v("usd_w")[paid]), "0"),
    sprintf("projected cost, %s pages, batch price", library_n), c("not looked at", "not looked at", half("haiku"), half("sonnet"), half("sonnet_5_6"), "-"),
    sprintf("projected wall clock, %s pages", library_n), sprintf("%.1f h", v("hours")),
    sprintf("projected wall clock, %s pages, in batches", library_n), c("not looked at", "not looked at", batch_h, batch_h, batch_h, "-"))) |> wide()
}
rows <- rows_for("all sampled"); rows_book <- rows_for("textbook")

# ---- where Haiku and the existing reading differ, whom does each Sonnet side with? --------------------------------
by_reason <- pairs |> filter(key %in% ok) |> transmute(key, stratum, pair = paste(a, b), formula = math_a_only + math_b_only, number = num_a_only + num_b_only, table = if_else(structure_differs, Inf, cells - cells_agreed))
side_pages_of <- function(third) {
  long = by_reason |> pivot_longer(c(formula, number, table), names_to = "reason", values_to = "d") |>
  bind_rows(by_reason |> transmute(key, stratum, pair, reason = "all three together", d = formula + number + table)) |> pivot_wider(names_from = pair, values_from = d) |>
  select(key, stratum, reason, eh = `existing haiku`, es = all_of(paste("existing", third)), hs = all_of(paste("haiku", third))) |> filter(eh > 0)
  long |> all_too() |> filter(stratum %in% c("all sampled", "first 90 pages", "textbook")) |>
  summarise(`pages where Haiku and existing differ` = n(), `Sonnet as existing` = sum(es == 0 & hs > 0), `Sonnet as Haiku` = sum(hs == 0 & es > 0), `as both` = sum(es == 0 & hs == 0), `as neither` = sum(es > 0 & hs > 0),
            `neither, nearer existing` = sum(es > 0 & hs > 0 & es < hs), `neither, nearer Haiku` = sum(es > 0 & hs > 0 & hs < es), `neither, as near` = sum(es > 0 & hs > 0 & hs == es), .by = c(stratum, reason)) |>
  arrange(match(stratum, c("all sampled", "first 90 pages", "textbook")), match(reason, c("formula", "number", "table", "all three together"))) |> rename(pages = stratum)
}
side_items_of <- function(s) sides |> filter(key %in% ok, third == s) |> select(-third) |> all_too() |> filter(stratum %in% c("all sampled", "first 90 pages", "textbook")) |> summarise(across(-c(key, weight), sum), .by = stratum) |>
  arrange(match(stratum, c("all sampled", "first 90 pages", "textbook"))) |>
  transmute(pages = stratum, `formulas only existing has: Sonnet has` = sprintf("%d of %d", formula_e_too, formula_e), `formulas only Haiku has: Sonnet has` = sprintf("%d of %d", formula_h_too, formula_h),
            `numbers only existing has: Sonnet has` = sprintf("%d of %d", number_e_too, number_e), `numbers only Haiku has: Sonnet has` = sprintf("%d of %d", number_h_too, number_h),
            `cells that differ` = cell, `Sonnet as existing` = cell_as_e, `Sonnet as Haiku` = cell_as_h, `as neither` = cell - cell_as_e - cell_as_h)
prov <- readers |> filter(reader %in% c("gemma", "qwen")) |> summarise(pages = n(), `cut off` = sum(cut_off), `input tokens, median` = median(input), `seconds, median` = sprintf("%.1f", median(seconds)), .by = c(reader, provider)) |>
  arrange(reader, desc(pages)) |> mutate(reader = LABEL[reader])
maths <- readers |> filter(key %in% ok) |> all_too() |> summarise(pages = n(), formulas = sum(formulas), `do not render` = sum(katex_fail), `spaced-out letters` = sum(spaced), `equation numbers on the page` = sum(eq_numbers), `dropped` = sum(eq_dropped), .by = c(reader, stratum)) |>
  arrange(match(reader, names(LABEL)), stratum) |> mutate(reader = LABEL[reader])
cost <- readers |> filter(!reader %in% c("existing", "local")) |> all_too() |> summarise(pages = n(), `input tokens` = sum(input), `output tokens` = sum(output), cost = sprintf("$%.4f", sum(usd)), `seconds, median` = sprintf("%.1f", median(seconds)), `cut off` = sum(cut_off), .by = c(reader, stratum)) |>
  arrange(reader, stratum) |> mutate(reader = LABEL[reader])
bad <- readers |> filter(failed) |> left_join(select(smp, key, page, markdown), by = "key") |> transmute(reader = LABEL[reader], file = basename(markdown), page, provider = coalesce(provider, "-"), `what happened` = if_else(coalesce(cut_off, FALSE), "repeated itself until cut off at 8,000 tokens", "call failed"))

lines <- c("# Gemma 4 31B, Qwen4 35B-A3B, Haiku 5.5, Sonnet 5.5 and Sonnet 5.6 as readers: numbers", "",
  sprintf("Written %s by `store/build/verify_openrouter_score.R`. Agreement is not accuracy: no reading has been judged right or wrong here, and the existing markdown is itself still to be adjudicated.", Sys.Date()), "",
  "## Side by side", "",
  sprintf("120 sampled pages. Cost, time and failures are over all 120. Agreement and the maths checks are over the %d pages that every reader finished.", length(ok)), "", md_table(rows), "",
  "The textbook alone:", "", md_table(rows_book), "",
  sprintf("- Spent in all, with one test page a model: $%.4f of the $2 cap on OpenRouter, on the Claude API $%.4f of the $1 cap for Haiku, $%.4f of the $3 cap for Sonnet 5.5 and $%.4f of the $3 cap for Sonnet 5.6 (from the tokens it reported, at $0.10 in and $0.50 out a million for Haiku, $2 and $10 for either Sonnet). Requests refused: %d.", sum(spend$usd), sum(spend_haiku$usd), sum(spend_sonnet$usd), sum(spend_sonnet_5_6$usd), sum(runs$refused)),
  sprintf("- How much of the page the Claude models received: the median input was %.0f tokens for Haiku, %.0f for Sonnet 5.5 and %.0f for Sonnet 5.6. By Anthropic's rule (a token for each 28 by 28 pixels, up to 4,784 tokens and 2,576 pixels a side), the page images take %.0f tokens at the median (%.0f to %.0f), and %d of 120 fit without being made smaller.", e("input")[["haiku"]], e("input")[["sonnet"]], e("input")[["sonnet_5_6"]], median(tiles), min(tiles), max(tiles), sum(whole)),
  "- A reply repeated itself when a piece of 2 to 60 characters stands 15 times or more in a row.",
  "- Batch prices on the Claude API are half the standard ones. A batch holds at most 256 MB, which the page images fill long before the 100,000-request limit; batch time was not measured, the 1 h and 24 h are Anthropic's.",
  "- `agreed` is the share of formulas (or numbers) of both readings that the other also has. Cells are compared by position, on pages where both have the same number of tables.",
  "- Projections weight each stratum to its share of the library, at the number of requests that were in flight on average. They rest on 120 pages; a few looping replies carry much of the time and the output tokens, so take them as rough. They assume that the service keeps its speed and prices for the whole run.", "",
  "## Who served the pages", "", "OpenRouter chose a provider for each request. The replies name it:", "", md_table(prov), "",
  "Settings on OpenRouter: the prompt, 150 dpi images, temperature 0, seed, and 8,000-token limit of the local run; thinking off (`reasoning.enabled = false`; no thinking tokens were returned). Only providers that accept all the settings were allowed, and none above a price ceiling (Gemma $0.40 in and $0.60 out a million tokens, Qwen $0.12 and $0.72), which kept the worst case under the cap. Requests went out in three batches of 40, so the wall clock includes the wait for the last pages of each batch.", "",
  "Haiku and both Sonnets came from the Claude API directly: the same prompt and images, effort `low`, 4,000 output tokens, three batches of 40. Thinking was off for Haiku and Sonnet 5.5. Sonnet 5.6 does not allow that, so it ran at effort `low` with thinking left to the model; its replies reported no thinking tokens. These models accept no temperature and no seed, so those differ from the other runs.", "",
  "## Failures", "", md_table(bad), "",
  "## Where Haiku and the existing reading differ, whom does each Sonnet side with?", "",
  sprintf("On the %d pages every reader finished. Siding is not a verdict: Haiku and the Sonnets come from the same maker and saw the same images, and may share mistakes.", length(ok)), "",
  "By page. `Sonnet as existing` means no difference from the existing reading for that reason on that page, and some from Haiku. A table counts when its structure or any cell differs.", "",
  "### Sonnet 5.6, by page", "", md_table(side_pages_of("sonnet_5_6")), "",
  "### Sonnet 5.5, by page", "", md_table(side_pages_of("sonnet")), "",
  "Checked by eye for Sonnet 5.5: on all 9 textbook pages where Sonnet has the same numbers as Haiku, both kept the running header at the top of the page (chapter or section, and page number) that the existing reading left out; on page 627 the existing reading also has five numbers from a chart that both left out. On the other pages, several numbers that only the existing reading and Sonnet 5.5 have are from footers or slide numbers that Haiku left out.", "",
  "Checked by eye for Sonnet 5.6: on the 10 textbook pages where it has the same numbers as Haiku, the numbers that the existing reading lacks are all from the running header (page number, and on most a chapter or section number), or on page 778 the page number at the foot. On page 627 it has the running header, as Haiku does, the five numbers from a chart that Haiku left out and the existing reading has, and the labels of the chart's axes, which neither of them has. On the first 90 pages, many of the numbers it shares with the existing reading alone are slide numbers, page numbers or years.", "",
  "One quirk of the scorer: three typed full stops inside a formula and `\\ldots` count as different, although kinds of dots were meant to count as the same. It adds two formulas to each side on page 46 of SURV740 Module Causal Inf2; that page also differs in a bold letter, so its place in the page counts does not change.", "",
  "By item. Sonnet can have an item that only one of the two has, or lack it. Cells are compared by position, on pages where all three have the same number of tables.", "",
  "### Sonnet 5.6, by item", "", md_table(side_items_of("sonnet_5_6")), "",
  "### Sonnet 5.5, by item", "", md_table(side_items_of("sonnet")), "",
  "## Cost and time by stratum", "", md_table(cost), "",
  "## Agreement by stratum", "", sprintf("On the %d pages every reader finished. Counts are first reading + second reading.", length(ok)), "", md_table(agree |> mutate(pair = name_pair(a, b), .before = 1) |> select(-a, -b)), "",
  "## Maths checks by stratum", "",
  "A formula has spaced-out letters when three or more letters stand one by one in what was typed (`t a k i n g`); it can still render the same. Equation numbers are those at the right end of a line in the PDF's text layer; one is dropped when the reading has it fewer times than the page.", "", md_table(maths))
write_lines(lines, OUT)
cat(lines, sep = "\n")
