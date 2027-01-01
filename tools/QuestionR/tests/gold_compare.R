# gold_compare.R: puts gold runs side by side. No model is called and nothing is written.
# Run from inside QuestionR/, naming two or more run folders, each as label=folder:
#   Rscript --no-init-file tests/gold_compare.R before=<folder> with=<folder>
# A folder is one that tests/gold_test.R wrote (flags.csv and matches.csv). tests/GOLD_COMPARISON.md
#   says which runs to make and how to read the table.

suppressPackageStartupMessages({ library(dplyr); library(purrr); library(tidyr) })

# The checks of the response-scales skill, to see how often they are the ones cited.
SCALE_CHECKS <- c("one_dimension_one_wording", "balanced_sides", "middle_on_purpose", "dont_know_apart",
                  "numbers_agree_with_labels", "no_false_precision")

# One run as a named vector of counts.
run_counts <- function(folder) {
  need = file.path(folder, c("flags.csv", "matches.csv"))
  if (!all(file.exists(need))) stop("Not a finished gold run (no flags.csv or matches.csv): ", folder, call. = FALSE)
  flags = utils::read.csv(need[1], colClasses = "character")
  matches = utils::read.csv(need[2], colClasses = "character", na.strings = character(0)) |> mutate(found = match != "none")
  controls = filter(flags, set == "control")
  flawed = filter(flags, set == "flawed")
  by_type = matches |> summarise(n = paste0(sum(found), " of ", n()), .by = type)
  c(`Planted faults found` = paste0(sum(matches$found), " of ", nrow(matches)),
    `  found as "fix"` = as.character(sum(matches$found & matches$flag_level == "fix")),
    set_names(by_type$n, paste0("  ", by_type$type)),
    `Matches a person checked` = paste0(sum(matches$found & nzchar(trimws(matches$checked_by))), " of ", sum(matches$found)),
    `Flags on the 20 flawed questions` = as.character(nrow(flawed)),
    `Flags on the 7 well-tested questions` = as.character(nrow(controls)),
    `  of them "fix"` = as.character(sum(controls$level == "fix")),
    `  well-tested questions with a "fix"` = as.character(n_distinct(controls$item[controls$level == "fix"])),
    `Flags citing a response-scales check` = as.character(sum(flags$check %in% SCALE_CHECKS)),
    `  of them on well-tested questions` = as.character(sum(controls$check %in% SCALE_CHECKS)))
}

# The table: one row per count, one column per run.
compare_runs <- function(folders) {
  imap(folders, function(folder, label) tibble(what = names(run_counts(folder)), run = label, value = unname(run_counts(folder)))) |>
    bind_rows() |>
    pivot_wider(names_from = run, values_from = value, values_fill = "")
}

if (!interactive()) {
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) < 2L || !all(grepl("^[^=]+=.+$", args)))
    stop("Name two or more runs as label=folder, for example before=tests/gold_runs/<folder> with=tests/gold_runs/<folder>.", call. = FALSE)
  folders <- set_names(sub("^[^=]+=", "", args), sub("=.*$", "", args))
  print(as.data.frame(compare_runs(folders)), row.names = FALSE, right = FALSE)
}
