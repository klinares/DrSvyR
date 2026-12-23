suppressPackageStartupMessages({library(dplyr);library(purrr);library(stringr);library(tibble)})
setwd("D:/repos/DrSvyR/SurvAI_Expert")
MODEL_PROFILE <- list(); RETRIEVAL_MODE <- "keyword"; RERANK <- FALSE
source("R/retrieve.R"); source("R/memory.R")
g <- readr::read_csv("tests/gold.csv", show_col_types=FALSE); cat("gold rows:", nrow(g), "distinct ids:", n_distinct(g$id), "\n")
t0 <- system.time(st <- memory_store("data/store/mem/full"))[["elapsed"]]; cat("load s", t0, " object MB", as.numeric(object.size(st))/1024^2, "\n"); print(gc())
# keyword only, passage ranking by document, as the report's column a (2 passages per doc)
rk <- map_int(seq_len(nrow(g)), function(i) {
  q <- g$question[i]
  P <- rrf_fuse(list(search_passages(st, q)), RAW_WEIGHT*KEYWORD_WEIGHT + 0, RRF_K[["keyword"]])
  d <- str_remove(P$id, "#[^#]*$"); keep <- ave(seq_along(d), d, FUN=seq_along) <= PER_DOC
  w <- which(d[keep] == g$doc_id[i]); if (length(w)) w[1] else NA_integer_ })
s <- function(r) tibble(n=length(r), hit5=mean(coalesce(r<=5,FALSE)), hit10=mean(coalesce(r<=10,FALSE)), mrr=mean(coalesce(1/r,0)))
cat("keyword, all rows now\n"); print(s(rk))
qs <- c("telephone survey with only weights how to estimate variance","my file only has a weight column, standard errors")
walk(qs, function(q){ r <- search_library(st, q, mode="keyword", rerank=FALSE); cat("\nQ:", q, "| mode", r$mode, "\n"); print(paste(str_remove(r$passages$doc_id,"^jpsm/"), str_trunc(r$passages$heading_path,70), sep=" :: ")[1:6]) })
v <- st$vec$passage_vec$m[,1]; cat("\nR matrix cosine over", ncol(st$vec$passage_vec$m), "passages, seconds:", map_dbl(1:5, ~system.time(mem_nearest(st,"passage_vec",v,100L,FALSE))[["elapsed"]]), "\n")
cat("keyword search_library seconds:", system.time(search_library(st, qs[1], mode="keyword", rerank=FALSE))[["elapsed"]], "\n")
p <- st$t$passages
cat("passages under 20 words:", mean(str_count(p$text,"\\S+")<20), " over 400:", mean(str_count(p$text,"\\S+")>400), "\n")
cat("query embed cache files:", length(list.files("data/build/query_embed_cache", recursive=TRUE)), "\n")
