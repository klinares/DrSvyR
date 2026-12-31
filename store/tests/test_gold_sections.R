# Run from inside store/, after tests/make_gold_sections.R:  Rscript --no-init-file tests/test_gold_sections.R
# Checks tests/gold_sections_v2.csv against export_v2/full. It cannot check that a label is right.

suppressPackageStartupMessages({
  library(dplyr)
  library(purrr)
  library(stringr)
  library(tibble)
  library(readr)
})
stopifnot("run from inside store/" = basename(getwd()) == "store")

FACTS <- list(weights = c("yes", "no", "unknown"), strata = c("yes", "no", "unknown"), cluster = c("yes", "no", "unknown"),
              replicates = c("yes", "no", "unknown"), fpc = c("yes", "no", "unknown"),
              mode = c("face_to_face", "telephone", "web", "mail", "mixed", "unknown"),
              sample_type = c("probability", "nonprobability", "unknown"))
RUN <- 8L   # words in a row that would count as quoting a passage
MODEL <- "model draft, not checked by Kevin"

ok <- function(pass, what) {
  if (!isTRUE(pass)) stop("FAILED: ", what, call. = FALSE)
  cat("ok  ", what, "\n", sep = "")
}
read_full <- function(table) readRDS(file.path("export_v2/full", paste0(table, ".rds")))
read_text <- function(path) read_csv(path, col_types = cols(.default = col_character()), na = character(), progress = FALSE)
items <- function(x) map(str_split(x, ";"), \(v) v[nzchar(v)])
words <- function(x) str_extract_all(str_to_lower(x), "[\\p{L}\\p{N}]+")

g <- read_text("tests/gold_sections_v2.csv")
ok(identical(names(g), c("qid", "part", "question", "facts", "answerable", "section_ids", "passage_ids",
                         "theme_id", "labelled_by", "how", "split")), "the columns are as specified")
ok(!anyDuplicated(g$qid) && all(nzchar(g$question)) && all(nzchar(g$how)), "qid is unique; every row has a question and a how")
ok(all(g$part %in% c("A", "B")) && all(g$answerable %in% c("TRUE", "FALSE")) && all(g$split %in% c("tune", "test")),
   "part, answerable and split hold known values")

written <- read_text("tests/gold_sections_written_v2.csv")
plain <- function(x) map(as.list(x), as.vector)   # without the parse record readr leaves on what it reads
ok(identical(plain(filter(g, part == "B")[names(written)]), plain(written)), "part B is gold_sections_written_v2.csv as it is now")

a <- filter(g, part == "A")
cat("part A rows: ", nrow(a), " (expected 31; make_gold_sections.R prints why any gold row is left out)\n", sep = "")
ok(nrow(a) >= 1 && nrow(a) <= 31, "part A has at most 31 rows and is not empty")
ok(all(a$labelled_by == "R exact match" & a$facts == "" & a$answerable == "TRUE"), "part A: labelled by R, no facts, answerable")

b <- filter(g, part == "B")
with_fact <- map_lgl(items(b$facts), \(f) any(!str_ends(f, "=unknown")))
n <- c(answerable = sum(b$answerable == "TRUE"), with_fact = sum(b$answerable == "TRUE" & with_fact), unanswerable = sum(b$answerable == "FALSE"))
cat(sprintf("part B: %d answerable (target 36), %d answerable with a fact (target 28), %d unanswerable (target 20)\n",
            n[["answerable"]], n[["with_fact"]], n[["unanswerable"]]))
ok(n[["answerable"]] >= 24 && n[["with_fact"]] >= 18 && n[["unanswerable"]] >= 12, "part B reaches the floors 24, 18 and 12")
ok(all(b$labelled_by == MODEL), "every model-written row says it was not checked by Kevin")

passage_section <- read_full("passage_section")
sections <- read_full("sections")
passages <- read_full("passages")
sids <- items(g$section_ids)
pids <- items(g$passage_ids)
yes <- g$answerable == "TRUE"
ok(all(unlist(sids) %in% sections$section_id), "every section id exists in export_v2/full")
ok(all(unlist(pids) %in% passages$passage_id), "every passage id exists in export_v2/full")
ok(all(lengths(sids)[yes] >= 1 & lengths(sids)[yes] <= 3 & lengths(pids)[yes] >= 1), "answerable rows have 1 to 3 sections and a passage")
ok(all(lengths(sids)[!yes] == 0 & lengths(pids)[!yes] == 0), "unanswerable rows have no section and no passage")
agree <- map2_lgl(sids, pids, \(s, p) setequal(s, passage_section$section_id[match(p, passage_section$passage_id)]))
ok(all(agree), "passage_ids and section_ids agree with passage_section")

facts <- unlist(items(g$facts))
parts <- str_split_fixed(facts, "=", 2)
ok(all(str_count(facts, "=") == 1) && all(parts[, 1] %in% names(FACTS)) && all(map2_lgl(parts[, 2], FACTS[parts[, 1]], \(v, set) v %in% set)),
   "facts use only the interface file's names and values")
ok(!any(map_lgl(items(g$facts), \(f) anyDuplicated(str_remove(f, "=.*$")) > 0)), "no fact is given twice in a row")
themes <- read_full("themes")$theme_id
ok(all(g$theme_id[g$theme_id != ""] %in% themes) && all(g$theme_id[g$part == "B" & yes] != ""), "themes exist, and every answerable part B row has one")

kinds <- count(g, split, answerable)
ok(nrow(kinds) == 4, "both splits hold answerable and unanswerable questions")

# All passages as one string of words, a bar between passages so that no run crosses from one to the next.
library_words <- paste0(" ", paste(map_chr(words(passages$text), \(w) paste(w, collapse = " ")), collapse = " | "), " ")
runs <- function(w) if (length(w) < RUN) character() else map_chr(seq_len(length(w) - RUN + 1L), \(i) paste(w[i:(i + RUN - 1L)], collapse = " "))
quoting <- map_lgl(words(g$question), \(w) any(map_lgl(runs(w), \(r) grepl(paste0(" ", r, " "), library_words, fixed = TRUE))))
if (any(quoting)) cat("questions sharing a run with a passage: ", toString(g$qid[quoting]), "\n", sep = "")
ok(!any(quoting), "no question shares an 8-word run with any passage in the store")
# The check must be able to fail: a run taken from a passage is found.
probe <- runs(words(passages$text[which(lengths(words(passages$text)) >= RUN)[1]])[[1]])[1]
ok(grepl(paste0(" ", probe, " "), library_words, fixed = TRUE), "the quoting check finds a run that is in a passage")

cat("All checks passed.\n")
