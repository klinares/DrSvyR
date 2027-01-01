# test_skills.R: the agent skills in www/skills/, each the one home of its rules, and what a role
#   loads of them. No model is called.
# Run from inside QuestionR/: Rscript --no-init-file tests/test_skills.R
source("tests/load.R")

home_dir <- normalizePath(SKILLS_DIR, winslash = "/", mustWork = TRUE)
read_text <- function(path) paste0(paste(readLines(path, encoding = "UTF-8", warn = FALSE), collapse = "\n"), "\n")
unlink(RENDERED_SKILLS_DIR, recursive = TRUE)
skills_dir <- normalizePath(role_skills_dir(), winslash = "/", mustWork = TRUE)
texts <- purrr::map_chr(purrr::set_names(names(SKILLS)), function(n) read_text(skill_path(n, skills_dir)))

# ---- the skills are the one home of the rules, and what a role loads is made from them -------
ok("www/skills holds the nine skill folders and a README, each folder with SKILL.md and nothing else",
   setequal(list.files(home_dir, all.files = TRUE, no.. = TRUE), c(names(SKILLS), "README.md")) && length(SKILLS) == 9L &&
     all(purrr::map_lgl(names(SKILLS), function(n) identical(list.files(file.path(home_dir, n), all.files = TRUE,
                        recursive = TRUE, no.. = TRUE), "SKILL.md"))))
ok("no other copy of the rules is kept: no www/reviewer, no build script",
   !dir.exists(file.path("www", "reviewer")) && !file.exists(file.path("build", "make_skills.R")))
ok("a role's skills folder is written on first use, outside the app, with the nine skills only",
   !startsWith(skills_dir, home_dir) && setequal(list.files(skills_dir, all.files = TRUE, no.. = TRUE), names(SKILLS)))
purrr::walk(names(SKILLS), function(n) ok(paste("what a role loads of", n, "is a fresh rendering of its SKILL.md"),
                                          identical(unname(texts[n]), skill_text(n))))
local({
  copy <- file.path(tempdir(), "skills_copy")
  unlink(copy, recursive = TRUE)
  dir.create(copy, showWarnings = FALSE)
  file.copy(list.files(home_dir, full.names = TRUE), copy, recursive = TRUE)
  ok("a copy of www/skills passes the start-up check", is.list(check_reflex_files(copy)))
  p <- skill_path("survey-mode", copy)
  writeLines(sub("^name: survey-mode$", "name: another", readLines(p, encoding = "UTF-8", warn = FALSE)), p, useBytes = TRUE)
  ok_error("a skill whose front matter does not give its own name stops it", check_reflex_files(copy), "front matter")
  unlink(file.path(copy, "survey-mode"), recursive = TRUE)
  ok_error("a missing skill stops it too", check_reflex_files(copy), "survey-mode")
  file.copy(file.path(home_dir, "survey-mode"), copy, recursive = TRUE)
  dir.create(file.path(copy, "another"))
  ok_error("and an extra folder", check_reflex_files(copy), "is not a skill of this tool")
})

# ---- btw loads them ----------------------------------------------------------------------
options(btw.skills.paths = skills_dir)
skill_tool <- btw::btw_tools("btw_tool_skill")[[1]]
listing <- gsub("\\", "/", skill_tool(name = "")@value, fixed = TRUE)
purrr::walk(names(SKILLS), function(n) {
  ok(paste("btw lists", n, "from the role's skills folder"),
     grepl(paste0("questionr_skills/", n, "/SKILL.md"), listing, fixed = TRUE))
  front <- frontmatter::read_front_matter(skill_path(n, skills_dir))
  ok(paste(n, "front matter is its name and description, the description from the table"),
     setequal(names(front$data), c("name", "description")) && identical(front$data$name, n) &&
       identical(front$data$description, frontmatter::read_front_matter(skill_path(n))$data$description))
  loaded <- gsub("\r", "", skill_tool(name = n)@value)
  ok(paste("btw_tool_skill loads the whole body of", n),
     grepl(trimws(gsub("\r", "", front$body)), loaded, fixed = TRUE))
  checked <- btw:::validate_skill(file.path(skills_dir, n))
  ok(paste("btw validates", n, "with no error or warning"), checked$valid && !length(checked$warnings))
})

# ---- nothing that must not reach a model -------------------------------------------------
rfiles <- check_reflex_files()
everything <- paste(texts, collapse = "\n")
flat <- gsub("\\s+", " ", everything)
sources <- unlist(purrr::map(rfiles, function(s) purrr::map_chr(unname(s$reflexes), "source")))
sources <- sources[!is.na(sources)]
raw <- purrr::map_chr(skill_path(names(SKILLS)), read_text)
comments <- trimws(substr(gsub("\\s+", " ", sub("^<!--", "", unlist(regmatches(raw, gregexpr("(?s)<!--.*?-->", raw, perl = TRUE))))), 1, 50))
ok("no Source line, no Label and no field label is in any skill",
   length(sources) > 20L && !any(purrr::map_lgl(sources, grepl, x = everything, fixed = TRUE)) &&
     !any(purrr::map_lgl(check_labels(), grepl, x = everything, fixed = TRUE)) &&
     !grepl("**Source:**", everything, fixed = TRUE) && !grepl("**Label:**", everything, fixed = TRUE) &&
     !grepl("**Check:**", everything, fixed = TRUE))
ok("no HTML comment is in any skill",
   length(comments) > 3L && !grepl("<!--", everything, fixed = TRUE) &&
     !any(purrr::map_lgl(comments, grepl, x = flat, fixed = TRUE)))
ok("no coursework, university, course code or session name is in any skill",
   !grepl("SURV ?[0-9]{3}|IASS|WSS|UMD|JPSM|Michigan|[Cc]oursework|[Uu]niversit", everything))

# ---- the writing-only rules are set apart ------------------------------------------------
purrr::walk(names(KIND_FILES), function(kind) {
  n <- paste0(kind, "-questions")
  rules <- unname(rfiles[[KIND_FILES[[kind]]]]$reflexes)
  parts <- strsplit(texts[[n]], WRITING_ONLY, fixed = TRUE)[[1]]
  unchecked <- purrr::map_lgl(rules, function(r) is.na(r$check))
  holds <- function(x, rs) all(purrr::map_lgl(rs, function(r) grepl(reflex_line(r), x, fixed = TRUE)))
  ok(paste(n, "sets apart the rules with no Check, and only those"),
     any(unchecked) && length(parts) == 2L && holds(parts[[1]], rules[!unchecked]) && holds(parts[[2]], rules[unchecked]))
})

# ---- the skills of a job -----------------------------------------------------------------
forms <- list(
  attitudinal = list(task = "attitudinal", research_question = "r", construct = "c", modes = c("web", "telephone"), n_items = 3L),
  behavioral = list(task = "behavioral", research_question = "r", construct = "c", modes = "web", n_items = 2L),
  sensitive = list(task = "sensitive", research_question = "r", construct = "c", modes = "face_to_face", n_items = 2L),
  evaluate = list(task = "evaluate", research_question = "r", modes = "web", questionnaire = "Q1. Are you well?\nYes / No"))
forms <- purrr::map(forms, clean_form)
base <- c("question-rules", "survey-mode", "response-scales")
ok("Write: the postdoc drafts with write-items, the faculty edits with edit-items, the kind's skill required",
   identical(skills_for(forms$attitudinal, "postdoc"), list(required = c(base, "write-items", "attitudinal-questions"), optional = character(0))) &&
     identical(skills_for(forms$sensitive, "faculty")$required, c(base, "edit-items", "sensitive-questions")))
ok("Evaluate with one or two kinds ticked: those are required",
   identical(skills_for(clean_form(c(forms$evaluate[c("task", "research_question", "modes", "questionnaire")], list(kinds = c("behavioral", "sensitive")))), "postdoc"),
             list(required = c(base, "review-questions", "behavioral-questions", "sensitive-questions"), optional = character(0))))
ok("Evaluate with all three or none ticked: the kind skills are optional",
   identical(skills_for(forms$evaluate, "faculty"),
             list(required = c(base, "review-questions"), optional = paste0(KINDS, "-questions"))))

# ---- every rule the one model was given is in the skills the job loads --------------------
REF <- readRDS("tests/reference_prompts.rds")
# The rule and prohibition lines of the system prompts the one-model path sent.
rules_before <- REF$rules_before %||% purrr::map(REF[c("attitudinal", "behavioral", "sensitive", "evaluate")], function(x)
  unique(unlist(purrr::map(x, function(p) grep("^- ", strsplit(p$system, "\n", fixed = TRUE)[[1]], value = TRUE)))))
ok("the reference prompts give rule lines for the four forms",
   setequal(names(rules_before), names(forms)) && all(lengths(rules_before) > 20L))
purrr::iwalk(rules_before, function(lines, name) {
  f <- forms[[name]]
  offered <- unique(unlist(purrr::map(c("postdoc", "faculty"), function(role) unlist(skills_for(f, role)))))
  held <- unlist(strsplit(texts[offered], "\n", fixed = TRUE))
  ok(paste("every rule and prohibition line of the", name, "prompts is in the skills that job loads"),
     !length(setdiff(lines, held)))
  if (length(setdiff(lines, held))) print(setdiff(lines, held))
})

done()
