# Run from inside store/: Rscript --no-init-file tests/test_themes.R
# Reads the tags of the current SurvAI_Expert export; writes only to a temporary folder.
suppressMessages({
  library(dplyr)
  library(purrr)
  library(readr)
  library(tibble)
})
source("build/themes.R")

ok <- function(cond, what) {
  if (!isTRUE(cond)) stop("FAILED: ", what, call. = FALSE)
  cat("ok ", what, "\n")
}

mem <- "../SurvAI_Expert/data/store/mem/full"
tags_file <- file.path(mem, "passage_tags.rds")
before <- tools::md5sum(tags_file)
tags <- readRDS(tags_file)
passages <- readRDS(file.path(mem, "passages.rds"))$passage_id
t <- read_themes("themes")

problems <- theme_problems("themes")
if (length(problems)) print(problems)
ok(length(problems) == 0, "theme_problems() is empty")
ok(identical(t$theme$theme_id[is.na(t$theme$parent_id)], "total_survey_error"), "one root, total survey error")

topics <- read_csv("catalog/vocabulary.csv", show_col_types = FALSE) |> filter(facet == "topic") |> pull(value)
given <- t$member$value[t$member$facet == "topic"]
ok(length(topics) == 107 && identical(sort(given), sort(topics)), "each of the 107 topic values is assigned exactly once")
ok(setequal(t$member$value[t$member$facet == "topic" & t$member$theme_id == "no_theme"], c("course administration", "other")),
   "only 'course administration' and 'other' among topics have no theme")
# Where named topics must sit: a wrong line in theme_member.csv passes every structural check.
placed <- c("survey management and costs" = "size_and_cost", "algorithmic fairness" = "ml_methods", "coverage" = "coverage_frames",
            "nonprobability sampling" = "nonprobability", "replication variance methods" = "variance_estimation",
            "response rates" = "response_fieldwork", "data quality" = "framework_quality", "mode effects" = "modes_interviewers",
            "research ethics" = "ethics_experiments", "causal inference" = "causal_inference", "data visualization" = "visualisation",
            "record linkage" = "record_linkage", "found and big data" = "found_data", "privacy and disclosure" = "privacy_disclosure")
ok(identical(t$member$theme_id[match(paste("topic", names(placed)), paste(t$member$facet, t$member$value))], unname(placed)),
   "named topics sit under the planned themes")
words <- c("margin of error" = "estimators_intervals", "PSU" = "selection_methods", "design effect" = "size_and_cost",
           "raking" = "weighting_calibration", "sensitive questions" = "questionnaire_response")
ok(all(map2_lgl(names(words), words, \(w, id) identical(theme_lookup(w, "themes"), unname(id)))), "theme_lookup() finds the users' words")
ok(identical(theme_lookup("  Post-Stratification ", "themes"), "weighting_calibration") &&
     identical(theme_lookup("no such thing", "themes"), character(0)), "theme_lookup() ignores case and hyphens, and can find nothing")

out <- theme_tags(tags, "themes")
ok(identical(names(out), c("passage_id", "facet", "value")) && all(out$facet == "theme"), "theme_tags() returns theme rows only")
ok(nrow(out) > 0 && !anyDuplicated(out), "theme rows are distinct")
ok(all(out$value %in% t$theme$theme_id), "every theme row names a theme")
parents <- inner_join(out, t$theme, by = c("value" = "theme_id")) |> filter(!is.na(parent_id)) |> transmute(passage_id, value = parent_id)
ok(nrow(anti_join(parents, out, by = c("passage_id", "value"))) == 0, "every theme row has its parent row, so every ancestor")
direct <- inner_join(tags, t$member, by = c("facet", "value")) |> filter(theme_id != "no_theme") |> distinct(passage_id, value = theme_id)
ok(nrow(anti_join(direct, out, by = c("passage_id", "value"))) == 0, "every mapped tag has its own theme row")
ok(setequal(out$passage_id, direct$passage_id), "no passage gets a theme without a mapped tag")

small <- tibble(passage_id = c("a", "a", "a", "b"), facet = c("topic", "topic", "kind", "topic"),
                value = c("raking", "calibration", "formula", "other"))
ok(identical(theme_tags(small, "themes")$value, c("survey_statistics", "total_survey_error", "weighting_calibration")),
   "a hand example gives the leaf and both ancestors once, and nothing for 'other'")

ok(all(out$passage_id %in% passages), "no passage id outside the store")
merged <- bind_rows(tags, out)
ok(!"theme" %in% tags$facet && identical(as.data.frame(merged[seq_len(nrow(tags)), ]), as.data.frame(tags)) &&
     identical(tools::md5sum(tags_file), before), "existing tag rows are unchanged")

# Planted faults, each in its own copy of the files.
planted <- function(file, change, expect, what) {
  dir <- tempfile("themes")
  dir.create(dir)
  file.copy(list.files("themes", full.names = TRUE), dir)
  path <- file.path(dir, file)
  write_csv(change(read_csv(path, col_types = cols(.default = col_character()))), path, na = "")
  found <- theme_problems(dir, vocabulary = "catalog/vocabulary.csv")
  unlink(dir, recursive = TRUE)
  ok(any(startsWith(found, expect)), paste("caught:", what))
}
set_parent <- function(id, parent) \(x) mutate(x, parent_id = if_else(theme_id == id, parent, parent_id))
planted("theme.csv", set_parent("sample_design", "selection_methods"), "cycle through", "a planted cycle")
planted("theme.csv", set_parent("selection_methods", "no_such_theme"), "missing parent", "a missing parent")
planted("theme_member.csv", \(x) bind_rows(x, tibble(facet = "topic", value = "raking", theme_id = "missing_data")),
        "value assigned twice", "a doubly assigned topic")
planted("theme_member.csv", \(x) filter(x, value != "raking"), "value not assigned", "an unassigned topic")
planted("theme_alias.csv", \(x) bind_rows(x, tibble(theme_id = "missing_data", alias = "Raking")),
        "label or alias under two themes", "an alias under two themes")

per <- out |> count(value, name = "passages")
table <- tibble(theme_id = t$theme$theme_id, depth = lengths(theme_chains(t$theme)) - 1L) |>
  left_join(per, by = c("theme_id" = "value")) |>
  mutate(passages = coalesce(passages, 0L))
cat("\nPassages per theme (a passage counts once under each of its themes and their ancestors):\n")
cat(sprintf("%6d  %s%s", table$passages, strrep("  ", table$depth), table$theme_id), sep = "\n")
cat("\nPassages in the store:", length(passages), "\nPassages with no theme:", length(setdiff(passages, out$passage_id)),
    "\nTheme rows:", nrow(out), "\n\nAll checks passed.\n")
