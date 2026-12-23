# eva_06: the 17 labels of page 18 that the first version can follow without extra data, by first check named. Reads page 18 only.
suppressPackageStartupMessages({library(purrr); library(stringr); library(dplyr); library(tibble)})
p <- readLines("D:/repos/SurvAI_brainstorm/18_flag_to_data_crosswalk.md", encoding = "UTF-8", warn = FALSE)
r <- p[which(p == "## The crosswalk"):which(p == "## Counts")] |> keep(\(x) str_starts(x, "\\|")) |> str_split("\\|") |> map(str_trim)
t <- tibble(flag = map_chr(r, 2), check = map_chr(r, 4), needs = map_chr(r, 5), support = map_chr(r, 6)) |> filter(!flag %in% c("Flag", "---")) |>
  mutate(needs = str_match(needs, "\\*\\*([^*.]+)")[, 2], support = str_match(support, "\\*\\*([^*.]+)")[, 2]) |>
  filter(needs %in% c("Any file", "Named condition"), str_detect(check, "INR|HEAP|STR|CONS")) |>
  mutate(first = if_else(str_detect(check, "^INR within"), "INR in group", str_extract(check, "^[A-Z]+")))
cat("labels:", nrow(t), "\n"); print(select(t, flag, first, check, needs, support), n = 30, width = 150); print(count(t, first)); print(count(t, first, support))
