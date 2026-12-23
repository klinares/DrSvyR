suppressPackageStartupMessages({library(dplyr);library(purrr);library(tibble)})
# invented letter-count vectors, NOT a model
fake <- function(x) { if (nzchar(Sys.getenv("STORE_FAKE_DOWN"))) stop("embedding service unreachable"); base::t(vapply(x, function(s) as.numeric(table(factor(strsplit(tolower(s),"")[[1]], levels=letters)))+0.01, numeric(26))) }
v <- ragnar::ragnar_store_create(":memory:", embed=fake, name="fake", extra_cols=tibble(level=character()))
walk2(c("a.md","b.md"),c("# Weights\n\nRaking adjusts weights to margins.\n\n# Clusters\n\nResample clusters in strata.","# Questions\n\nTired respondents straightline."),\(o,m){ch<-ragnar::markdown_chunk(ragnar::MarkdownDocument(m,origin=o),target_size=60,target_overlap=0,segment_by_heading_levels=1); ch$level<-if(o=="a.md")"grad" else "intro"; ragnar::ragnar_store_insert(v,ch)})
ragnar::ragnar_store_build_index(v)
print(ragnar::ragnar_retrieve(v,"raking weights",top_k=3L,deoverlap=FALSE) |> select(any_of(c("chunk_id","origin","cosine_distance","bm25"))))
cat("vss filter:", tryCatch(paste(ragnar::ragnar_retrieve_vss(v,"raking weights",top_k=3L,filter=level=="intro")$origin,collapse=","),error=conditionMessage),"\n")
Sys.setenv(STORE_FAKE_DOWN="1")
cat("ragnar_retrieve, embedder down:", tryCatch({ragnar::ragnar_retrieve(v,"raking weights");"ok"},error=conditionMessage),"\n")
cat("ragnar_retrieve_bm25, embedder down, rows:", tryCatch(nrow(ragnar::ragnar_retrieve_bm25(v,"raking weights")),error=conditionMessage),"\n")
DBI::dbDisconnect(v@con)
ns <- asNamespace("rsconnect"); hit <- keep(ls(ns,all.names=TRUE), \(n) is.function(get(n,ns)) && any(grepl("max.bundle.size|max.bundle.files",deparse(get(n,ns))))); print(hit); walk(hit,\(n) print(grep("max.bundle|3e9|1e4|size",deparse(get(n,ns)),value=TRUE)))
