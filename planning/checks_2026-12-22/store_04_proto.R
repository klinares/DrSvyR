suppressPackageStartupMessages({library(dplyr);library(purrr);library(tibble);library(stringr);library(DBI)})
S <- commandArgs(TRUE)[1]; path <- file.path(S,"store_04_demo.duckdb"); unlink(path)
docs <- tribble(~origin,~title,~level,~md,
"notes/variance.md","Invented notes on variance","graduate","# Variance estimation\n\n## Taylor linearization\n\nLinearization approximates a nonlinear statistic such as a ratio by a first order expansion and then applies the usual with-replacement cluster variance formula. It needs stratum and cluster identifiers.\n\n## Replication\n\nThe jackknife drops one cluster at a time and reweights the rest. Balanced repeated replication suits two clusters per stratum. The bootstrap resamples clusters within strata.\n\n## Only weights are released\n\nWhen a file has a final weight but no strata or clusters, a common fallback treats records as drawn with replacement. Standard errors then ignore clustering and are usually too small.\n",
"notes/nonresponse.md","Invented notes on nonresponse","graduate","# Nonresponse\n\n## Response propensity\n\nA logistic model or random forest predicts who answers. Inverse propensity classes adjust the base weight.\n\n## Calibration\n\nRaking adjusts weights to known margins. Calibration to auxiliary totals can lower both bias and variance.\n",
"notes/measurement.md","Invented notes on questionnaires","intro","# Measurement\n\n## Satisficing\n\nTired respondents take shortcuts such as straightlining a grid or choosing the first option.\n\n## Interviewer effects\n\nAnswers collected by the same interviewer resemble each other, which inflates variance in telephone and face to face work.\n",
"notes/learning.md","Invented notes on machine learning","graduate","# Machine learning with survey data\n\n## Cross validation\n\nFolds should keep whole clusters together, otherwise the prediction error looks too small. Weights enter the loss function.\n")
store <- ragnar::ragnar_store_create(path, embed=NULL, name="demo", title="Demo survey notes",
  extra_cols=tibble(doc_title=character(), level=character(), parent_key=character()))
pwalk(docs, \(origin,title,level,md){
  ch <- ragnar::markdown_chunk(ragnar::MarkdownDocument(md, origin=origin), target_size=400, target_overlap=0, segment_by_heading_levels=1:2)
  ch$context <- paste0("Source: ", title, "\n", ch$context); ch$doc_title <- title; ch$level <- level
  ch$parent_key <- paste0(origin, "#", str_extract(ch$context, "(?m)(?<=^## ).*$"))
  ragnar::ragnar_store_insert(store, ch)})
ragnar::ragnar_store_build_index(store, type="fts")
themes <- tribble(~theme_id,~parent_id,~label,
 "tse",NA,"Total survey error","tse.sampling","tse","Sampling error","tse.sampling.variance","tse.sampling","Variance estimation",
 "tse.nonresponse","tse","Nonresponse error","tse.measurement","tse","Measurement error","ml",NA,"Data science and survey ML","ml.validation","ml","Validation")
chunks <- dbGetQuery(store@con,"select chunk_id, origin, context, text from chunks order by chunk_id")
print(as_tibble(chunks), width=200)
pt <- chunks |> transmute(chunk_id, theme_id=case_when(str_detect(origin,"variance")~"tse.sampling.variance",str_detect(origin,"nonresp")~"tse.nonresponse",str_detect(origin,"measure")~"tse.measurement",TRUE~"ml.validation")) |>
  bind_rows(chunks |> filter(str_detect(text,"propensity|interviewer")) |> transmute(chunk_id, theme_id=if_else(str_detect(text,"propensity"),"ml","tse.sampling.variance")))
dbWriteTable(store@con,"theme",themes); dbWriteTable(store@con,"passage_theme",pt)
dbDisconnect(store@con, shutdown=TRUE)
cat("size bytes", file.size(path), "\n")
st <- ragnar::ragnar_store_connect(path, read_only=TRUE)
cat("tables after reconnect:", dbListTables(st@con), "\n")
show <- \(x) x |> select(any_of(c("chunk_id","origin","bm25","metric_value","text"))) |> mutate(text=str_sub(str_squish(text),1,60)) |> print(width=160)
cat("--- plain BM25\n"); show(ragnar::ragnar_retrieve(st,"file has weights but no strata or clusters",top_k=3L))
cat("--- vocabulary gap\n"); show(ragnar::ragnar_retrieve(st,"respondent fatigue",top_k=3L))
cat("--- vector of queries\n"); show(ragnar::ragnar_retrieve(st,c("respondent fatigue","satisficing straightlining tired"),top_k=2L))
under <- \(root) dbGetQuery(st@con,"with recursive t(theme_id) as (select theme_id from theme where theme_id=? union all select c.theme_id from theme c join t on c.parent_id=t.theme_id) select distinct chunk_id from passage_theme join t using(theme_id)", params=list(root))$chunk_id
ids <- under("tse.sampling"); cat("chunks under tse.sampling:", ids, "\n")
cat("--- theme filter\n"); show(ragnar::ragnar_retrieve_bm25(st,"clusters variance",top_k=5L, filter=chunk_id %in% !!ids))
cat("--- column filter\n"); show(ragnar::ragnar_retrieve_bm25(st,"variance",top_k=5L, filter=level=="intro"))
rrf <- \(lists,k=60) map(lists,\(x) tibble(chunk_id=x, s=1/(k+seq_along(x)))) |> list_rbind() |> summarise(score=sum(s),.by=chunk_id) |> arrange(desc(score),chunk_id)
gold <- tribble(~q,~heading,
"how do I get standard errors when only weights are on the file","Only weights are released","jackknife replication clusters","Replication",
"raking weights to margins","Calibration","straightlining in grids","Satisficing","same interviewer similar answers","Interviewer effects",
"folds and clusters in cross validation","Cross validation","predict who answers","Response propensity","delta method expansion of a ratio","Taylor linearization",
"respondent fatigue","Satisficing")
res <- gold |> mutate(rank=map2_int(q,heading,\(q,h){ r <- ragnar::ragnar_retrieve_bm25(st,q,top_k=10L); w <- which(str_detect(r$context,fixed(h))); if(length(w)) w[1] else NA_integer_}))
print(res); print(res |> summarise(n=n(),recall1=mean(coalesce(rank<=1,FALSE)),recall3=mean(coalesce(rank<=3,FALSE)),mrr=mean(coalesce(1/rank,0))))
print(rrf(list(c(1,2,3),c(3,1))))
t <- ragnar:::ragnar_tool_retrieve(st,"demo survey notes",top_k=2L); cat("tool class:",class(t),"\n")
cat("--- tool called directly, no chat, twice\n"); walk(1:2,\(i) cat(str_sub(tryCatch(t(text=list("clusters variance")),error=conditionMessage),1,500),"\n"))
dbDisconnect(st@con, shutdown=TRUE)
