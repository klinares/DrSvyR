# test_skills.R: the agent skills and role prompts in www/. No model is called.
# Run from inside Surv_estimatoR/: Rscript --no-init-file tests/test_skills.R
source("tests/load.R")

skill_names <- c("choose-variance-estimator", "explain-then-ask", "review-bias-variance",
                 "explain-margin-of-error")
skills_dir <- normalizePath("www/skills", winslash = "/", mustWork = TRUE)
skill_files <- set_names(file.path(skills_dir, skill_names, "SKILL.md"), skill_names)
role_files <- set_names(file.path("www/roles", c("postdoc.md", "faculty.md")), c("postdoc", "faculty"))
read_text <- function(path) paste(readLines(path, encoding = "UTF-8", warn = FALSE), collapse = "\n")

# ---- folders and front matter ----------------------------------------------------------
ok("www/skills holds the four skill folders only",
   setequal(list.files(skills_dir, all.files = TRUE, no.. = TRUE), skill_names))
walk(skill_names, function(s) {
  held <- list.files(file.path(skills_dir, s), all.files = TRUE, recursive = TRUE,
                     include.dirs = TRUE, no.. = TRUE)
  ok(paste(s, "holds SKILL.md and nothing else"), identical(held, "SKILL.md"))
})
ok("both role prompts exist", all(file.exists(role_files)))

walk(skill_names, function(s) {
  front <- frontmatter::read_front_matter(skill_files[[s]])
  ok(paste(s, "front matter is name and description"),
     setequal(names(front$data), c("name", "description")))
  ok(paste(s, "name matches its folder"), identical(front$data$name, s))
  ok(paste(s, "description is filled, at most 1024 characters"),
     is.character(front$data$description) && nzchar(front$data$description) &&
       nchar(front$data$description) <= 1024)
  ok(paste(s, "body is under 150 lines"), length(str_split(front$body, "\n")[[1]]) < 150)
})

# ---- btw loads them --------------------------------------------------------------------
options(btw.skills.paths = skills_dir)
skill_tool <- btw::btw_tools("btw_tool_skill")[[1]]
listing <- skill_tool(name = "")@value
walk(skill_names, function(s) {
  ok(paste("btw lists", s, "from www/skills"),
     str_detect(listing, fixed(paste0("- ", s, ":"))) &&
       str_detect(str_replace_all(listing, fixed("\\"), "/"), fixed(paste0("www/skills/", s, "/SKILL.md"))))
  loaded <- skill_tool(name = s)
  body <- str_trim(frontmatter::read_front_matter(skill_files[[s]])$body)
  ok(paste("btw_tool_skill loads", s),
     str_detect(str_replace_all(loaded@value, "\r", ""), fixed(str_replace_all(body, "\r", ""))))
  checked <- btw:::validate_skill(file.path(skills_dir, s))
  ok(paste("btw validates", s, "with no error or warning"), checked$valid && !length(checked$warnings))
})

# ---- the contrast sentence -------------------------------------------------------------
contrast <- paste("A ratio near 1 is not evidence that the design is right;",
                  "it cannot reveal a feature that was not declared.")
ok("the exact contrast sentence is in review-bias-variance",
   str_detect(read_text(skill_files[["review-bias-variance"]]), fixed(contrast)))
ok("the exact contrast sentence is in faculty.md",
   str_detect(read_text(role_files[["faculty"]]), fixed(contrast)))
if (exists("CONTRAST_WARNING")) ok("CONTRAST_WARNING in R/ is the same sentence", identical(CONTRAST_WARNING, contrast))

# ---- cited passages exist, and no book text is quoted ----------------------------------
store_path <- purrr::detect(c(Sys.getenv("EST_STORE_DIR"), "data/store", "../SurvAI_Expert/data/store/mem/full"),
                            \(d) nzchar(d) && file.exists(file.path(d, "passages.rds")))
ok("a store export is there", !is.null(store_path))
passages <- readRDS(file.path(store_path, "passages.rds"))

cited <- map(skill_files, function(f) {
  sources <- str_split_i(read_text(f), "\n## Sources\n", 2)
  str_match_all(sources, "(?m)^- `([^`]+)`")[[1]][, 2]
})
walk(skill_names, function(s) {
  ok(paste(s, "has a Sources list"), length(cited[[s]]) > 0)
  missing_ids <- setdiff(cited[[s]], passages$passage_id)
  ok(paste(s, "cites only passages in the store", paste(missing_ids, collapse = " ")), !length(missing_ids))
})
every_text <- map_chr(c(skill_files, role_files), read_text)
ids_anywhere <- unlist(str_extract_all(every_text, "[A-Za-z0-9_./-]+#p[0-9]{4}"))
ok("no id outside the Sources lists is unknown", all(ids_anywhere %in% passages$passage_id))

word_runs <- function(text, n = 8L) {
  words <- str_extract_all(str_to_lower(text), "[a-z0-9]+")[[1]]
  if (length(words) < n) return(character(0))
  reduce(seq_len(n - 1L), \(acc, k) paste(acc, words[seq_len(length(words) - n + 1L) + k]),
         .init = words[seq_len(length(words) - n + 1L)])
}
is_book <- str_detect(passages$passage_id, "^(practools/practical_tools_textbook|sampling/|tidysurvey/)")
ok("book and textbook passages were found to compare against", sum(is_book) > 500)
book_runs <- unique(unlist(map(passages$text[is_book], word_runs)))
long_text <- purrr::detect(passages$text[is_book], \(t) length(word_runs(t)) > 20)
planted <- paste(str_split(str_squish(long_text), " ")[[1]][1:20], collapse = " ")
ok("the 8-word check catches a planted book run", any(word_runs(planted) %in% book_runs))
walk2(c(skill_files, role_files), c(skill_names, names(role_files)), function(f, label) {
  shared <- intersect(word_runs(read_text(f)), book_runs)
  ok(paste(label, "shares no 8-word run with a book passage", paste(head(shared, 3), collapse = " / ")),
     !length(shared))
})

# ---- named functions exist -------------------------------------------------------------
calls <- unique(unlist(str_extract_all(every_text, "[A-Za-z][A-Za-z0-9.]*:::?[A-Za-z._][A-Za-z0-9._]*")))
ok("at least one pkg::fn is named", length(calls) > 0)
walk(calls, function(call) {
  part <- str_split(call, ":::?")[[1]]
  ok(paste(call, "is exported"),
     requireNamespace(part[1], quietly = TRUE) && part[2] %in% getNamespaceExports(part[1]))
})

cat("All checks passed.\n")
