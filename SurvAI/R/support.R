# support.R: how much of a question the library holds in one place.
# Function definitions and constants only. Needs dplyr, purrr, stringr and tibble attached, and
#   retrieve.R and memory.R sourced.

# The idf share of the question's terms found in the best single passage, 0 to 1: the summed idf of the
#   terms a passage holds over the summed idf of all the question's terms. A term the store does not
#   have counts at the idf of a term in no passage, the highest there is. Every passage is a candidate,
#   not only those a search returned, and the fused rank score plays no part (it cannot say how good a
#   match is). A question with no terms scores 0.
# A flag, not a block: it counts words, so it cannot tell that a passage answers the question.
support_score <- function(store, question) {
  if (!inherits(store, "memory_store")) stop("support_score() needs a memory_store.", call. = FALSE)
  ix = store$index$passage
  terms = query_terms(question)
  if (!length(terms)) return(0)
  n = length(ix$ids)
  m = match(terms, ix$term)
  idf = coalesce(ix$idf[m], log(1 + (n + 0.5) / 0.5))
  here = !is.na(m)
  if (!any(here)) return(0)
  rows = sequence(ix$n[m[here]], from = ix$from[m[here]])
  held = tibble(i = ix$row[rows], idf = rep(idf[here], ix$n[m[here]])) |> summarise(idf = sum(idf), .by = i)
  min(1, max(held$idf) / sum(idf))
}
