# fence_figures.R: the third stage of markdown_v2. A figure description is a line a model wrote about a
#   picture; it is not text of the page. Each one, a whole line of the form *[Figure: ...]*, is relabelled
#   in place so that a reader, a person or a model, can tell:
#     *[Figure description, written by a model, not text from the page: ...]*
# Run from inside store/, once, after build/apply_held.R:  Rscript --no-init-file build/fence_figures.R
# No line is added or removed, so no place in the catalog moves. Changes the documents concerned in
#   markdown_v2/, and in catalog_v2/: passages.csv (hashes), figure_descriptions.csv (new: which passage
#   holds how many), receipt.csv. No model, no key. Stops if a formula or code block would change.

suppressPackageStartupMessages({ library(tidyverse) })
stopifnot("run from inside store/" = basename(getwd()) == "store")
source("build/build_v2.R")   # definitions only: v2_csv(), read_v2(), MD_V2, CAT_V2, P_MARK_RX

FIG_OLD_RX <- "^(\\s*(?:>\\s*)?)\\*\\[Figure: (.*)\\]\\*\\s*$"
FIG_LABEL <- "Figure description, written by a model, not text from the page: "
FIG_NEW_RX <- paste0("^\\s*(?:>\\s*)?\\*\\[", FIG_LABEL)

fence_main <- function() {
  read_v2()                                                  # every hash holds before anything is touched
  files = list.files(MD_V2, "[.]md$", full.names = TRUE)
  docs = map(set_names(files, str_remove(basename(files), "[.]md$")), function(f) str_remove(readLines(f, warn = FALSE, encoding = "UTF-8"), "\r$"))
  if (any(map_lgl(docs, function(l) any(str_detect(l, FIG_NEW_RX))))) stop("Figure descriptions are already labelled.", call. = FALSE)
  stray = sum(map_int(docs, function(l) sum(str_detect(l, fixed("[Figure:")) & !str_detect(l, FIG_OLD_RX))))
  if (stray) stop(stray, " line(s) hold [Figure: but are not a whole-line description.", call. = FALSE)
  found = imap(docs, function(l, d) {
    at = which(str_detect(l, FIG_OLD_RX))
    marks = which(str_detect(l, P_MARK_RX))
    tibble(doc = d, line = at, pid = map_chr(at, function(i) { m = marks[marks < i]; if (length(m)) str_match(l[max(m)], P_MARK_RX)[, 2] else "" }))
  }) |> list_rbind()
  changed = unique(found$doc)
  walk(changed, function(d) {
    l = docs[[d]]
    i = found$line[found$doc == d]
    l[i] = str_replace(l[i], FIG_OLD_RX, function(m) { p = str_match(m, FIG_OLD_RX); paste0(p[, 2], "*[", FIG_LABEL, p[, 3], "]*") })
    writeLines(enc2utf8(l), file.path(MD_V2, paste0(d, ".md")), useBytes = TRUE)
  })
  v = read_v2(rehash = TRUE)
  Fm = v2_csv("formulas.csv"); K = v2_csv("code.csv"); P = v2_csv("passages.csv")
  if (!identical(v$hashes$formulas, Fm$hash) || !identical(v$hashes$code, K$hash)) stop("A formula or code block changed: restore markdown_v2/ with git.", call. = FALSE)
  write = function(x, name) write_csv(x, file.path(CAT_V2, name), eol = "\n", na = "")
  message(sprintf("Figure descriptions labelled: %d in %d documents; %d passages have a new hash.", nrow(found), length(changed), sum(P$hash != v$hashes$passages)))
  write(P |> mutate(hash = v$hashes$passages), "passages.csv")
  write(found |> count(doc, pid, name = "descriptions"), "figure_descriptions.csv")
  rc = v2_csv("receipt.csv")
  rc = bind_rows(rc, tibble(file = setdiff(paste0(CAT_V2, "/figure_descriptions.csv"), rc$file), doc = "", source_file = "", source_sha256 = "", lines_before = "", lines_after = "", corrections = ""))
  write(rc |> mutate(sha256 = map2_chr(file, sha256, function(f, old) if (basename(f) == "receipt.csv") old else digest::digest(f, algo = "sha256", file = TRUE))), "receipt.csv")
}

if (sys.nframe() == 0L) fence_main()
