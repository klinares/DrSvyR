# Run from inside store/, after build/markdown_v2.R:  Rscript --no-init-file tests/test_markdown_v2.R
# markdown_v2/ and catalog_v2/ against markdown/ and catalog/, which must be as they were. No model.
# Prints counts and ids, never passage text.

suppressPackageStartupMessages({ library(tidyverse) })
stopifnot("run from inside store/" = basename(getwd()) == "store")
source("build/library_store.R")
ok <- function(...) message("ok  ", ...)
check <- function(cond, ...) if (!isTRUE(cond)) stop("FAILED: ", ..., call. = FALSE) else ok(...)
csv <- function(dir, f) read_csv(file.path(dir, f), col_types = cols(.default = col_character()), na = character(), trim_ws = FALSE, progress = FALSE)
sha <- function(p) map_chr(p, function(x) digest::digest(x, algo = "sha256", file = TRUE))
plain <- function(p) str_remove(readLines(p, warn = FALSE, encoding = "UTF-8"), "\r$")

rc <- csv("catalog_v2", "receipt.csv"); docs <- rc |> filter(nzchar(doc))
pv <- csv("catalog_v2", "provenance.csv"); pc <- csv("catalog_v2", "passages.csv"); fc <- csv("catalog_v2", "formulas.csv"); kc <- csv("catalog_v2", "code.csv")
chg <- csv("catalog_v2", "changes_applied.csv"); furr <- csv("catalog_v2", "furniture_removed.csv"); man <- read_cat("manifest.csv")

check(nrow(docs) == 473L && identical(sha(rc$file[rc$file != "catalog_v2/receipt.csv"]), rc$sha256[rc$file != "catalog_v2/receipt.csv"]), "the receipt's checksum holds for each of ", nrow(rc) - 1L, " files")
check(identical(sha(docs$source_file), docs$source_sha256) && setequal(docs$source_file, man$markdown), "every source document in markdown/ has the checksum taken when it was read")
gs <- system("git status --porcelain -- markdown catalog", intern = TRUE)
check(!length(gs), "git sees no change in markdown/ or catalog/")

new <- map(set_names(docs$file, docs$doc), plain)
heads <- map(new, function(l) l[seq_len(which(l == "---")[2])])
check(all(map_lgl(heads, function(h) identical(str_extract(h[-c(1, length(h))], "^[a-z_]+"), c("id", "title", "doc_type", "checked")))), "each header holds id, title, doc_type and checked only")
check(!any(str_detect(unlist(heads), SCHOOL_RX)), "no header names a course or a school")
check(all(str_detect(names(new), "^D\\d{3}$")) && identical(unname(map_chr(heads, function(h) str_match(h[2], '^id: "(.*)"$')[, 2])), names(new)), "each file is named by its short id and says so")

# passages by marker, hashed as the build reads them
back <- imap(docs$file |> set_names(docs$doc), function(f, d) marked_passages(read_md(f))) |> list_rbind()
check(nrow(back) == nrow(pc) && setequal(back$pid, pc$pid) && !anyDuplicated(back$pid), "every passage of the catalog has one marker, and every marker a passage (", nrow(pc), ")")
check(identical(unname(text_hash(back$text[match(pc$pid, back$pid)])), pc$hash), "the text under each marker has the hash passages.csv records")

# the documents are the old ones, apart from header, markers, furniture and the corrections
old <- map(set_names(man$markdown, pv$doc[match(man$id, pv$legacy_id)]), plain)
# The corrections of the second stage (build/apply_held.R) may add lines. Each is taken out again here,
#   so that what is left can be compared line for line with the old document.
if (!"held" %in% names(chg)) chg$held <- ""
late <- chg |> filter(held == "yes", status == "applied", str_count(wrong_text, "\n") != str_count(right_text, "\n") | !nzchar(wrong_text))   # those that change the number of lines
FIG_LABEL <- "*[Figure description, written by a model, not text from the page: "
unlabel <- function(l) { i = str_detect(l, "^\\s*(>\\s*)?\\*\\[Figure") & str_detect(l, fixed(FIG_LABEL)); l[i] = str_replace(l[i], fixed(FIG_LABEL), "*[Figure: "); l }
undo <- function(l, d) {
  l = unlabel(l)   # the third stage (build/fence_figures.R) labels figure descriptions; the old text has "*[Figure: "
  x = late[late$doc == d, ]
  if (!nrow(x)) return(l)
  text = reduce(rev(seq_len(nrow(x))), function(t, i) {
    old = if (nzchar(x$wrong_text[i])) x$wrong_text[i] else ""
    now = if (nzchar(x$wrong_text[i])) x$right_text[i] else paste0("\n\n", x$right_text[i])   # appended after a blank line
    if (stringi::stri_count_fixed(t, now) != 1L) stop("FAILED: a second-stage correction is not in ", d, " exactly once", call. = FALSE)
    stringi::stri_replace_first_fixed(t, now, old)
  }, .init = paste(l, collapse = "\n"))
  str_split_1(text, "\n")
}
ok(nrow(late), " second-stage corrections that add or remove lines are each in their document exactly once (", sum(chg$held == "yes" & chg$status != "applied"), " more were decided against, each with a reason)")
body_new <- imap(new, function(l, d) { b = undo(l, d); b = b[-seq_len(which(b == "---")[2])]; b[!str_detect(b, P_MARK_RX)] })
body_old <- imap(old, function(l, d) { rm = as.integer(furr$old_line[furr$doc == d]); l[setdiff(seq_along(l)[-seq_len(which(l == "---")[2])], rm)] })
same_len <- map2_lgl(body_new[names(body_old)], body_old, function(a, b) length(a) == length(b))
check(all(same_len), "without header, markers and the furniture on record, every document has as many lines as before")
ndiff <- map2_int(body_new[names(body_old)], body_old, function(a, b) sum(a != b))
touched <- chg |> filter(status == "applied") |> anti_join(late, by = c("doc", "key", "wrong_text")) |> mutate(n = str_count(wrong_text, "\n") + 1L) |> summarise(n = sum(n), .by = doc)
check(all(ndiff[!names(ndiff) %in% touched$doc] == 0L), sum(!names(ndiff) %in% touched$doc), " documents with no correction are line for line what they were")
check(all(ndiff[touched$doc] <= touched$n) && all(ndiff[touched$doc] >= 1L), nrow(touched), " corrected documents differ in ", sum(ndiff), " lines, never more than their corrections cover")
txt <- map_chr(new, function(l) paste(unlabel(l), collapse = "\n"))
there <- map2_lgl(chg$doc, chg$right_text, function(d, r) !nzchar(r) || str_detect(txt[[d]], fixed(r)))
there <- there | chg$status != "applied"
check(all(there) && all(chg$status == "applied" | (chg$held == "yes" & str_detect(chg$status, "^not applied: .{10,}"))), "each of the ", sum(chg$status == "applied"), " corrections made is in its document")
check(identical(furr$text, map2_chr(furr$doc, as.integer(furr$old_line), function(d, n) old[[d]][n])), nrow(furr), " furniture lines left out are on record with their text")

# formulas and code where the catalog says, with their hashes, and the same lines as before
K <- read_cat("code.csv") |> mutate(across(c(line_from, line_to), as.integer)); Fm <- read_cat("formulas.csv") |> mutate(across(c(line_from, line_to), as.integer))
mark_at <- imap(new, function(l, d) { at = which(str_detect(l, P_MARK_RX)); set_names(at, str_match(l[at], P_MARK_RX)[, 2]) })
cut <- function(X) pmap_chr(list(X$doc, X$pid, as.integer(X$offset), as.integer(X$lines)), function(d, p, o, n) {
  a = (if (nzchar(p)) mark_at[[d]][[p]] else 0L) + o
  paste(new[[d]][a:(a + n - 1L)], collapse = "\n")
})
kt <- cut(kc); ft <- cut(fc)
check(identical(unname(text_hash(kt)), kc$hash) && identical(unname(text_hash(ft)), fc$hash), "the lines at each formula's and code block's place have the recorded hash (", nrow(fc), " and ", nrow(kc), ")")
legacy <- set_names(pv$legacy_id, pv$doc)
old_of <- function(X, id, letter, w) { key = part_id(pv$doc[match(X$doc_id, pv$legacy_id)], X[[id]], letter, w); set_names(pmap_chr(list(X$doc_id, X$line_from, X$line_to), function(d, a, b) { dd = pv$doc[match(d, pv$legacy_id)]; rm = as.integer(furr$old_line[furr$doc == dd]); paste(old[[dd]][setdiff(a:b, rm)], collapse = "\n") }), key) }
ko <- old_of(K, "code_id", "c", 3L); fo <- old_of(Fm, "formula_id", "f", 3L)
kd <- sum(kt != ko[kc$cid]); fd <- sum(ft != fo[fc$fid])   # no figure description lies inside a formula or code block
check(kd + fd <= sum(touched$n) + nrow(late), "formulas and code blocks hold the lines they held, but for ", fd, " formulas and ", kd, " code blocks that a correction touched")
nf <- sum(str_detect(str_extract(kt, "^[^\n]*"), FENCE_RX))
check(nf >= 0.95 * nrow(kc), nf, " of ", nrow(kc), " code blocks start at their fence, as in the catalog")

check(setequal(pv$doc, docs$doc) && !any(c("course", "original", "legacy_id") %in% c(names(pc), names(fc), names(kc))), "where a document came from is in provenance.csv only")
fig <- csv("catalog_v2", "figure_descriptions.csv")
n_fig <- sum(map_int(new, function(l) sum(str_detect(l, fixed(FIG_LABEL)))))
check(n_fig == sum(as.integer(fig$descriptions)) && n_fig > 300L && !any(map_lgl(new, function(l) any(str_detect(l, fixed("[Figure:"))))) && all(fig$pid %in% pc$pid),
      n_fig, " figure descriptions are labelled as written by a model, none is left unlabelled, and each is on record with its passage")
message("All checks passed.")
