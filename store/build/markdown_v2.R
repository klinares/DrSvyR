# markdown_v2.R: writes markdown_v2/ and catalog_v2/ from markdown/, catalog/ and the page check's change
#   table (verify/full/changes.csv). Nothing in markdown/ or catalog/ is changed. No model, no key.
# Run from inside store/:  Rscript --no-init-file build/markdown_v2.R
# The five rules (planning/checks_2026-12-29/markers_plan.md):
#   1. a marker line before every passage, <!-- p D017.p0042 -->; the catalog joins on that id
#   2. a hash of each passage's text; formulas and code are found inside their passage (line offset
#      from the marker, number of lines) and carry their own hash
#   3. short ids from the registry catalog_v2/ids.csv
#   4. a header of id, title, doc_type and checked; where a document came from is in provenance.csv
#   5. page furniture is left out; furniture_removed.csv records every line taken out
# Before that, the corrections marked apply = yes are made: each replaces one exact stretch of text
#   that occurs once in its document, without changing the number of lines.
# Writes catalog_v2/: ids.csv, provenance.csv, passages.csv, formulas.csv, code.csv, furniture_removed.csv,
#   changes_applied.csv, receipt.csv (a checksum per file). Stops if a check at the end does not hold.

suppressPackageStartupMessages({ library(tidyverse) })
stopifnot("run from inside store/" = basename(getwd()) == "store")
source("build/library_store.R")   # definitions only: marked_passages(), doc_header(), neutral_title(), part_id(), text_hash(), ...

MD_OUT <- "markdown_v2"
CAT_OUT <- "catalog_v2"
CHANGES <- "verify/full/changes.csv"
CHECKED_ON <- "2026-12-29"
sha_file <- function(path) map_chr(path, function(p) digest::digest(p, algo = "sha256", file = TRUE))
raw_md <- function(path) str_remove(readLines(path, warn = FALSE, encoding = "UTF-8"), "\r$")   # as on disk: no repair of code fences

# The corrections of one document, made in order on its text. A correction whose text is no longer
#   there exactly once, or that would change the number of lines, is not made and says why.
apply_changes <- function(l, ch) {
  text = paste(l, collapse = "\n")
  status = character(nrow(ch))
  for (i in seq_len(nrow(ch))) {   # in order: a correction may depend on the one before it
    n = str_count(text, fixed(ch$wrong_text[i]))
    same = str_count(ch$wrong_text[i], "\n") == str_count(ch$right_text[i], "\n")
    if (n == 1L && same) { text = stringi::stri_replace_first_fixed(text, ch$wrong_text[i], ch$right_text[i]); status[i] = "applied" }
    else status[i] = if (!same) "not applied: would change the number of lines" else sprintf("not applied: the text occurs %d times", n)
  }
  out = str_split_1(text, "\n")
  if (length(out) != length(l)) stop("A correction changed the number of lines.", call. = FALSE)
  list(lines = out, status = status)
}

# The lines of the new document, and for each old line the new line it became (NA: header or furniture).
new_lines <- function(l, p, fur, header) {
  h = which(l == "---")[2]
  keep = seq_along(l) > h & !seq_along(l) %in% fur
  mark = seq_along(l) %in% p$line_from
  at = cumsum(mark + keep) + length(header)          # where each old line ends up, counting the markers before it
  tag = rep(NA_character_, length(l)); tag[p$line_from] = sprintf(P_MARK, p$pid)
  body = unlist(map(which(seq_along(l) > h), function(i) c(if (mark[i]) tag[i], if (keep[i]) l[i])))
  list(lines = c(header, body), new = if_else(keep, at, NA_integer_), marker = set_names(at[p$line_from] - keep[p$line_from], p$pid))
}

v2_main <- function() {
  t0 = Sys.time()
  if (dir.exists(MD_OUT) || dir.exists(CAT_OUT)) stop(MD_OUT, "/ or ", CAT_OUT, "/ is already there: move it aside first; nothing is overwritten.", call. = FALSE)
  dir.create(MD_OUT); dir.create(CAT_OUT)
  man = read_cat("manifest.csv")
  ids = short_ids(man$id, file.path("library", "ids.csv"))
  doc = set_names(ids$doc[match(man$id, ids$doc_id)], man$id)
  raw = map(set_names(man$markdown, man$id), raw_md)
  ch_all = read_csv(CHANGES, col_types = cols(.default = col_character()), na = character(), progress = FALSE) |> filter(verdict == "confirmed")
  ch = ch_all |> filter(apply == "yes")
  P = read_cat("passages.csv") |> mutate(across(c(line_from, line_to), as.integer), pid = part_id(doc[doc_id], passage_id, "p", 4L))
  Fm = read_cat("formulas.csv") |> mutate(across(c(line_from, line_to), as.integer), fid = part_id(doc[doc_id], formula_id, "f", 3L))
  K = read_cat("code.csv") |> mutate(across(c(line_from, line_to), as.integer), cid = part_id(doc[doc_id], code_id, "c", 3L))
  furt = read_cat("furniture.csv") |> transmute(doc_id, kind, n = split_semi(lines)) |> unnest(n) |> mutate(n = as.integer(n))
  # A setup chunk repeated across documents was counted as furniture, but it is a code block of the
  #   catalog: lines inside a code block stay.
  in_code = K |> transmute(doc_id, n = map2(line_from, line_to, seq.int)) |> unnest(n)
  furt = anti_join(furt, in_code, by = c("doc_id", "n"))
  fur = split(furt$n, furt$doc_id)
  conv = map_chr(raw, header_field, "converted_by")
  title = neutral_title(map_chr(raw, header_field, "title"), man$doc_type, unname(doc[man$id]))
  from_pdf = !str_detect(conv, "no model")
  held = ch_all |> filter(apply != "yes") |> count(markdown, name = "held")

  per_doc = imap(raw, function(l, d) {
    i = match(d, man$id)
    c1 = ch[ch$markdown == man$markdown[i], ]
    fixed_l = apply_changes(l, c1)
    n_held = coalesce(held$held[match(man$markdown[i], held$markdown)], 0L) + sum(fixed_l$status != "applied")
    checked = if (!from_pdf[i]) "made from the source text by rule" else
      paste0("every PDF page compared with a second reading and the differences judged against the page image, ", CHECKED_ON,
             if (sum(fixed_l$status == "applied")) sprintf("; %d corrections made", sum(fixed_l$status == "applied")) else "",
             if (n_held) sprintf("; %d confirmed corrections not yet made", n_held) else "")
    p = P[P$doc_id == d, ]
    nl = new_lines(fixed_l$lines, p, fur[[d]], doc_header(doc[[d]], title[i], man$doc_type[i], checked))
    file = file.path(MD_OUT, paste0(doc[[d]], ".md"))
    writeLines(enc2utf8(nl$lines), file, useBytes = TRUE)
    # formulas and code: inside which passage, how many lines after its marker, how many lines, and the hash of those lines
    inside = function(X, id) {
      if (!nrow(X)) return(tibble())
      # the passage that holds it; if none does, the last passage that starts before it (its text now
      #   runs to the next marker); if there is none before it, no passage and the offset counts from the top of the file
      holder = map_int(X$line_from, function(a) { j = which(p$line_from <= a); if (length(j)) max(j) else NA_integer_ })
      first = map2_int(X$line_from, X$line_to, function(a, b) { k = nl$new[a:b]; if (all(is.na(k))) NA_integer_ else min(k, na.rm = TRUE) })
      last = map2_int(X$line_from, X$line_to, function(a, b) { k = nl$new[a:b]; if (all(is.na(k))) NA_integer_ else max(k, na.rm = TRUE) })
      tibble(id = X[[id]], pid = coalesce(p$pid[holder], ""), offset = first - coalesce(unname(nl$marker[p$pid[holder]]), 0L), lines = last - first + 1L,
             hash = map2_chr(first, last, function(a, b) if (is.na(a)) NA_character_ else text_hash(paste(nl$lines[a:b], collapse = "\n"))))
    }
    list(doc = doc[[d]], file = file, checked = checked, lines_before = length(l), lines_after = length(nl$lines),
         changes = c1 |> mutate(doc = doc[[d]], status = fixed_l$status),
         furniture = tibble(doc = doc[[d]], old_line = sort(intersect(fur[[d]], seq_along(l))), text = l[sort(intersect(fur[[d]], seq_along(l)))]),
         formulas = inside(Fm[Fm$doc_id == d, ], "fid"), code = inside(K[K$doc_id == d, ], "cid"),
         old_text = tibble(pid = p$pid, old = map2_chr(p$line_from, p$line_to, function(a, b) slice_text(fix_fences(l), a, b, fur[[d]]))))
  })

  # read every document back, by marker, as the build will
  back = map(per_doc, function(x) marked_passages(read_md(x$file)) |> mutate(doc = x$doc)) |> list_rbind()
  old = map(per_doc, "old_text") |> list_rbind()
  pc = P |> transmute(pid, doc = unname(doc[doc_id]), heading_path, page_from, page_to, chars, description, tse, stage, design, kind, topic, topic_free) |>
    left_join(back |> select(pid, text), by = "pid") |> mutate(hash = text_hash(text), changed = text != old$old[match(pid, old$pid)])
  stopifnot("a passage has no marker" = !anyNA(pc$text), "a marker names no passage" = all(back$pid %in% pc$pid), "an id is given twice" = !anyDuplicated(back$pid))
  fc = map(per_doc, "formulas") |> list_rbind(); kc = map(per_doc, "code") |> list_rbind()
  stopifnot("a formula was not placed" = !anyNA(fc$offset))
  lost = kc |> filter(is.na(offset))   # should be none
  if (nrow(lost)) message(nrow(lost), " code block(s) could not be placed and are listed without a place: ", paste(lost$id, collapse = ", "))
  changes = map(per_doc, "changes") |> list_rbind()

  write = function(x, name) write_csv(x, file.path(CAT_OUT, name), eol = "\n", na = "")
  write(ids |> filter(doc_id %in% man$id), "ids.csv")
  write(tibble(doc = unname(doc[man$id]), legacy_id = man$id, source = man$source, course = man$course, course_title = map_chr(raw, header_field, "course_title"),
               original = man$original, sha256 = man$sha256, converted_by = conv, converted_at = map_chr(raw, header_field, "converted_at"),
               pages = man$pages, checked = map_chr(per_doc, "checked")), "provenance.csv")
  write(pc |> select(-text, -changed), "passages.csv")
  write(Fm |> transmute(fid, doc = unname(doc[doc_id]), page, latex, eq_number, latex_norm, group_id, f_model, name, role, f_design, f_tse, general, symbols, condition) |>
          left_join(fc, by = c(fid = "id")) |> relocate(pid, offset, lines, hash, .after = doc), "formulas.csv")
  write(K |> transmute(cid, doc = unname(doc[doc_id]), language, page, is_output, parses, packages, functions, task) |>
          left_join(kc, by = c(cid = "id")) |> relocate(pid, offset, lines, hash, .after = doc), "code.csv")
  write(map(per_doc, "furniture") |> list_rbind(), "furniture_removed.csv")
  write(changes |> select(doc, key, severity, kind, status, wrong_text, right_text, note), "changes_applied.csv")
  walk(c("vocabulary.csv"), function(f) file.copy(file.path(CAT_DIR, f), file.path(CAT_OUT, f)))
  files = c(map_chr(per_doc, "file"), list.files(CAT_OUT, full.names = TRUE))
  n_ch = changes |> filter(status == "applied") |> count(doc)
  write(tibble(file = files, sha256 = sha_file(files), doc = c(map_chr(per_doc, "doc"), rep("", length(files) - length(per_doc))),
               source_file = c(man$markdown, rep("", length(files) - length(per_doc))),
               source_sha256 = c(sha_file(man$markdown), rep("", length(files) - length(per_doc))),
               lines_before = c(map_int(per_doc, "lines_before"), rep(NA, length(files) - length(per_doc))),
               lines_after = c(map_int(per_doc, "lines_after"), rep(NA, length(files) - length(per_doc)))) |>
          mutate(corrections = if_else(nzchar(doc), coalesce(n_ch$n[match(doc, n_ch$doc)], 0L), NA_integer_)), "receipt.csv")

  message(sprintf("markdown_v2: %d documents, %d passages with a marker, %d formulas and %d code blocks placed.", length(per_doc), nrow(pc), nrow(fc), nrow(kc)))
  message(sprintf("Corrections: %d made, %d not made. Passages whose text changed: %d. Furniture lines left out: %d.",
                  sum(changes$status == "applied"), sum(changes$status != "applied"), sum(pc$changed), nrow(map(per_doc, "furniture") |> list_rbind())))
  print(table(changes$status))
  message(sprintf("Done in %.0f s.", as.numeric(difftime(Sys.time(), t0, units = "secs"))))
}

if (sys.nframe() == 0L) v2_main()
