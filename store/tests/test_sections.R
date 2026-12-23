# Run from inside store/:  Rscript --no-init-file tests/test_sections.R
# Checks build/sections.R on toy documents and on the passages of ../SurvAI_Expert. Prints counts only.

suppressPackageStartupMessages({ library(tidyverse) })
source("build/sections.R")

check <- function(ok, label) {
  if (!isTRUE(ok)) stop("FAILED: ", label, call. = FALSE)
  cat("ok  ", label, "\n", sep = "")
}

# ---- toy documents -------------------------------------------------------------------------------
toy <- function(chars, heading = "A", doc = "d", pages = "", num = seq_along(chars)) {
  tibble(passage_id = sprintf("%s#p%d", doc, num), doc_id = doc, heading_path = heading, pages = pages,
         text = strrep("x", chars))
}
# Passages per section, in order.
sizes <- function(p, ...) rle(section_map(p, ...)$section_id)$lengths

check(identical(sizes(toy(c(2000, 2000, 1))), c(2L, 1L)), "cap: 4000 characters fit, the next one opens a section")
check(identical(sizes(toy(c(2000, 2001))), c(1L, 1L)), "cap: 4001 characters do not fit")
check(identical(sizes(toy(c(100, 5000, 100))), c(1L, 1L, 1L)), "a passage larger than the cap is a section of its own")
check(identical(sizes(toy(c(800, 800, 100), c("A", "A", "B"))), c(2L, 1L)), "top heading changes at 1600: closes")
check(identical(sizes(toy(c(1500, 100), c("A", "B"))), c(1L, 1L)), "top heading changes at exactly 1500: closes")
check(identical(sizes(toy(c(700, 799, 100), c("A", "B", "B"))), 3L), "top heading changes below 1500: stays open")
check(identical(sizes(toy(c(1600, 100), c("A > x", "A > y"))), 2L), "a change below the top heading does not close")
check(identical(sizes(toy(c(100, 100), "A"), cap = 150L), c(1L, 1L)) &&
        identical(sizes(toy(c(100, 100), c("A", "B")), min = 100L), c(1L, 1L)), "cap and min are arguments")

two <- bind_rows(toy(100, doc = "a#1"), toy(c(100, 100), doc = "b"))
check(identical(section_map(two)$section_id, c("a#1#s0001", "b#s0001", "b#s0001")),
      "a section never crosses documents; ids are <doc_id>#s0001, also when the doc id holds '#'")
shuffled <- toy(c(3000, 3000, 3000), num = c(1, 2, 10))[c(3, 1, 2), ]
check(identical(section_map(shuffled)$passage_id, c("d#p1", "d#p2", "d#p10")) &&
        identical(section_map(shuffled)$section_id, sprintf("d#s%04d", 1:3)), "passage-id order is numeric, not row order")
check(nrow(section_map(toy(numeric(), character(), character(), character()))) == 0, "no passages give an empty map")

heading_of <- function(h) { p = toy(rep(10, length(h)), h); section_table(p, section_map(p))$heading }
check(identical(heading_of(c("A > x > 1", "A > x > 2")), "A > x"), "heading: the longest common prefix")
check(identical(heading_of(c("Ab > x", "Abc")), "Ab > x"), "heading: whole levels only, else the first passage's")
check(identical(heading_of(c("", "B")), ""), "heading: an empty first heading with nothing shared stays empty")
pages_of <- function(pg) { p = toy(rep(10, length(pg)), pages = pg); section_table(p, section_map(p))$pages }
check(identical(pages_of(c("p. 2", "", "pp. 3-5", "")), "pp. 2-5"), "pages: first label to last, empty ones skipped")
check(identical(pages_of(c("p. 7", "p. 7")), "p. 7") && identical(pages_of(c("", "")), ""), "pages: one page, or none")

p <- toy(c(3000, 2000, 100)) |> mutate(text = c("one", "two", "three") |> str_pad(c(3000, 2000, 100), "right", "."))
m <- section_map(p)
check(identical(section_text(p, m, c("d#s0002", "d#s0001")),
                c(paste(p$text[2], p$text[3], sep = "\n\n"), p$text[1])),
      "section_text joins the passages of each id, in the order asked")
check(identical(section_text(p, m, character()), character()) &&
        inherits(try(section_text(p, m, "d#s0009"), silent = TRUE), "try-error"),
      "section_text: no ids give nothing, an unknown id stops")

# ---- the real passages ---------------------------------------------------------------------------
P <- readRDS("../SurvAI_Expert/data/store/mem/full/passages.rds")
map <- section_map(P)
tab <- section_table(P, map)

check(nrow(P) == 10214 && n_distinct(P$passage_id) == 10214, "10,214 passages, ids distinct")
check(nrow(map) == nrow(P) && !anyDuplicated(map$passage_id) && setequal(map$passage_id, P$passage_id),
      "every passage id is in the map exactly once and unchanged")

# Each passage with its place in its document, worked out here and not taken from sections.R.
placed <- P |>
  mutate(num = as.integer(sub("^.*#p", "", passage_id))) |>
  arrange(doc_id, num) |>
  mutate(pos = row_number(), .by = doc_id) |>
  left_join(map, by = "passage_id")
per <- placed |>
  summarise(docs = n_distinct(doc_id), gap = any(diff(pos) != 1), n = n(), chars = sum(nchar(text)), .by = section_id)
check(all(per$docs == 1) && all(str_remove(per$section_id, "#s\\d{4}$") == placed$doc_id[match(per$section_id, placed$section_id)]),
      "every section lies in one document and is named after it")
check(!any(per$gap), "the passages of every section are consecutive")
check(all(per$chars[per$n > 1] <= 4000), "no section of several passages exceeds 4,000 characters")

# Every passage after a document's first: a new section only for a reason, and no reason missed.
steps <- placed |>
  mutate(size = nchar(text), top = sub(" > .*$", "", heading_path)) |>
  mutate(held = cumsum(size), .by = section_id) |>
  mutate(new = section_id != lag(section_id),
         due = lag(held) + size > 4000 | (top != lag(top) & lag(held) >= 1500), .by = doc_id) |>
  filter(pos > 1)
check(identical(steps$new, steps$due), "a section opens exactly when the cap or the top-heading rule says so")

check(identical(tab$section_id, unique(map$section_id)) && sum(tab$n_passages) == nrow(P) &&
        sum(tab$chars) == sum(nchar(P$text)), "the table has one row a section and loses no passage or character")
check(identical(names(tab), c("section_id", "doc_id", "heading", "first_passage", "last_passage", "n_passages",
                              "chars", "pages")), "the table has the interface's columns")
check(identical(map, section_map(P)) && identical(tab, section_table(P, map)), "two runs give the same result")
set.seed(1)
P_mixed <- P[sample(nrow(P)), ]
check(identical(map, section_map(P_mixed)) && identical(tab, section_table(P_mixed, map)),
      "the row order of the input does not matter")
some <- tab$section_id[c(1, 500, nrow(tab))]
check(identical(nchar(section_text(P, map, some)),
                as.integer(tab$chars[c(1, 500, nrow(tab))] + 2L * (tab$n_passages[c(1, 500, nrow(tab))] - 1L))),
      "section_text holds every character of the section, plus a blank line between passages")

TRIAL <- 3967L
cat("\nsections at 4000/1500: ", nrow(tab), " (trial ", TRIAL, ", difference ", nrow(tab) - TRIAL, ")\n", sep = "")
check(abs(nrow(tab) - TRIAL) <= 0.01 * TRIAL, "the count is within 1% of the trial's")

summary_row <- function(cap, min) {
  t = section_table(P, section_map(P, cap, min))
  q = function(x, pr) unname(quantile(x, pr, type = 1))
  tibble(cap = cap, min = min, sections = nrow(t), one_passage = sum(t$n_passages == 1),
         n_med = q(t$n_passages, .5), n_p90 = q(t$n_passages, .9), n_max = max(t$n_passages),
         chars_med = q(t$chars, .5), chars_p90 = q(t$chars, .9), chars_max = max(t$chars),
         over_cap = sum(t$chars > cap))
}
cat("\n")
print(as.data.frame(bind_rows(summary_row(4000L, 1500L), summary_row(6000L, 2000L))), row.names = FALSE)
cat("(n_: passages in a section; chars_: characters in a section; over_cap: single passages above the cap)\n")
cat("\nAll checks passed.\n")
