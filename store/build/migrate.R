# Copies the SurvAI_Expert sources into markdown/ and catalog/, without the private_ split.
# Run from inside store/:  Rscript --no-init-file build/migrate.R
# Safe to run twice: everything it writes is rebuilt from ../SurvAI_Expert, which is only read.
# catalog/receipt.csv is not copied. Prints counts and file names, never passage text.

suppressPackageStartupMessages({ library(tidyverse) })

OLD_MD <- "../SurvAI_Expert/data/markdown"
OLD_CAT <- "../SurvAI_Expert/data/catalog"
PREFIX_RX <- "^private_"
SPLIT_FILES <- c("code.csv", "formulas.csv", "furniture.csv", "passages.csv")

stopifnot("run from inside store/" = basename(getwd()) == "store", dir.exists(OLD_MD), dir.exists(OLD_CAT))
walk(c("markdown", "catalog"), dir.create, showWarnings = FALSE)

# ---- markdown -------------------------------------------------------------------------------------------------

old_names <- list.files(OLD_MD, all.files = TRUE, no.. = TRUE)
new_names <- str_remove(old_names, PREFIX_RX)
# Windows file names ignore case, so two names that differ only in case would also overwrite each other.
clash <- new_names[duplicated(tolower(new_names))]
if (length(clash)) stop("Two files would share a name without 'private_': ", paste(clash, collapse = ", "))

copied <- file.copy(file.path(OLD_MD, old_names), file.path("markdown", new_names), overwrite = TRUE)
if (!all(copied)) stop("Not copied: ", paste(old_names[!copied], collapse = ", "))

# ---- catalog --------------------------------------------------------------------------------------------------
# Rows are joined as bytes, so every field keeps the quoting it was written with.

read_bytes <- function(path) readBin(path, "raw", n = file.size(path))

append_private <- function(name) {
  main = read_bytes(file.path(OLD_CAT, name))
  priv = read_bytes(file.path(OLD_CAT, paste0("private_", name)))
  nl = charToRaw("\n")
  end_main = which(main == nl)[1]
  end_priv = which(priv == nl)[1]
  if (!identical(main[seq_len(end_main)], priv[seq_len(end_priv)])) stop("Headers differ: ", name)
  if (main[length(main)] != nl) main = c(main, nl)
  writeBin(c(main, priv[-seq_len(end_priv)]), file.path("catalog", name))
}

walk(SPLIT_FILES, append_private)
stopifnot(file.copy(file.path(OLD_CAT, "vocabulary.csv"), "catalog/vocabulary.csv", overwrite = TRUE))

# manifest.csv: only the last column, markdown, changes: data/markdown/[private_]<name> to markdown/<name>.
read_chr <- function(path) read_csv(path, col_types = cols(.default = col_character()), na = character(),
                                    locale = locale(encoding = "UTF-8"), progress = FALSE) |>
  select(everything())   # drops the parse record readr attaches, so tables compare on their values

old_man <- read_chr(file.path(OLD_CAT, "manifest.csv"))
man_text <- read_file_raw(file.path(OLD_CAT, "manifest.csv")) |> rawToChar()
Encoding(man_text) <- "UTF-8"
man_text <- str_replace_all(man_text, regex(',"data/markdown/(?:private_)?([^"/]*)"(\r?)$', multiline = TRUE),
                            ',"markdown/\\1"\\2')
writeBin(charToRaw(enc2utf8(man_text)), "catalog/manifest.csv")

new_man <- read_chr("catalog/manifest.csv")
expected <- old_man |> mutate(markdown = str_c("markdown/", str_remove(basename(markdown), PREFIX_RX)))
if (!isTRUE(all.equal(new_man, expected))) stop("manifest.csv: the rewrite changed more or less than the markdown column")

cat("markdown/:", length(new_names), "files (", sum(str_detect(old_names, PREFIX_RX)), "had the prefix )\n")
cat("catalog/: manifest.csv,", nrow(new_man), "rows; vocabulary.csv;", paste(SPLIT_FILES, collapse = ", "), "\n")
