# Run from inside store/: Rscript --no-init-file tests/make_gold_sections.R
# Writes tests/gold_sections_v2.csv, the section-level test questions for export_v2/full, from two parts.
#   Part A, by R alone: a gold.csv question whose gold_latex is exactly one formula of its document,
#   white space aside, gets that formula's passage (the kept one if it is an alias) and its section.
#   Part B: tests/gold_sections_written_v2.csv, drafted by a model and not checked by Kevin; its ids are
#   those of tests/gold_sections_written.csv, translated by tests/translate_gold_sections.R.
# split is tune or test, half and half by a fixed seed within part and answerable; a question that
#   appears twice stays on one side.

suppressPackageStartupMessages({
  library(dplyr)
  library(purrr)
  library(stringr)
  library(tibble)
  library(readr)
})
stopifnot("run from inside store/" = basename(getwd()) == "store")
source("tests/score.R")

SPLIT_SEED <- 20261223L
COLUMNS <- c("qid", "part", "question", "facts", "answerable", "section_ids", "passage_ids",
             "theme_id", "labelled_by", "how", "split")

read_full <- function(table) readRDS(file.path("export_v2/full", paste0(table, ".rds")))
squeeze <- function(x) str_remove_all(x, "\\s+")

part_a <- function(gold_path = "tests/gold.csv") {
  formulas = read_full("formulas")
  aliases = read_full("passage_aliases")
  map_of = read_full("passage_section")
  gold = gold_questions(gold_path, read_full("docs")$id) |> filter(!is.na(gold_latex), squeeze(gold_latex) != "")
  hits = map2(gold$doc_id, gold$gold_latex, \(doc, latex) which(formulas$doc_id == doc & squeeze(formulas$latex) == squeeze(latex)))
  n = lengths(hits)
  if (any(n != 1)) message("part A: ", sum(n != 1), " gold rows with gold_latex left out, not exactly one formula in the document: ",
                           paste0(gold$id[n != 1], " (", n[n != 1], " matches)", collapse = ", "))
  at = formulas$passage_id[unlist(hits[n == 1])]
  kept = coalesce(aliases$passage_id[match(at, aliases$alias_id)], at)
  section = map_of$section_id[match(kept, map_of$passage_id)]
  if (anyNA(section)) stop("A formula's passage has no section.", call. = FALSE)
  gold[n == 1, ] |>
    transmute(qid = paste0("A", id), part = "A", question, facts = "", answerable = TRUE,
              section_ids = section, passage_ids = kept, theme_id = "", labelled_by = "R exact match",
              how = "gold_latex equals one formula of the gold document, spaces removed")
}

part_b <- function(path = "tests/gold_sections_written_v2.csv") {
  read_csv(path, col_types = cols(.default = col_character(), answerable = col_logical()), na = character(), progress = FALSE)
}

add_split <- function(x, seed = SPLIT_SEED) {
  set.seed(seed, kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")
  sides = x |>
    distinct(part, answerable, question) |>
    mutate(split = sample(rep_len(c("tune", "test"), n())), .by = c(part, answerable))
  left_join(x, sides, by = c("part", "answerable", "question"), relationship = "many-to-one")
}

gold_sections <- bind_rows(part_a(), part_b()) |> add_split() |> select(all_of(COLUMNS))
write_csv(gold_sections, "tests/gold_sections_v2.csv", na = "")
message("tests/gold_sections_v2.csv: ", nrow(gold_sections), " rows")
print(count(gold_sections, part, answerable, split))
