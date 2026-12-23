suppressPackageStartupMessages(library(tidyverse))
d <- "D:/repos/DrSvyR/SurvAI_Expert/data/catalog"
m <- read_csv(file.path(d, "manifest.csv"), col_types = cols(.default = "c"))
print(names(m)); print(nrow(m))
m |> select(any_of(c("source","course","type","doc_type","license","licence","private","author"))) |> map(\(x) print(sort(table(x), decreasing = TRUE) |> head(20))) |> invisible()
p <- read_csv(file.path(d, "passages.csv"), col_types = cols(.default = "c")); print(names(p)); print(nrow(p))
print(sum(str_detect(coalesce(p[[1]], ""), "practools|private")))
