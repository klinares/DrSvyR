# score.R: keyword retrieval scored against the gold questions, at document level. Definitions only.
# Limits: the questions were written from the documents, the field weights (FIELD_WEIGHTS in
#   R/retrieve.R) were tuned on half of them, and labels are at document level only.
# Needs dplyr, purrr, stringr, tibble and readr attached.

DEPTH <- 50L                        # passages asked of the search; a lower rank counts as not found
NOT_QUESTIONS <- c("2637", "8797")  # ids in gold.csv that are not questions

PROVENANCE <- "catalog_v2/provenance.csv"   # the short id of each document, by the id gold.csv names it with
SHORT_DOC <- "^D\\d{3}$"

# The gold questions whose document is in the store; docs: the store's document ids. gold.csv names
#   a document by its first id; when the store's ids are the short ones (D017), the question's document
#   is looked up in catalog_v2/provenance.csv.
gold_questions <- function(path, docs, provenance = PROVENANCE) {
  g = read_csv(path, col_types = cols(.default = col_character()), progress = FALSE) |>
    filter(!id %in% NOT_QUESTIONS)
  if (length(docs) && all(str_detect(docs, SHORT_DOC))) {
    pv = read_csv(provenance, col_types = cols(.default = col_character()), progress = FALSE)
    g = g |> mutate(doc_id = coalesce(pv$doc[match(doc_id, pv$legacy_id)], doc_id))
  }
  gone = g |> filter(!doc_id %in% docs)
  if (nrow(gone)) message(nrow(gone), " gold questions dropped, their document is not in the store: ",
                          paste0(gone$id, " (", coalesce(gone$doc_id, "no document"), ")", collapse = ", "))
  g |> filter(doc_id %in% docs)
}

# The documents each kept passage stands for: its own and those of its aliases. A list named by
#   passage_id. An alias id is <doc_id>#<part>, and a file name may itself hold "#"; with short ids it
#   is D017.p0042.
docs_of <- function(store) {
  alias = store$t$passage_aliases$alias_id
  x = bind_rows(
    tibble(passage_id = store$t$passages$passage_id, doc_id = store$t$passages$doc_id),
    tibble(passage_id = store$t$passage_aliases$passage_id,
           doc_id = if_else(str_detect(alias, "^D\\d{3}\\."), str_sub(alias, 1L, 4L), str_remove(alias, "#[^#]*$")))
  ) |> distinct()
  split(x$doc_id, x$passage_id)
}

# The position of the first passage in ids that stands for the document doc, or NA.
first_rank <- function(ids, doc, docs_of) {
  hit = which(map_lgl(docs_of[ids], function(d) doc %in% d))
  if (length(hit)) hit[1] else NA_integer_
}

# One row from a table with a column rank (NA: not found within DEPTH).
metrics <- function(res) tibble(n = nrow(res), hit1 = mean(res$rank %in% 1), hit5 = mean(res$rank %in% 1:5),
                                hit10 = mean(res$rank %in% 1:10), mrr = mean(coalesce(1 / res$rank, 0)))
