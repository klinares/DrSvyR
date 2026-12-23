suppressPackageStartupMessages({library(dplyr);library(purrr);library(stringr);library(tibble)})
setwd("D:/repos/DrSvyR/SurvAI_Expert")
MODEL_PROFILE <- list(); RETRIEVAL_MODE <- "keyword"; RERANK <- FALSE
source("R/retrieve.R"); source("R/memory.R")
g <- readr::read_csv("tests/gold.csv", show_col_types=FALSE) |> filter(!id %in% c(2637,8797)) |> arrange(id)
st <- memory_store("data/store/mem/full")
al <- st$t$passage_aliases; cat("alias cols:", names(al), "\n")
p <- st$t$passages
docs_of <- split(c(p$doc_id, al$alias_doc_id), c(p$passage_id, al$alias_id[seq_len(0)], al$passage_id))
rk <- map_int(seq_len(nrow(g)), function(i) {
  ids <- search_library(st, g$question[i], k=50L, mode="keyword", rerank=FALSE)$passages$passage_id
  w <- which(map_lgl(docs_of[ids], function(d) g$doc_id[i] %in% d)); if (length(w)) w[1] else NA_integer_ })
s <- function(x) x |> summarise(n=n(), hit5=mean(coalesce(rk<=5,FALSE)), hit10=mean(coalesce(rk<=10,FALSE)), mrr=mean(coalesce(1/rk,0)))
r <- mutate(g, rk=rk); print(s(r)); print(r |> group_by(kind) |> s())
