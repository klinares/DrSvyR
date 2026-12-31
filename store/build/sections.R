# Parent sections: runs of consecutive passages of one document. Passages and their ids are not changed.
# Definitions only; the caller attaches the tidyverse. Tibbles in, tibbles out, no database.
# `passages` needs passage_id (ending in a number), doc_id, heading_path, pages and text.

# Passages in document order, by the number that ends the id.
passage_order <- function(passages) {
  passages |>
    mutate(num = as.integer(str_extract(passage_id, "\\d+$"))) |>
    arrange(doc_id, num, passage_id)
}

# The section number of each passage of one document. A section closes when the next passage would take
# it past `cap` characters, or when the top heading changes and it already holds `min` characters.
pack_passages <- function(chars, top, cap, min) {
  if (!length(chars)) return(integer())
  step <- function(s, i) {
    closes = s$total + chars[i] > cap || (top[i] != top[i - 1L] && s$total >= min)
    if (closes) list(total = chars[i], n = s$n + 1L) else list(total = s$total + chars[i], n = s$n)
  }
  accumulate(seq_along(chars)[-1], step, .init = list(total = chars[1], n = 1L)) |> map_int("n")
}

section_map <- function(passages, cap = 4000L, min = 1500L) {
  passage_order(passages) |>
    mutate(chars = nchar(coalesce(text, "")), top = str_remove(coalesce(heading_path, ""), " > .*$")) |>
    mutate(n = pack_passages(chars, top, cap, min), .by = doc_id) |>
    transmute(passage_id, section_id = sprintf("%s.s%04d", doc_id, n)) |>
    as_tibble()
}

# The longest run of leading heading levels that all paths share; if none, the first path.
section_heading <- function(paths) {
  shared <- function(a, b) {
    k = seq_len(base::min(length(a), length(b)))
    a[k][cumall(a[k] == b[k])]
  }
  common = str_flatten(reduce(str_split(paths, fixed(" > ")), shared), " > ")
  if (nzchar(common)) common else paths[1]
}

# From the first page of the first labelled passage to the last page of the last one ("" if none has a label).
section_pages <- function(labels) {
  n = unlist(str_extract_all(labels, "\\d+"))
  if (!length(n)) return("")
  if (n[1] == n[length(n)]) paste("p.", n[1]) else paste0("pp. ", n[1], "-", n[length(n)])
}

section_table <- function(passages, map) {
  x = passage_order(passages) |> inner_join(map, by = "passage_id", relationship = "one-to-one")
  if (nrow(x) != nrow(map) || nrow(x) != nrow(passages)) stop("the map and the passages do not match", call. = FALSE)
  x |>
    summarise(doc_id = doc_id[1], heading = section_heading(coalesce(heading_path, "")),
              first_passage = passage_id[1], last_passage = passage_id[n()], n_passages = n(),
              chars = sum(nchar(coalesce(text, ""))), pages = section_pages(coalesce(pages, "")),
              .by = section_id) |>
    as_tibble()
}

# The text of each section in `ids`, in the order asked: its passage texts, a blank line between them.
# Section text is not stored. `chars` in section_table() does not count the blank lines.
section_text <- function(passages, map, ids) {
  unknown = setdiff(ids, map$section_id)
  if (length(unknown)) stop("unknown section id: ", unknown[1], call. = FALSE)
  x = passage_order(passages) |> inner_join(filter(map, section_id %in% ids), by = "passage_id")
  texts = split(x$text, x$section_id)
  map_chr(ids, function(id) str_flatten(texts[[id]], "\n\n"))
}
