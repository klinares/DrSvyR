# compile_r_packages.R
# One list of R packages: every survey-methods package in the landscape review
# (cran_survey_packages.csv) joined to every package named in the coursework,
# the DrSvyR tools and the survey projects (r_packages_census.csv).
#
# Run after scan_r_packages.R:
#   Rscript --no-init-file D:/repos/SurvAI_brainstorm/data/compile_r_packages.R
# Tested: 2026-12-21, R 4.6.1 on Windows.
# One network call: the CRAN package database (titles and versions).
#
# Who assigned what
#   arm, task  : the landscape review (a research agent); four rows overridden
#                and three misfiled packages removed, all listed below
#   role       : my own grouping of the general-purpose packages (hand-written lookup)
#   purpose    : the package's own CRAN title where CRAN has one

suppressPackageStartupMessages({
  library(dplyr); library(purrr); library(stringr)
  library(tibble); library(tidyr); library(readr)
})

DIR <- "D:/repos/SurvAI_brainstorm/data"

census    <- read_csv(file.path(DIR, "r_packages_census.csv"), show_col_types = FALSE)
landscape <- read_csv(file.path(DIR, "cran_survey_packages.csv"), show_col_types = FALSE)

cran_db <- tryCatch(
  tools::CRAN_package_db() |>
    as_tibble(.name_repair = "minimal") |>
    select(package = Package, cran_version = Version, cran_title = Title) |>
    distinct(package, .keep_all = TRUE) |>
    mutate(cran_title = str_squish(cran_title)),
  error = function(e) tibble(package = character(), cran_version = character(),
                             cran_title = character())
)

# Survey-methods packages the landscape review missed but the coursework uses.
extra_survey <- tribble(
  ~package,       ~arm,             ~task,                         ~purpose,
  "SDAResources", "representation", "sample design and selection", "Data sets and functions for Lohr, Sampling: Design and Analysis (3rd ed.)",
  "srvyrexploR",  "representation", "estimation and variance",     "Data sets for the tidy survey book (GitHub only, tidy-survey-r/srvyrexploR)",
  "mixgb",        "representation", "nonresponse and missing data", "Multiple imputation through XGBoost"
)

# Three packages the landscape review filed as survey methods that are not.
# Checked against their CRAN titles on 2026-12-21: calibrate is about biplot
# axes, rrapply is a version of base rapply, collapse is general data
# transformation. None is named in any of the scanned files.
misfiled <- c("calibrate", "rrapply", "collapse")

# Four task labels I changed, and why.
overrides <- tribble(
  ~package,   ~task,                           ~override_note,
  "eatRep",   "estimation and variance",       "replication methods for educational assessments, not missing data",
  "survey",   "estimation and variance",       "also the reference for weighting: rake, calibrate, postStratify",
  "brms",     "small area estimation and MRP", "general Bayesian regression; the usual engine for MRP",
  "rstanarm", "small area estimation and MRP", "general Bayesian regression; the usual engine for MRP"
)

# My grouping of the general-purpose packages. Anything not listed is "other".
roles <- tribble(
  ~role, ~packages,
  "data wrangling", "tidyverse dplyr tidyr stringr tibble purrr readr forcats lubridate magrittr janitor data.table dtplyr reshape reshape2 glue stringi tidyselect splitstackshape doBy zoo matrixStats",
  "import, databases and web data", "readxl openxlsx writexl DBI RSQLite odbc bigrquery dbplyr sparklyr duckdb arrow jsonlite XML xml2 httr httr2 curl rvest robotstxt RSocrata gtrendsR RedditExtractoR googlesheets4 googledrive osfr SASxport readtext pdftools",
  "graphics", "viridis viridisLite ggthemes scales patchwork gridExtra grid plotly corrplot ggcorrplot GGally ggrepel ggpubr ggdist ggdark ggvis ggbiplot ggpattern ggspark RColorBrewer pals plot3D scatterplot3d rgl googleVis DiagrammeR bulletchartr ganttrify CGPfunctions ggridges ggiraph ggtext ggsci ggmosaic hexbin MetBrewer NatParksPalettes PNWColors khroma nord paletteer rcartocolor wesanderson colorspace farver svglite ragg rsvg png systemfonts leaflet crosstalk htmlwidgets",
  "tables and reporting", "knitr kableExtra rmarkdown bookdown quarto DT huxtable stargazer xtable htmlTable skimr DataExplorer sessioninfo learnr",
  "regression and inference", "MASS car broom broom.mixed sandwich lmtest boot faraway olsrr leaps mgcv gratia geepack performance DescTools epiR HH multcomp arm rms infer strucchange MVA biostat3 ggResidpanel ggeffects influence.ME MESS corrr",
  "multilevel and Bayesian models", "lmerTest glmmTMB MCMCglmm LearnVizLMM",
  "structural equation models", "sem lavaanExtra tidySEM",
  "survival analysis", "survival survminer",
  "machine learning", "caret caretEnsemble tidymodels parsnip rsample tune dials finetune workflowsets yardstick baguette tidyclust bonsai brulee stacks glmnet gglasso randomForest ranger rpart rpart.plot partykit party rattle xgboost xgboostExplainer gbm mboost fastAdaboost e1071 class nnet neuralnet NeuralNetTools SuperLearner DMwR pROC PRROC ROCR AUC ConfusionTableR vip iml pdp DALEX factoextra FactoMineR uwot clue crossval mlforsocialscience",
  "text and language models", "quanteda.textmodels text word2vec spacyr textstem qdapRegex huggingfaceR reticulate shinychat rollama",
  "causal inference", "dagitty ggdag",
  "record linkage", "fedmatch",
  "spatial", "sf ggmap rnaturalearth rnaturalearthdata tigris geosphere countrycode",
  "optimisation and numerics", "nloptr alabama quadprog numDeriv",
  "parallel and timing", "furrr future parallel doParallel doFuture foreach parallelly tictoc",
  "Shiny and web apps", "shiny bslib htmltools sass httpuv promises later rsconnect webfakes katex V8 commonmark S7",
  "project tooling", "pacman devtools here renv pak usethis styler lintr rstudioapi withr fs cli rlang yaml zip digest base64enc openssl askpass diffobj prettyunits",
  "teaching data sets", "gapminder titanic mlbench ISLR2 datasauRus palmerpenguins carData",
  "base R", "stats tools utils methods graphics grDevices splines base"
) |>
  mutate(package = str_split(packages, " ")) |>
  unnest(package) |>
  select(package, role) |>
  distinct(package, .keep_all = TRUE)

survey_list <- landscape |>
  select(package, arm, task, purpose) |>
  filter(!package %in% misfiled) |>
  bind_rows(extra_survey) |>
  distinct(package, .keep_all = TRUE) |>
  left_join(overrides, by = "package", suffix = c("", "_new")) |>
  mutate(task = coalesce(task_new, task),
         label_source = if_else(is.na(override_note), "landscape review", "adviser override")) |>
  select(-task_new)

# Fold the two misspellings of PracTools into a note on the real package.
misspelt <- census |> filter(str_starts(cran_status, "misspelt")) |> pull(package)

compiled <- full_join(survey_list, filter(census, !package %in% misspelt), by = "package") |>
  left_join(roles, by = "package") |>
  left_join(cran_db, by = "package") |>
  mutate(
    across(c(coursework_files, reference_pages, store_code_blocks_public,
             store_code_blocks_private, drsvyr_tool_files, own_project_files, n_courses),
           \(x) replace_na(x, 0L)),
    store_code_blocks = store_code_blocks_public + store_code_blocks_private,
    survey_methods = !is.na(arm),
    used_in_courses = coursework_files + reference_pages + store_code_blocks > 0,
    used_elsewhere = drsvyr_tool_files + own_project_files > 0,
    group = case_when(
      survey_methods & used_in_courses ~ "1 survey methods, used in coursework",
      survey_methods & used_elsewhere ~ "2 survey methods, used in tools or projects only",
      survey_methods ~ "3 survey methods, not used yet",
      used_in_courses ~ "4 general, used in coursework",
      TRUE ~ "5 general, used in tools or projects only"
    ),
    arm = coalesce(arm, "general"),
    task_or_role = coalesce(task, role, "other"),
    label_source = coalesce(label_source, if_else(is.na(role), "none", "adviser grouping")),
    purpose = coalesce(cran_title, purpose),
    cran_status = coalesce(cran_status,
                           if_else(package %in% cran_db$package, "on CRAN",
                                   "not on CRAN (archived or GitHub)")),
    installed_here = package %in% rownames(installed.packages()),
    notes = case_when(
      package == "PracTools" & length(misspelt) > 0 ~
        str_c("also typed as ", str_c(misspelt, collapse = " and "), " in course files"),
      !is.na(override_note) ~ override_note,
      TRUE ~ NA_character_
    )
  ) |>
  select(package, group, arm, task_or_role, purpose, cran_status, cran_version,
         installed_here, n_courses, courses, coursework_files, reference_pages,
         store_code_blocks, drsvyr_tool_files, drsvyr_tools, own_project_files,
         own_projects, top_functions, label_source, notes) |>
  arrange(group, arm, task_or_role, desc(n_courses), desc(coursework_files), package)

write_csv(compiled, file.path(DIR, "r_packages_compiled.csv"), na = "")

cat("rows:", nrow(compiled), "\n\n")
print(count(compiled, group))
cat("\nSurvey-methods packages by arm and use:\n")
compiled |>
  filter(arm != "general") |>
  mutate(use = str_remove(group, "^\\d survey methods, ")) |>
  count(arm, use) |>
  pivot_wider(names_from = use, values_from = n, values_fill = 0) |>
  print()
cat("\nGeneral packages used in coursework, by role:\n")
compiled |> filter(str_starts(group, "4")) |> count(task_or_role, sort = TRUE) |> print(n = 40)
cat("\nUnlabelled (role 'other'):\n")
compiled |> filter(task_or_role == "other") |> pull(package) |> str_c(collapse = ", ") |> cat("\n")
