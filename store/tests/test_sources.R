# Run from inside store/, after build/migrate.R:  Rscript --no-init-file tests/test_sources.R
# Checks the migrated sources against ../SurvAI_Expert. Prints counts and file names only.

suppressPackageStartupMessages({ library(tidyverse) })

OLD <- "../SurvAI_Expert"
PREFIX_RX <- "^private_"

check <- function(ok, label) {
  if (!isTRUE(ok)) stop("FAILED: ", label, call. = FALSE)
  cat("ok  ", label, "\n", sep = "")
}
read_chr <- function(path) read_csv(path, col_types = cols(.default = col_character()), na = character(),
                                    locale = locale(encoding = "UTF-8"), progress = FALSE) |>
  select(everything())   # drops the parse record readr attaches, so tables compare on their values
old_cat <- function(name) file.path(OLD, "data/catalog", c(name, paste0("private_", name))) |>
  keep(file.exists) |> map(read_chr) |> list_rbind()
git <- function(...) {
  out = system2("git", c(...), stdout = TRUE)
  if (!is.null(attr(out, "status"))) stop("git failed: ", paste(c(...), collapse = " "), call. = FALSE)
  out
}

man <- read_chr("catalog/manifest.csv")
old_man <- read_chr(file.path(OLD, "data/catalog/manifest.csv"))
check(nrow(man) == 473, "473 manifest rows")
check(!anyDuplicated(man$id), "no duplicate document id")
check(identical(select(man, -markdown), select(old_man, -markdown)), "manifest: every column but markdown is unchanged")
check(identical(man$markdown, str_c("markdown/", str_remove(basename(old_man$markdown), PREFIX_RX))),
      "manifest: markdown is 'markdown/<name>' without the prefix")
check(all(file.exists(man$markdown)), "every manifest markdown file exists")

old_md <- list.files(file.path(OLD, "data/markdown"), all.files = TRUE, no.. = TRUE)
new_md <- list.files("markdown", all.files = TRUE, no.. = TRUE)
check(setequal(new_md, str_remove(old_md, PREFIX_RX)) && length(new_md) == length(old_md),
      str_c("markdown/ holds exactly the ", length(old_md), " original files"))
md5 <- function(p) unname(tools::md5sum(p))
check(identical(md5(file.path("markdown", str_remove(old_md, PREFIX_RX))), md5(file.path(OLD, "data/markdown", old_md))),
      "md5 of every markdown file equals its original")

paths <- c(list.files(c("markdown", "catalog"), recursive = TRUE, full.names = TRUE), man$markdown, man$original)
check(!any(str_detect(paths, "private_")), "no file name or catalog path holds 'private_'")
check(!file.exists("catalog/private_passages.csv") && all(file.exists(file.path("catalog", c(
  "code.csv", "formulas.csv", "furniture.csv", "passages.csv", "vocabulary.csv", "manifest.csv")))), "catalog files present")

same_rows <- function(name) identical(read_chr(file.path("catalog", name)), old_cat(name))
walk(c("passages.csv", "formulas.csv", "code.csv", "furniture.csv", "vocabulary.csv"),
     function(f) check(same_rows(f), str_c(f, ": rows equal the original main rows then private_ rows, field for field")))

iwalk(c(passages = "passage_id", formulas = "formula_id", code = "code_id"), function(id, tbl) {
  f = str_c(tbl, ".csv")
  new = read_chr(file.path("catalog", f))[[id]]
  old = old_cat(f)[[id]]
  check(setequal(new, old) && !anyDuplicated(new), str_c(tbl, ": ", length(new), " ids, the union of main and private_, no duplicate"))
})

status <- git("status", "--short", "--untracked-files=all", "--", ".")
check(!any(str_detect(status, "store/(markdown|catalog)/")), "git status lists nothing under markdown/ or catalog/")
ignored <- git("check-ignore", "markdown/x.md", "catalog/passages.csv", "export/x", "logs/x", "x.duckdb", "x.duckdb.wal")
check(length(ignored) == 6, "store/.gitignore ignores markdown/, catalog/, export/, logs/ and DuckDB files")
check(length(git("status", "--short", "--", "../SurvAI_Expert")) == 0, "git status of SurvAI_Expert is empty")

cat("All checks passed.\n")
