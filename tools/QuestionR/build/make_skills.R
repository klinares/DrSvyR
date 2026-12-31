# make_skills.R: writes www/skills/<name>/SKILL.md from the reflex files in www/reviewer/. Run it
#   from inside QuestionR/ after a reflex file changes, and commit what it writes:
#   Rscript --no-init-file build/make_skills.R
# Not deployed (build/ is in .rscignore). The files are written with LF line endings.

stopifnot("Run from inside QuestionR/" = file.exists("app.R") && dir.exists("www/reviewer"))
sys.source("R/reflexes.R", envir = globalenv())

invisible(lapply(names(SKILLS), function(name) {
  path <- skill_path(name)
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  out <- file(path, "wb")
  on.exit(close(out))
  writeBin(charToRaw(enc2utf8(skill_text(name))), out)
  cat("wrote", path, "\n")
}))
