# Run from inside store/:  Rscript --no-init-file tests/translate_gold_sections.R
# Writes tests/gold_sections_written_v2.csv: tests/gold_sections_written.csv (drafted by a model, not
#   checked by Kevin) with the ids of the store built from markdown_v2/. A passage keeps its number in its
#   document, so its id is translated by catalog_v2/provenance.csv alone. A section does not always keep
#   its number (corrected pages moved some section breaks), so a question's sections are the sections its
#   passages lie in now. Nothing is judged again: the labels are the same passages as before.
# The first file is not changed. Stops if a passage is not in the store.

suppressPackageStartupMessages({ library(dplyr); library(purrr); library(stringr); library(readr) })
stopifnot("run from inside store/" = basename(getwd()) == "store")

read_text <- function(path) read_csv(path, col_types = cols(.default = col_character()), na = character(), progress = FALSE)
pv <- read_text("catalog_v2/provenance.csv")
map_of <- readRDS("export_v2/full/passage_section.rds")
short <- function(id) sprintf("%s.p%s", pv$doc[match(str_remove(id, "#[^#]*$"), pv$legacy_id)], str_extract(id, "\\d+$"))
parts <- function(x) map(str_split(x, ";"), function(v) v[nzchar(v)])

written <- read_text("tests/gold_sections_written.csv")
passages <- map(parts(written$passage_ids), short)
if (!all(unlist(passages) %in% map_of$passage_id)) stop("A labelled passage is not in export_v2/full.", call. = FALSE)
sections <- map(passages, function(p) unique(map_of$section_id[match(p, map_of$passage_id)]))
moved <- sum(lengths(sections) != lengths(parts(written$section_ids)))
out <- written |> mutate(passage_ids = map_chr(passages, paste, collapse = ";"), section_ids = map_chr(sections, paste, collapse = ";"))
write_csv(out, "tests/gold_sections_written_v2.csv", na = "")
message("tests/gold_sections_written_v2.csv: ", nrow(out), " rows, ", length(unlist(passages)), " passages in ", length(unlist(sections)),
        " sections; ", moved, " questions have another number of sections than before")
