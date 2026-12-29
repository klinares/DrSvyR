# Part 0 of the conversion trust test: matches each original in store/catalog/manifest.csv to a file
#   under D:/repos by sha256. Reads only; writes store/verify/originals.csv. No model.
# Run from store/:  Rscript --no-init-file build/verify_frame.R
# Needs verify/hashes.txt, made in Git Bash, from D:/repos, by sha256sum with paths relative to D:/repos
#   ("<sha256> *<path>" a line): every PDF, every .qmd .Rmd .md outside DrSvyR/ and scratchbuild/, and
#   in those two the text files that share a name with an original. .git, node_modules, renv and
#   store/markdown are left out. (sha256sum because opening 15,000 files one by one is slow here.)
# "found": a file has the recorded sha256, wherever it lies. "changed": a file has the original's
#   relative path but another sha256. "missing": neither.

suppressPackageStartupMessages(library(tidyverse))

ROOT <- "D:/repos"
OUT <- "verify/originals.csv"

manifest <- read_csv("catalog/manifest.csv", col_types = cols(.default = "c")) |>
  mutate(ext = str_to_lower(tools::file_ext(original)), pages = as.integer(pages))

m <- str_match(read_lines("verify/hashes.txt"), "^([0-9a-f]{64}) [ *](.+)$")
files <- tibble(sha256 = m[, 2], rel = m[, 3]) |> filter(!is.na(rel)) |>
  mutate(low = str_to_lower(paste0("/", rel)), path = file.path(ROOT, rel))

by_sha <- files |> arrange(!str_detect(rel, "^UMD_JPSM_coursework/"), nchar(rel)) |> distinct(sha256, .keep_all = TRUE)
# A bare file name (no folder) is not a path, so it never counts as "changed".
same_path <- function(o) if (!str_detect(o, "/")) NA_character_ else files$path[str_ends(files$low, fixed(paste0("/", str_to_lower(o))))][1]

found <- manifest |> left_join(select(by_sha, sha256, path), by = "sha256") |>
  mutate(same = map_chr(original, same_path),
         status = case_when(!is.na(path) ~ "found", !is.na(same) ~ "changed", TRUE ~ "missing"),
         path = coalesce(path, same)) |>
  select(id, source, course, doc_type, ext, pages, status, sha256, original, path, markdown)
write_csv(found, OUT)

cat(nrow(files), "files hashed\n")
print(count(found, pdf = ext == "pdf", status))
print(found |> filter(ext == "pdf") |> summarise(files = n(), pages = sum(pages), .by = c(doc_type, status)) |> arrange(doc_type))
print(found |> filter(status != "found") |> count(source, course, ext, status), n = 60)
print(found |> filter(status != "found") |> select(status, pages, original, path), n = 200, width = 200)
print(found |> filter(status == "found") |> count(root = str_extract(path, "(?<=D:/repos/)[^/]+")))
