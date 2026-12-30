# memory.R: the library search without a database. memory_store(dir) loads one export of build/store.R
#   (data/store/mem/full/ or mem/public/: .rds tables, raw 4-byte float vectors, meta.rds) into an object
#   of class "memory_store". The functions of R/retrieve.R take it where they take a DuckDB connection and
#   hand it to the mem_ function here that answers the same question: BM25 in dplyr with the same formula and
#   constants, cosine similarity as one product, the same order (score descending, then id in binary order),
#   the same limits and the same columns. DuckDB stays the reference: tests/parity.R compares the two.
# Function definitions and constants only. Needs dplyr, purrr, stringr and tibble attached; no database package.

MEMORY_FORMAT <- 1L
MEMORY_TABLES <- c("docs", "passages", "passage_aliases", "passage_tags", "formulas", "code", "code_functions",
                   "terms", "term_stats", "passage_len", "formula_terms", "formula_term_stats", "formula_len",
                   "code_terms", "code_term_stats", "code_len")
MEMORY_VECTORS <- c("passage_vec", "formula_vec", "code_vec")
MEMORY_CHUNK <- 2000L   # vectors read at a time

# ---- loading ------------------------------------------------------------------------------------------------------

memory_store <- function(dir) {
  fix = "run build/store.R export"
  if (!dir.exists(dir)) stop("The memory store folder ", dir, " is missing: ", fix, ".", call. = FALSE)
  path = function(name) file.path(dir, name)
  if (!file.exists(path("meta.rds"))) stop("The memory store ", dir, " has no meta.rds: ", fix, ".", call. = FALSE)
  meta = readRDS(path("meta.rds"))
  if (!is.list(meta) || !identical(meta$format, MEMORY_FORMAT))
    stop("The memory store ", dir, " has format ", paste(meta$format, collapse = ""), ", this code reads format ", MEMORY_FORMAT, ": ", fix, ".", call. = FALSE)
  has_vec = !is.null(meta$dimensions)
  files = c(path(paste0(MEMORY_TABLES, ".rds")),
            if (has_vec) c(path(paste0(MEMORY_VECTORS, ".f32")), path(paste0(MEMORY_VECTORS, "_ids.rds"))))
  gone = basename(files)[!file.exists(files)]
  if (length(gone)) stop("The memory store ", dir, " is incomplete (missing ", paste(gone, collapse = ", "), "): ", fix, ".", call. = FALSE)
  rows = function(table, n) {
    if (!identical(as.integer(n), as.integer(meta$rows[[table]])))
      stop("The memory store ", dir, ": ", table, " has ", n, " rows, meta.rds says ", meta$rows[[table]], ": ", fix, ".", call. = FALSE)
  }
  tb = set_names(map(MEMORY_TABLES, function(t) as_tibble(readRDS(path(paste0(t, ".rds"))))), MEMORY_TABLES)
  iwalk(tb, function(x, t) rows(t, nrow(x)))
  vec = if (has_vec) set_names(map(MEMORY_VECTORS, function(t) {
    ids = readRDS(path(paste0(t, "_ids.rds")))
    rows(t, length(ids))
    d = as.integer(meta$dimensions)
    if (file.size(path(paste0(t, ".f32"))) != length(ids) * d * 4) stop("The memory store ", dir, ": ", t, ".f32 has the wrong size: ", fix, ".", call. = FALSE)
    list(ids = ids, m = mem_read_vectors(path(paste0(t, ".f32")), length(ids), d))
  }), MEMORY_VECTORS)
  f = tb$formulas |> mutate(at = coalesce(tb$passage_aliases$passage_id[match(passage_id, tb$passage_aliases$alias_id)], passage_id))
  members = f |> inner_join(tb$docs |> select(doc_id = id, course, title), by = "doc_id") |> arrange_binary("formula_id")
  structure(list(dir = dir, meta = meta, t = tb, vec = vec,
                 index = list(passage = mem_index(tb$terms, tb$term_stats, tb$passage_len, "passage_id"),
                              formula = mem_index(tb$formula_terms, tb$formula_term_stats, tb$formula_len, "group_id"),
                              code = mem_index(tb$code_terms, tb$code_term_stats, tb$code_len, "code_id")),
                 formulas = f, members = members, by_group = split(seq_len(nrow(members)), members$group_id),
                 fpairs = distinct(tb$formulas, group_id, passage_id), general_groups = unique(tb$formulas$group_id[tb$formulas$general %in% TRUE]),
                 usable = tb$code |> filter(usable) |> select(code_id, passage_id)),
            class = "memory_store")
}

# Rows in binary (C locale) order by one column; ties keep their order.
arrange_binary <- function(x, col) x[order(x[[col]], method = "radix"), ]

# n vectors of d numbers from a file of 4-byte floats, as a d x n matrix with each column of length 1.
mem_read_vectors <- function(file, n, d) {
  con = file(file, "rb")
  on.exit(close(con))
  sizes = diff(c(seq(0L, n - 1L, by = MEMORY_CHUNK), n))
  chunks = map(sizes, function(m) {
    v = matrix(readBin(con, "numeric", n = m * d, size = 4L, endian = "little"), nrow = d)
    t(t(v) / sqrt(colSums(v * v)))
  })
  do.call(cbind, chunks)
}

# What a keyword search over one index needs: for each term the rows of its weights (the export is sorted
#   by term), its idf, and for each row the position of its id; the id lengths and their mean.
mem_index <- function(terms, stats, len, id) {
  ix = match(terms[[id]], len[[id]])
  terms = terms[!is.na(ix), ]
  ix = ix[!is.na(ix)]
  if (anyDuplicated(rle(terms$term)$values)) {
    o = order(terms$term, method = "radix")
    terms = terms[o, ]
    ix = ix[o]
  }
  r = rle(terms$term)
  list(term = r$values, from = cumsum(c(1L, head(r$lengths, -1L))), n = r$lengths, idf = stats$idf[match(r$values, stats$term)],
       row = ix, weight = terms$weight, ids = len[[id]], len = len$len, avgdl = mean(len$len))
}

# ---- the keyword score: the SQL of bm25_sql() ------------------------------------------------------------------------

# tibble(id, bm25) for the terms q over one index.
mem_bm25 <- function(ix, q, k1 = BM25_K1, b = BM25_B) {
  m = match(q, ix$term)
  m = m[!is.na(m) & !is.na(ix$idf[m])]
  rows = sequence(ix$n[m], from = ix$from[m])
  tibble(i = ix$row[rows], w = ix$weight[rows], idf = rep(ix$idf[m], ix$n[m])) |>
    mutate(part = idf * w * (k1 + 1) / (w + k1 * (1 - b + b * ix$len[i] / ix$avgdl))) |>
    summarise(bm25 = sum(part), .by = i) |>
    transmute(id = ix$ids[i], bm25)
}

# The first k rows by score descending, then id in binary order.
mem_top <- function(x, id, score, k) {
  o = order(x[[score]], x[[id]], decreasing = c(TRUE, FALSE), method = "radix")
  x[head(o, as.integer(k)), ]
}

mem_passages <- function(con, query, tags, k) {
  s = mem_bm25(con$index$passage, query_terms(query))
  tags = keep(tags, function(v) length(v) > 0)
  g = con$t$passage_tags
  hit = reduce(imap(tags, function(v, f) g$facet == f & g$value %in% v), `|`, .init = rep(FALSE, nrow(g)))
  ntag = tabulate(match(g$passage_id[hit], s$id), nrow(s))
  tibble(passage_id = s$id, score = s$bm25 * (1 + TAG_BOOST * ntag)) |> mem_top("passage_id", "score", k)
}

mem_formulas <- function(con, query, k) {
  q = query_terms(query)
  sc = if (length(q)) {
    fs = mem_bm25(con$index$formula, q) |> rename(group_id = id)
    ps = mem_bm25(con$index$passage, q) |> rename(passage_id = id)
    pg = inner_join(con$fpairs, ps, by = "passage_id") |> arrange(desc(bm25)) |> distinct(group_id, .keep_all = TRUE) |>
      transmute(group_id, pb = bm25)
    full_join(fs, pg, by = "group_id") |> transmute(group_id, score = coalesce(bm25, 0) + PARENT_WEIGHT * coalesce(pb, 0))
  } else con$formulas |> filter(name != "") |> summarise(score = n() * 1.0, .by = group_id)
  sc |> filter(group_id %in% con$general_groups) |> mem_top("group_id", "score", k)
}

mem_code <- function(con, query, k) {
  q = query_terms(query)
  cs = mem_bm25(con$index$code, q) |> rename(code_id = id)
  ps = mem_bm25(con$index$passage, q) |> rename(passage_id = id)
  con$usable |> left_join(cs, by = "code_id") |> left_join(ps, by = "passage_id", suffix = c("", ".p")) |>
    filter(!is.na(bm25) | !is.na(bm25.p)) |>
    transmute(code_id, score = coalesce(bm25, 0) + PARENT_WEIGHT * coalesce(bm25.p, 0)) |> mem_top("code_id", "score", k)
}

# ---- vectors ------------------------------------------------------------------------------------------------------

# What the store records about its vectors. query_prefix: what the model wants in front of a question
#   ("query: " for e5), "" when the store records none.
mem_vectors_meta <- function(con) if (is.null(con$meta$dimensions)) NULL else
  list(model = con$meta$model, dimensions = con$meta$dimensions, query_prefix = con$meta$embedding$query_prefix %||% "")

mem_nearest <- function(con, table, qvec, k, general) {
  v = con$vec[[table]]
  if (is.null(v)) stop("The memory store has no vectors (", table, ").", call. = FALSE)
  d = tibble(id = v$ids, sim = as.vector(crossprod(v$m, qvec / sqrt(sum(qvec * qvec)))))
  (if (isTRUE(general)) filter(d, id %in% con$general_groups) else d) |> mem_top("id", "sim", k)
}

# ---- rows ---------------------------------------------------------------------------------------------------------

# Text of the non-missing values joined with "; ", or NA when there are none (SQL string_agg).
mem_join <- function(x) if (any(!is.na(x))) paste(x[!is.na(x)], collapse = "; ") else NA_character_

# FORMULA_GROUP_SQL over member rows (formulas with their document): one row per group.
mem_groups <- function(x) {
  x = arrange_binary(x, "formula_id")
  x |> mutate(place = str_c(doc_id, coalesce(str_c(" p. ", page), str_c(" line ", line_from))), pid = passage_id) |>
    summarise(name = first(name), role = first(role), design = first(f_design), general = first(general), latex = first(latex),
              symbols = first(symbols), condition = first(condition), passage_id = first(passage_id), course = first(course),
              title = first(title), places_n = as.numeric(n()), places = mem_join(place), place_ids = list(pid), .by = group_id)
}

mem_formula_rows <- function(con, ids, score) {
  if (!length(ids)) return(tibble())
  r = mem_groups(con$members[sort(unlist(con$by_group[ids], use.names = FALSE)), ])
  r[match(ids, r$group_id), ] |> mutate(score = score)
}

mem_formulas_in_passages <- function(con, passage_ids, general) {
  if (!length(passage_ids)) return(tibble())
  only_general = isTRUE(general)
  m = con$formulas |> filter(at %in% passage_ids, !only_general | general %in% TRUE) |> distinct(group_id, at)
  x = inner_join(m, con$members |> select(-at), by = "group_id", relationship = "many-to-many")
  first_at = m |> mutate(at = match(at, passage_ids)) |> arrange(at) |> distinct(group_id, .keep_all = TRUE)
  mem_groups(x) |> left_join(first_at, by = "group_id") |> arrange(at, group_id) |> select(-at)
}

mem_code_rows <- function(con, ids, score) {
  if (!length(ids)) return(tibble())
  con$t$code[match(ids, con$t$code$code_id), c("code_id", "doc_id", "passage_id", "task", "packages", "functions", "code")] |>
    mutate(score = score)
}

mem_cards <- function(con, ids) {
  if (!length(ids)) return(tibble(id = character(), title = character(), markdown = character(), heading_path = character(),
                                  pages = character(), description = character(), text = character()))
  p = con$t$passages
  i = match(coalesce(con$t$passage_aliases$passage_id[match(ids, con$t$passage_aliases$alias_id)], ids), p$passage_id)
  j = match(p$doc_id[i], con$t$docs$id)
  i[is.na(j)] = NA_integer_
  tibble(id = ids, title = con$t$docs$title[j], markdown = con$t$docs$markdown[j], heading_path = p$heading_path[i],
         pages = p$pages[i], description = p$description[i], text = p$text[i]) |> mutate(across(-id, function(x) coalesce(x, "")))
}

mem_functions <- function(con) con$t$code_functions$fn

mem_private_docs <- function(con, prefix) {
  d = con$t$docs
  id = d$id[startsWith(sub("^.*/", "", d$markdown), prefix) %in% TRUE]
  id[order(id, method = "radix")]
}

mem_counts <- function(con) {
  t = con$t
  count = function(s, x) as.numeric(tabulate(match(x, s), length(s)))
  t$docs |> summarise(Documents = as.numeric(n_distinct(id)), .by = source) |> arrange_binary("source") |>
    mutate(Passages = count(source, t$passages$source), Formulas = count(source, t$formulas$source),
           `Code examples` = count(source, t$code$source[t$code$usable]))
}
