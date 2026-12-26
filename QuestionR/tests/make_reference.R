# make_reference.R: writes tests/reference_prompts.rds, what smoke.R compares the prompts with. No
# model is called. Run from inside QuestionR/, and only when a change to what is sent is meant:
#   Rscript --no-init-file tests/make_reference.R write
# Without "write" it says what differs and writes nothing. The rule lines the one-model path sent
# (rules_before) are kept as they are in the file.

source("tests/load.R")
source("tests/write_fixtures.R")
source("tests/review_fixtures.R")

path <- file.path("tests", "reference_prompts.rds")
old <- readRDS(path)
forms <- list(
  attitudinal = list(task = "attitudinal", research_question = "Trust in local services",
                     construct = "Trust in the town council", population = "Adults in [town]",
                     country = "[country]", modes = c("web", "telephone"), n_items = 3L),
  behavioral = list(task = "behavioral", research_question = "Use of buses", construct = "Bus use",
                    population = "Adults", modes = "web", n_items = 2L, reference_period = "the past 7 days"),
  sensitive = list(task = "sensitive", research_question = "Gambling", construct = "Gambling frequency",
                   population = "Adults", modes = "face_to_face", n_items = 2L),
  evaluate = list(task = "evaluate", research_question = "Satisfaction with services", population = "Adults",
                  modes = "web", questionnaire = "Q1. How satisfied are you with the bus and the train?\n1 Very\n2 Not\n\nQ2. Do you own a car?\n1 Yes\n2 No"))
rules_before <- old$rules_before %||% purrr::map(old[c("attitudinal", "behavioral", "sensitive", "evaluate")], function(x)
  unique(unlist(purrr::map(x, function(p) grep("^- ", strsplit(p$system, "\n", fixed = TRUE)[[1]], value = TRUE)))))
new <- c(purrr::map(forms[names(forms) != "evaluate"], ref_write),
         list(evaluate = ref_review(forms$evaluate), rules_before = rules_before, skills_sha = skill_shas(),
              `_meta` = "Written by tests/make_reference.R: what the team is sent."))

changed <- purrr::keep(setdiff(names(new), "_meta"), function(k) !identical(new[[k]], old[[k]]))
cat("Differs from the file:", if (length(changed)) paste(changed, collapse = ", ") else "nothing", "\n")
if (identical(commandArgs(trailingOnly = TRUE), "write")) {
  saveRDS(new, path, version = 3)
  cat("Written:", path, "\n")
} else cat("Nothing written. Name write to write it.\n")
