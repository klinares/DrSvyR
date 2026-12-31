# Run from inside store/, after build/make.R:  Rscript --no-init-file tests/test_full.R
# export/full against export/base: the unchanged memory.R loads it, the ids are whole, keyword scores
#   are those of baseline_keyword.csv and no lower than the first store's (baseline_keyword_first_store.csv), only
#   docs, passage_tags and meta differ, and theme tags reorder but never remove a passage.
#   No model, no embedding. Prints counts and ids, never passage text.

stopifnot("run from inside store/" = basename(getwd()) == "store")
suppressPackageStartupMessages({ library(tidyverse) })
source("build/build_store.R")   # definitions only here: read_sources(), and through it build/extend.R, themes.R and sections.R
walk(c("R/retrieve.R", "R/memory.R", "R/embed.R", "tests/score.R"), source)

ok <- function(...) message("ok  ", ...)
check <- function(cond, ...) if (!isTRUE(cond)) stop("FAILED: ", ..., call. = FALSE) else ok(...)
md5 <- function(dir, files) unname(tools::md5sum(file.path(dir, files)))
read <- function(dir, table) readRDS(file.path(dir, paste0(table, ".rds")))

# ---- loading ------------------------------------------------------------------------------------------------

store <- memory_store(FULL_DIR)
base <- memory_store(BASE_DIR)
check(nrow(store$t$passages) == 10214L && is.null(store$vec) && is.null(base$vec),
      "memory_store('export/full') loads with 10,214 passages and no vectors (those are in export_e5)")
ids <- list(passages = "passage_id", passage_aliases = "alias_id", formulas = "formula_id", code = "code_id")
iwalk(ids, function(col, t) check(!anyNA(store$t[[t]][[col]]) && !anyDuplicated(store$t[[t]][[col]]),
                                  t, "$", col, ": ", length(store$t[[t]][[col]]), " ids, none missing, none twice"))

# ---- what differs from base ---------------------------------------------------------------------------------

new_files <- paste0(c("sections", "passage_section", "themes", "theme_alias"), ".rds")
check(setequal(list.files(FULL_DIR), c(list.files(BASE_DIR), new_files)),
      "the files are those of base and ", toString(new_files))

same_files <- setdiff(list.files(BASE_DIR), c("docs.rds", "passage_tags.rds", "meta.rds"))
check(identical(md5(FULL_DIR, same_files), md5(BASE_DIR, same_files)),
      "all ", length(same_files), " other files of base have the same md5")
tables <- setdiff(MEMORY_TABLES, c("docs", "passage_tags"))
check(all(map_lgl(tables, function(t) identical(store$t[[t]], base$t[[t]]))),
      "all ", length(tables), " tables other than docs and passage_tags load identical to base")

docs <- read(FULL_DIR, "docs")
base_docs <- read(BASE_DIR, "docs")
check(identical(names(docs), c(names(base_docs), "doc_type")) && identical(select(docs, -doc_type), base_docs),
      "docs differs from base only by doc_type")
# The manifest as build/build_store.R hands it to extend_export(): id and doc_type from the documents' headers.
man <- read_sources()$manifest |> select(id, doc_type)
MANIFEST_CSV <- tempfile(fileext = ".csv")
write_csv(man, MANIFEST_CSV)
check(!anyNA(docs$doc_type) && all(nzchar(docs$doc_type)) && identical(docs$doc_type, man$doc_type[match(docs$id, man$id)]),
      "every document has the manifest's doc_type: ",
      toString(str_c(names(table(docs$doc_type)), " ", as.integer(table(docs$doc_type)))))

tags <- read(FULL_DIR, "passage_tags")
base_tags <- read(BASE_DIR, "passage_tags")
check(nrow(anti_join(base_tags, tags, by = names(base_tags))) == 0 &&
        identical(as.data.frame(filter(tags, facet != "theme")), as.data.frame(base_tags)),
      "all ", nrow(base_tags), " original tag rows are still there, unchanged and in order")
theme_rows <- filter(tags, facet == "theme")
check(identical(as.data.frame(theme_rows), as.data.frame(theme_tags(base_tags, "themes"))) && nrow(theme_rows) > 0 &&
        !anyDuplicated(theme_rows) && all(theme_rows$passage_id %in% store$t$passages$passage_id),
      "the added rows are the ", nrow(theme_rows), " rows of theme_tags(), distinct, on known passages")

# ---- sections and themes ------------------------------------------------------------------------------------

map_full <- read(FULL_DIR, "passage_section")
sections <- read(FULL_DIR, "sections")
check(!anyDuplicated(map_full$passage_id) && setequal(map_full$passage_id, store$t$passages$passage_id) &&
        !anyNA(map_full$section_id), "every one of the ", nrow(store$t$passages), " passages has one section")
check(!anyDuplicated(sections$section_id) && setequal(sections$section_id, map_full$section_id) &&
        sum(sections$n_passages) == nrow(map_full), "sections.rds has one row for each of the ", nrow(sections), " sections")
check(identical(map_full, section_map(store$t$passages)) && identical(sections, section_table(store$t$passages, map_full)),
      "both are what build/sections.R gives for these passages")
themes <- read(FULL_DIR, "themes")
alias <- read(FULL_DIR, "theme_alias")
from_csv <- read_themes("themes")
check(identical(as.data.frame(themes), as.data.frame(plain(from_csv$theme))) &&
        identical(as.data.frame(alias), as.data.frame(plain(from_csv$alias))),
      "themes.rds (", nrow(themes), ") and theme_alias.rds (", nrow(alias), ") hold the theme files")

# ---- meta ---------------------------------------------------------------------------------------------------

meta <- store$meta
check(identical(meta$format, 1L) && identical(meta$dimensions, base$meta$dimensions) && identical(meta$model, base$meta$model),
      "meta: format 1, model and dimensions of base")
check(identical(meta$rows[names(meta$rows) != "passage_tags"], base$meta$rows[names(base$meta$rows) != "passage_tags"]) &&
        meta$rows$passage_tags == nrow(tags), "meta: row counts are base's, passage_tags updated to ", nrow(tags))
check(identical(meta$extra, list(sections = nrow(sections), passage_section = nrow(map_full), themes = nrow(themes),
                                 theme_alias = nrow(alias))), "meta: extra holds the four added row counts")
check(identical(meta$version, full_version(base$meta$version, docs, theme_rows, themes, alias, sections, map_full)) &&
        meta$version != base$meta$version, "meta: version is the md5 of the base version and the added content")
again_dir <- file.path(tempfile("extend"), "full")
again <- suppressMessages(extend_export(BASE_DIR, again_dir))
check(identical(again$version, meta$version) &&
        identical(md5(again_dir, setdiff(list.files(FULL_DIR), "meta.rds")), md5(FULL_DIR, setdiff(list.files(FULL_DIR), "meta.rds"))),
      "a second build gives the same version and the same files, meta.rds apart")
unlink(dirname(again_dir), recursive = TRUE)
check(!dir.exists(paste0(FULL_DIR, ".tmp")) && !dir.exists(paste0(FULL_DIR, ".old")), "no temporary export folder is left")

# ---- keyword baseline, no tags ------------------------------------------------------------------------------

MODEL_PROFILE <- "test"
RETRIEVAL_MODE <- "keyword"
RERANK <- FALSE
g <- gold_questions("tests/gold.csv", store$t$docs$id)
of <- docs_of(store)
res <- g |> mutate(rank = map2_int(question, doc_id, function(q, doc) {
  r = search_library(store, q, k = DEPTH, mode = "keyword", rerank = FALSE, key = "", profile = "test")
  first_rank(r$passages$passage_id, doc, of)
}))
out <- bind_rows(metrics(res) |> mutate(set = "all", .before = 1),
                 split(res, res$kind) |> map(metrics) |> list_rbind(names_to = "set"))
tmp <- tempfile(fileext = ".csv")
write_csv(out, tmp)
print(as.data.frame(mutate(out, across(c(hit1, hit5, hit10, mrr), function(x) round(x, 3)))), row.names = FALSE)
check(identical(readLines(tmp), readLines("tests/baseline_keyword.csv")), "metrics with no tags equal baseline_keyword.csv exactly")
first <- read_csv("tests/baseline_keyword_first_store.csv", col_types = cols(set = col_character(), .default = col_double()), progress = FALSE)
no_lower <- function(col) all(out[[col]] >= first[[col]][match(out$set, first$set)] - 1e-9)   # the file holds 16 digits
check(no_lower("hit1") && no_lower("hit5") && no_lower("hit10"),
      "hit@1, hit@5 and hit@10 are no lower than the first store's, for all questions and for each kind")

# ---- tags boost and never remove ----------------------------------------------------------------------------

query <- "how do I estimate the variance of a mean from a stratified cluster sample"
tags_q <- list(theme = "variance_estimation")
all_k <- nrow(store$t$passages)
plain_hits <- scored_passages(store, query, list(), k = all_k)
tagged_hits <- scored_passages(store, query, tags_q, k = all_k)
check(nrow(plain_hits) > 0 && nrow(tagged_hits) == nrow(plain_hits) && setequal(tagged_hits$passage_id, plain_hits$passage_id),
      "scored_passages(k = all): the same ", nrow(plain_hits), " ids with and without theme = variance_estimation")
check(!identical(tagged_hits$passage_id, plain_hits$passage_id), "and in a different order")
boosted <- theme_rows$passage_id[theme_rows$value == tags_q$theme]
ratio <- tagged_hits$score / plain_hits$score[match(tagged_hits$passage_id, plain_hits$passage_id)]
check(any(tagged_hits$passage_id %in% boosted) &&
        isTRUE(all.equal(ratio, if_else(tagged_hits$passage_id %in% boosted, 1 + TAG_BOOST, 1))),
      "the ", sum(tagged_hits$passage_id %in% boosted), " tagged ones score ", 1 + TAG_BOOST, " times as much, the rest the same")

found <- map(list(list(), tags_q), function(x)
  search_library(store, query, tags = x, mode = "keyword", rerank = FALSE, key = "", profile = "test")$passages$passage_id)
check(length(found[[2]]) > 0 && !identical(found[[1]], found[[2]]),
      "search_library() with those tags runs and its order changes: ", length(setdiff(found[[2]], found[[1]])),
      " of ", length(found[[2]]), " passages differ from the untagged result")
message("All checks passed.")
