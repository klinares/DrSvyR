# scan_r_packages.R
# Census of the R packages named in the coursework, the DrSvyR tools and the
# survey projects under D:/repos, plus the SurvAI catalog.
#
# What it reads
#   - .R, .Rmd, .qmd and .Rnw files (not .md, not rendered .html)
#   - the code blocks of the 18 course reference pages on the website
#   - the `packages` column of the SurvAI catalog (code.csv, private_code.csv)
# What it writes: counts and package names only. No code, text or data values
# from any file are copied. No data file, key file or .Renviron is opened.
#
# Run:  Rscript --no-init-file D:/repos/SurvAI_brainstorm/data/scan_r_packages.R
# Tested: 2026-12-21, R 4.6.1 on Windows. Takes well under a minute.
# One network call: the CRAN package index (package names only, nothing sent).

suppressPackageStartupMessages({
  library(dplyr); library(purrr); library(stringr)
  library(tibble); library(tidyr); library(readr)
})

OUT_DIR  <- "D:/repos/SurvAI_brainstorm/data"
REPOS    <- "D:/repos"
CATALOG  <- "D:/repos/DrSvyR/SurvAI_Expert/data/catalog"
REF_DIR  <- "D:/repos/klinares.github.io/courses"
MAX_BYTES <- 3e6

SOURCES <- tribble(
  ~area,          ~repo,
  "coursework",   "UMD_JPSM_coursework",
  "DrSvyR tools", "DrSvyR",
  "own projects", "weighted_and_biased",
  "own projects", "weighted_inference_survey_estimation",
  "own projects", "michigan-teen-survey-design",
  "own projects", "eight-mile-sample",
  "own projects", "UM-IHC_summer_2025",
  "own projects", "hot_topic",
  "own projects", "Latent_to_Language",
  "own projects", "ask-the-rotarians",
  "own projects", "MMR_dropout_XGBoost",
  "own projects", "DOGE_Days_R_Over",
  "own projects", "Moneyball_FC",
  "own projects", "airwars_scraping_project",
  "own projects", "Who_let_the_dogs_stat"
)

# Folders that hold other people's code, caches or the store itself.
SKIP <- str_c(
  "/(\\.git|renv|packrat|node_modules|_site|\\.quarto|\\.Rproj\\.user|metastore_db|",
  "tidy-survey-book|rsconnect|_extensions)/|_files/|_cache/|/SurvAI_Expert/data/"
)

PKG     <- "[A-Za-z][A-Za-z0-9.]*[A-Za-z0-9]"
RX_LIB  <- str_c("\\b(?:library|require|requireNamespace|loadNamespace)\\(\\s*[\"']?(", PKG, ")")
RX_NS   <- str_c("(?<![A-Za-z0-9._])(", PKG, "):::?([A-Za-z.][A-Za-z0-9._]*)")
RX_LOAD <- "\\b(?:p_load|shelf|libraries)\\(([^()]*)\\)"

# Tokens that look like `x::y` but are C++, Python or Stan, not R packages.
NOT_R <- c("std", "arma", "boost", "Eigen", "tf", "np", "pd", "plt", "sns", "nn", "cv", "torch",
           "pkg", "package", "foo")

BASE_R <- c("base", "stats", "utils", "methods", "graphics", "grDevices", "tools",
            "parallel", "grid", "splines", "stats4", "compiler", "datasets", "tcltk")

read_text <- function(path) {
  raw = readBin(path, "raw", n = file.size(path))
  txt = rawToChar(raw[raw != as.raw(0)])
  iconv(txt, from = "UTF-8", to = "UTF-8", sub = " ")
}
read_text_safely <- possibly(read_text, otherwise = "")

# Drop whole-line comments (but keep Quarto chunk options, which start "#|").
strip_comments <- function(txt) str_remove_all(txt, "(?m)^[ \\t]*#(?!\\|)[^\\n]*$")

# Code blocks of a rendered Quarto page: the text between <pre ...> and </pre>.
pre_blocks <- function(html) {
  parts = str_split(html, fixed("<pre"))[[1]][-1]
  ends  = str_locate(parts, fixed("</pre>"))[, 1]
  keep  = str_sub(parts, 1, if_else(is.na(ends), 0L, ends - 1L))
  keep |>
    str_remove_all("<[^>]*>") |>
    str_replace_all(c("&lt;" = "<", "&gt;" = ">", "&quot;" = "\"", "&#39;" = "'", "&amp;" = "&")) |>
    str_c(collapse = "\n")
}

# One row per mention: package, how it was named, and the function for pkg::fn.
mentions <- function(txt) {
  lib  = str_match_all(txt, RX_LIB)[[1]]
  ns   = str_match_all(txt, RX_NS)[[1]]
  load = str_match_all(txt, RX_LOAD)[[1]]
  loaded = load[, 2] |>
    str_split(",") |>
    flatten_chr() |>
    str_trim() |>
    discard(\(x) str_detect(x, "=")) |>
    str_remove_all("[\"'`]")
  bind_rows(
    tibble(package = lib[, 2], how = "library", fn = NA_character_),
    tibble(package = ns[, 2], how = "namespace", fn = ns[, 3]),
    tibble(package = loaded, how = "p_load", fn = NA_character_)
  ) |>
    filter(str_detect(package, str_c("^", PKG, "$")), !package %in% NOT_R)
}

scan_file <- function(path, html = FALSE) {
  txt = read_text_safely(path)
  txt = if (html) pre_blocks(txt) else txt
  mentions(strip_comments(txt)) |> mutate(path = path)
}

course_of <- function(x) {
  str_match(x, regex("S(?:UR)?V[ _-]?(\\d{3})", ignore_case = TRUE))[, 2] |>
    (\(d) if_else(is.na(d), NA_character_, str_c("SURV", d)))()
}

# ---- 1. files -------------------------------------------------------------

list_code <- function(area, repo) {
  root = file.path(REPOS, repo)
  tibble(
    path = list.files(root, pattern = "\\.(R|Rmd|qmd|Rnw)$", recursive = TRUE,
                      full.names = TRUE, ignore.case = TRUE)
  ) |>
    mutate(area = area, repo = repo)
}

files <- pmap(SOURCES, list_code) |>
  bind_rows() |>
  filter(!str_detect(path, SKIP)) |>
  mutate(bytes = file.size(path)) |>
  filter(!is.na(bytes), bytes > 0, bytes <= MAX_BYTES) |>
  mutate(md5 = unname(tools::md5sum(path)),
         unit = if_else(repo == "DrSvyR",
                        str_match(path, "/DrSvyR/([^/]+)/")[, 2], repo),
         course = course_of(path)) |>
  distinct(md5, .keep_all = TRUE)

ref_pages <- tibble(
  path = list.files(REF_DIR, pattern = "_reference\\.html$", recursive = TRUE, full.names = TRUE)
) |>
  mutate(area = "reference pages", repo = "klinares.github.io", course = course_of(path))

cat("code files (unique):", nrow(files), " reference pages:", nrow(ref_pages), "\n")

# ---- 2. mentions ----------------------------------------------------------

found_code <- map(files$path, scan_file) |>
  bind_rows() |>
  left_join(select(files, path, area, unit, course), by = "path")

found_ref <- map(ref_pages$path, \(p) scan_file(p, html = TRUE)) |>
  bind_rows() |>
  left_join(select(ref_pages, path, area, course), by = "path") |>
  mutate(unit = "klinares.github.io")

found <- bind_rows(found_code, found_ref)

# ---- 3. the SurvAI catalog (package names per code block, no code text) ----

read_catalog <- function(file, visibility) {
  read_csv(file.path(CATALOG, file), col_types = cols(.default = col_character()),
           progress = FALSE) |>
    select(code_id, doc_id, source, packages) |>
    filter(!is.na(packages), packages != "") |>
    mutate(package = str_split(packages, "\\s*[;,]\\s*")) |>
    unnest(package) |>
    filter(str_detect(package, str_c("^", PKG, "$"))) |>
    transmute(package, visibility = visibility, code_id, source, course = course_of(doc_id))
}

store <- bind_rows(
  read_catalog("code.csv", "public"),
  read_catalog("private_code.csv", "private")
)

# ---- 4. which names are real packages --------------------------------------

installed <- rownames(installed.packages())
cran <- tryCatch(rownames(available.packages(repos = "https://cloud.r-project.org")),
                 error = function(e) character())
cat("CRAN index:", if (length(cran)) length(cran) else "not reachable", "\n")

# Packages that were once on CRAN and have been archived (removed).
archived <- tryCatch(names(tools:::CRAN_archive_db()), error = function(e) character())
cat("CRAN archive index:", if (length(archived)) length(archived) else "not reachable", "\n")

cran_status <- function(package) {
  case_when(
    package %in% BASE_R ~ "base R",
    package %in% cran ~ "on CRAN",
    package %in% archived ~ "archived from CRAN",
    tolower(package) %in% tolower(cran) ~ "misspelt (case differs from the CRAN name)",
    TRUE ~ "not on CRAN (GitHub, or a name I could not match)"
  )
}

# ---- 5. one row per package ------------------------------------------------

collapse <- function(x) str_c(sort(unique(x[!is.na(x)])), collapse = "; ")

by_area <- found |>
  distinct(package, area, path) |>
  count(package, area) |>
  pivot_wider(names_from = area, values_from = n, values_fill = 0)

lists <- found |>
  group_by(package) |>
  summarise(
    courses      = collapse(course[area %in% c("coursework", "reference pages")]),
    drsvyr_tools = collapse(unit[area == "DrSvyR tools"]),
    own_projects = collapse(unit[area == "own projects"]),
    .groups = "drop"
  )

top_fns <- found |>
  filter(!is.na(fn)) |>
  count(package, fn, sort = TRUE) |>
  group_by(package) |>
  slice_head(n = 6) |>
  summarise(top_functions = str_c(fn, collapse = "; "), .groups = "drop")

store_counts <- store |>
  distinct(package, visibility, code_id) |>
  count(package, visibility) |>
  pivot_wider(names_from = visibility, values_from = n, values_fill = 0,
              names_prefix = "store_code_blocks_")

store_courses <- store |>
  group_by(package) |>
  summarise(store_courses = collapse(course), .groups = "drop")

census <- full_join(by_area, lists, by = "package") |>
  full_join(store_counts, by = "package") |>
  full_join(store_courses, by = "package") |>
  left_join(top_fns, by = "package") |>
  mutate(across(where(is.numeric), \(x) replace_na(x, 0L))) |>
  rename(any_of(c(coursework_files = "coursework", reference_pages = "reference pages",
                  drsvyr_tool_files = "DrSvyR tools", own_project_files = "own projects"))) |>
  mutate(
    base_r = package %in% BASE_R,
    installed_here = package %in% installed,
    on_cran = if (length(cran)) package %in% cran else NA,
    cran_status = if (length(cran)) cran_status(package) else NA_character_,
    all_courses = map2_chr(courses, store_courses, \(a, b) collapse(c(str_split_1(coalesce(a, ""), "; "),
                                                                    str_split_1(coalesce(b, ""), "; ")))),
    all_courses = str_remove(all_courses, "^; "),
    n_courses = if_else(all_courses == "", 0L, str_count(all_courses, ";") + 1L)
  ) |>
  select(package, base_r, on_cran, cran_status, installed_here, n_courses, courses = all_courses,
         any_of(c("coursework_files", "reference_pages", "store_code_blocks_public",
                  "store_code_blocks_private", "drsvyr_tool_files", "drsvyr_tools",
                  "own_project_files", "own_projects")),
         top_functions) |>
  arrange(desc(n_courses), desc(coursework_files), package)

by_course <- bind_rows(
  found |> filter(area %in% c("coursework", "reference pages"), !is.na(course)) |>
    distinct(course, package, path) |> count(course, package, name = "files"),
  store |> filter(!is.na(course)) |> distinct(course, package, code_id) |>
    count(course, package, name = "store_code_blocks")
) |>
  group_by(course, package) |>
  summarise(files = sum(files, na.rm = TRUE),
            store_code_blocks = sum(store_code_blocks, na.rm = TRUE), .groups = "drop") |>
  arrange(course, desc(files + store_code_blocks))

scanned <- bind_rows(
  files |> count(area, unit, name = "files_scanned"),
  ref_pages |> count(area, unit = repo, name = "files_scanned")
)

write_csv(census, file.path(OUT_DIR, "r_packages_census.csv"), na = "")
write_csv(by_course, file.path(OUT_DIR, "r_packages_census_by_course.csv"), na = "")
write_csv(scanned, file.path(OUT_DIR, "r_packages_census_files_scanned.csv"), na = "")

cat("packages named:", nrow(census), "\n")
print(count(census, cran_status))
