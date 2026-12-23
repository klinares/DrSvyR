suppressPackageStartupMessages({library(dplyr);library(purrr);library(tibble);library(stringr);library(DBI)})
S <- commandArgs(TRUE)[1]
st <- ragnar::ragnar_store_connect(file.path(S,"store_04_demo.duckdb"), read_only=TRUE)
gold <- tribble(~q,~heading,
"how do I get standard errors when only weights are on the file","Only weights are released","jackknife replication clusters","Replication",
"raking weights to margins","Calibration","straightlining in grids","Satisficing","same interviewer similar answers","Interviewer effects",
"folds and clusters in cross validation","Cross validation","predict who answers","Response propensity","delta method expansion of a ratio","Taylor linearization",
"respondent fatigue","Satisficing","panel attrition weighting class","Response propensity")
res <- gold |> mutate(rank=map2_int(q,heading,\(q,h){ r <- ragnar::ragnar_retrieve_bm25(st,q,top_k=10L); w <- which(str_detect(r$text,fixed(paste0("## ",h)))); if(length(w)) w[1] else NA_integer_}))
print(res, width=120); print(res |> summarise(n=n(),recall1=mean(coalesce(rank<=1,FALSE)),recall3=mean(coalesce(rank<=3,FALSE)),mrr=mean(coalesce(1/rank,0))))
t <- ragnar:::ragnar_tool_retrieve(st,"demo survey notes",top_k=2L)
ids <- map(1:3,\(i) jsonlite::fromJSON(t(text=list("clusters variance")))$chunk_id); str(ids)
st2 <- ragnar::ragnar_store_connect(file.path(S,"store_04_demo.duckdb")); cat("second read-only connection rows:", nrow(ragnar::ragnar_retrieve_bm25(st2,"raking",top_k=2L)),"\n")
dbDisconnect(st2@con); 
# invented vectors (seeded from characters, NOT a model) to exercise the vector path and its failure
fake <- \(x) { flag <- Sys.getenv("STORE_FAKE_DOWN"); if (nzchar(flag)) stop("embedding service unreachable"); t(vapply(x, \(s) { v <- as.numeric(table(factor(strsplit(tolower(s),"")[[1]], levels=letters))); v/sqrt(sum(v^2)+1e-9) }, numeric(26))) }
v <- ragnar::ragnar_store_create(":memory:", embed=fake, name="fake", extra_cols=tibble(level=character()))
walk2(c("a.md","b.md"),c("# Weights\n\nRaking adjusts weights to margins.\n\n# Clusters\n\nResample clusters in strata.","# Questions\n\nTired respondents straightline."),\(o,m){ch<-ragnar::markdown_chunk(ragnar::MarkdownDocument(m,origin=o),target_size=60,target_overlap=0,segment_by_heading_levels=1); ch$level<-if(o=="a.md")"grad" else "intro"; ragnar::ragnar_store_insert(v,ch)})
ragnar::ragnar_store_build_index(v)
print(ragnar::ragnar_retrieve(v,"raking weights",top_k=3L) |> select(any_of(c("chunk_id","origin","cosine_distance","bm25"))))
cat("vss filter:", tryCatch(paste(ragnar::ragnar_retrieve_vss(v,"raking weights",top_k=3L,filter=level=="intro")$origin,collapse=","),error=conditionMessage),"\n")
Sys.setenv(STORE_FAKE_DOWN="1")
cat("ragnar_retrieve, embedder down:", tryCatch({ragnar::ragnar_retrieve(v,"raking weights");"ok"},error=conditionMessage),"\n")
cat("ragnar_retrieve_bm25, embedder down, rows:", tryCatch(nrow(ragnar::ragnar_retrieve_bm25(v,"raking weights")),error=conditionMessage),"\n")
dbDisconnect(v@con); dbDisconnect(st@con)
