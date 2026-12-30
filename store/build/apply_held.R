# apply_held.R: the second stage of markdown_v2. Makes the confirmed corrections that build/markdown_v2.R
#   held back (they change the number of lines, or their text occurs more than once in the document),
#   each inside its own page, and records the decision taken on every one of them.
# Run from inside store/, once, after build/markdown_v2.R:  Rscript --no-init-file build/apply_held.R
# Reads catalog_v2/held_corrections.csv: one row per held correction with decision (yes or no), reason,
#   mode (replace: wrong_text occurs once on the page and becomes right_text; append: right_text is added
#   at the end of the page) and figure_text (yes: the text is printed inside a figure).
# Changes in markdown_v2/ only the documents concerned (git keeps what they were), and in catalog_v2/:
#   formulas.csv and code.csv (the place of a formula or code block below an insertion, in the same
#   passage, moves down by the lines added), passages.csv (hashes), provenance.csv (checked),
#   changes_applied.csv (rows added), receipt.csv. No model, no key. Stops before writing if a
#   correction does not fit or a formula or code block is no longer where the catalog says.

suppressPackageStartupMessages({ library(tidyverse) })
stopifnot("run from inside store/" = basename(getwd()) == "store")
source("build/build_v2.R")   # definitions only: v2_csv(), read_v2(), MD_V2, CAT_V2, P_MARK_RX, text_hash()

PAGE_RX <- "^<!-- page (\\d+) -->$"
lines_of <- function(x) str_count(x, "\n") + 1L
doc_file <- function(d) file.path(MD_V2, paste0(d, ".md"))
plain_lines <- function(f) str_remove(readLines(f, warn = FALSE, encoding = "UTF-8"), "\r$")
write_cat <- function(x, name) write_csv(x, file.path(CAT_V2, name), eol = "\n", na = "")

# One correction on one document's lines. Returns the new lines and, for the catalog, the line after
#   which lines were added or taken out (at), how many (dl), and the marker of the passage it lies in.
apply_one <- function(l, page, mode, wrong, right) {
  pages = which(str_detect(l, PAGE_RX))
  a = pages[as.integer(str_match(l[pages], PAGE_RX)[, 2]) == page]
  if (length(a) != 1L) stop("page ", page, " is marked ", length(a), " times", call. = FALSE)
  b = c(pages[pages > a], length(l) + 1L)[1] - 1L          # last line of the page
  if (mode == "append") {
    last = max(which(nzchar(str_trim(l[a:b])))) + a - 1L   # after the page's last line of text
    add = c("", str_split_1(right, "\n"))
    return(list(lines = append(l, add, after = last), at = last, dl = length(add), mark = max(which(str_detect(l[seq_len(last)], P_MARK_RX)))))
  }
  text = paste(l[(a + 1L):b], collapse = "\n")
  hit = stringi::stri_locate_all_fixed(text, wrong)[[1]]
  if (nrow(hit) != 1L || is.na(hit[1, 1])) stop("the text occurs ", sum(!is.na(hit[, 1])), " times on page ", page, call. = FALSE)
  first = a + lines_of(str_sub(text, 1L, hit[1, 1]))       # line of the document where the old text starts
  last = first + lines_of(wrong) - 1L
  new = str_split_1(stringi::stri_replace_first_fixed(text, wrong, right), "\n")
  # text only added after the old text, or only before it, cuts through nothing: the old lines stay whole
  after = str_starts(right, fixed(wrong)); before = !after && str_ends(right, fixed(wrong))
  list(lines = c(l[seq_len(a)], new, l[seq_len(length(l) - b) + b]), at = if (before) first - 1L else last, dl = lines_of(right) - lines_of(wrong),
       mark = max(which(str_detect(l[seq_len(first)], P_MARK_RX))), first = if (after || before) NA else first, from = first, to = last)
}

# The formulas and code blocks of the same passage that lie below the correction move by dl lines.
shift <- function(X, pid, mark, at, dl, first = NA) {
  if (!dl || !nrow(X)) return(X)
  pos = mark + as.integer(X$offset)                         # first line of each, in the document
  end = pos + as.integer(X$lines) - 1L
  mine = X$pid == pid
  if (!is.na(first) && any(mine & pos <= at & end >= first))
    stop("a correction that changes the number of lines cuts through a formula or code block of ", pid, call. = FALSE)
  X$offset[mine & pos > at] = as.character(as.integer(X$offset[mine & pos > at]) + dl)
  X
}

held_main <- function() {
  H = v2_csv("held_corrections.csv") |> mutate(page = as.integer(page))
  done = v2_csv("changes_applied.csv")
  if ("held" %in% names(done)) stop("The held corrections are already in catalog_v2/changes_applied.csv.", call. = FALSE)
  read_v2()                                                 # every hash holds before anything is touched
  todo = H |> filter(decision == "yes")
  state = list(lines = map(set_names(unique(todo$doc)), function(d) plain_lines(doc_file(d))), F = v2_csv("formulas.csv"), K = v2_csv("code.csv"))
  state = reduce(seq_len(nrow(todo)), function(s, i) {
    r = todo[i, ]
    l = s$lines[[r$doc]]
    x = tryCatch(apply_one(l, r$page, r$mode, r$wrong_text, r$right_text), error = function(e) stop("Correction ", r$n, " (", r$doc, "): ", conditionMessage(e), call. = FALSE))
    pid = str_match(l[x$mark], P_MARK_RX)[, 2]
    s$F = shift(s$F, pid, x$mark, x$at, x$dl, x$first %||% NA); s$K = shift(s$K, pid, x$mark, x$at, x$dl, x$first %||% NA)
    # a formula or code block that holds a corrected line gets a new hash
    inside = function(X, id) if (is.null(x$from)) character() else X[[id]][X$pid == pid & x$mark + as.integer(X$offset) <= x$to & x$mark + as.integer(X$offset) + as.integer(X$lines) - 1L >= x$from]
    s$touched = c(s$touched, inside(s$F, "fid"), inside(s$K, "cid"))
    s$lines[[r$doc]] = x$lines
    s
  }, .init = state)

  # the header's and the provenance table's account of the check
  made = bind_rows(done |> filter(status == "applied") |> count(doc), todo |> count(doc)) |> summarise(n = sum(n), .by = doc)
  pv = v2_csv("provenance.csv")
  touched = unique(H$doc)
  new_checked = function(d, old) {
    base = str_remove(old, ";.*$")
    k = coalesce(made$n[match(d, made$doc)], 0L)
    paste0(base, if (k) sprintf("; %d corrections made", k) else "")
  }
  pv$checked[pv$doc %in% touched] = map2_chr(pv$doc[pv$doc %in% touched], pv$checked[pv$doc %in% touched], new_checked)
  set_checked = function(l, d) { i = which(str_detect(l, "^checked: "))[1]; l[i] = sprintf('checked: "%s"', pv$checked[pv$doc == d]); l }
  out = map(set_names(touched), function(d) set_checked(state$lines[[d]] %||% plain_lines(doc_file(d)), d))

  iwalk(out, function(l, d) writeLines(enc2utf8(l), doc_file(d), useBytes = TRUE))
  write_cat(state$F, "formulas.csv"); write_cat(state$K, "code.csv"); write_cat(pv, "provenance.csv")
  v = read_v2(rehash = TRUE)                                 # formulas and code must still be where the catalog says
  moved = setdiff(c(state$F$fid[v$hashes$formulas != state$F$hash | is.na(v$hashes$formulas)], state$K$cid[v$hashes$code != state$K$hash | is.na(v$hashes$code)]), state$touched)
  write_cat(state$F |> mutate(hash = v$hashes$formulas), "formulas.csv"); write_cat(state$K |> mutate(hash = v$hashes$code), "code.csv")
  if (length(state$touched)) message("Formulas or code blocks that hold a corrected line: ", toString(unique(state$touched)))
  if (length(moved)) stop("After the corrections these are not where the catalog says (restore markdown_v2/ and catalog_v2/ with git): ", toString(moved), call. = FALSE)
  P = v2_csv("passages.csv")
  message(sprintf("Corrections made: %d in %d documents; %d passages have a new hash; %d not made, each with its reason.",
                  nrow(todo), n_distinct(todo$doc), sum(P$hash != v$hashes$passages), sum(H$decision != "yes")))
  write_cat(P |> mutate(hash = v$hashes$passages), "passages.csv")
  write_cat(bind_rows(done |> mutate(held = "", figure_text = ""),
                      H |> transmute(doc, key, severity, kind, status = if_else(decision == "yes", "applied", paste0("not applied: ", reason)),
                                     wrong_text, right_text, note, held = "yes", figure_text)), "changes_applied.csv")
  rc = v2_csv("receipt.csv")
  n_made = made$n[match(rc$doc, made$doc)]
  rc = rc |> mutate(lines_after = if_else(doc %in% names(out), as.character(map_int(file, function(f) length(plain_lines(f)))), lines_after),
                    corrections = if_else(nzchar(doc), as.character(coalesce(n_made, 0L)), corrections))
  files = union(rc$file, file.path(CAT_V2, "held_corrections.csv") |> str_replace_all("\\\\", "/"))
  rc = bind_rows(rc, tibble(file = setdiff(files, rc$file), doc = "", source_file = "", source_sha256 = "", lines_before = "", lines_after = "", corrections = ""))
  write_cat(rc |> mutate(sha256 = map_chr(file, function(f) if (basename(f) == "receipt.csv") sha256 else digest::digest(f, algo = "sha256", file = TRUE))), "receipt.csv")
}

if (sys.nframe() == 0L) held_main()
