# Run from inside store/, after build/build_v2.R:  Rscript --no-init-file tests/test_build_v2.R
# The build from markdown_v2/ and catalog_v2/: it does not depend on line numbers, it stops on a changed
#   text, and its export searches as the current one does. No model. Prints counts and ids, never text.

suppressPackageStartupMessages({ library(tidyverse) })
stopifnot("run from inside store/" = basename(getwd()) == "store")
source("build/build_v2.R")   # definitions only when sourced
walk(c("R/memory.R", "R/embed.R", "tests/score.R"), source)
MODEL_PROFILE <- "test"; RETRIEVAL_MODE <- "keyword"; RERANK <- FALSE
ok <- function(...) message("ok  ", ...)
check <- function(cond, ...) if (!isTRUE(cond)) stop("FAILED: ", ..., call. = FALSE) else ok(...)
why <- function(expr) tryCatch({ expr; "" }, error = function(e) conditionMessage(e))

# ---- line numbers do not matter; a changed text stops the build ------------------------------------------------
tmp <- tempfile("v2_"); dir.create(tmp)
file.copy(c(MD_V2, CAT_V2), tmp, recursive = TRUE)
real <- c(MD_V2, CAT_V2)
MD_V2 <- file.path(tmp, "markdown_v2"); CAT_V2 <- file.path(tmp, "catalog_v2")
kc <- v2_csv("code.csv"); pc <- v2_csv("passages.csv")
doc <- setdiff(pc$doc, kc$doc[!nzchar(kc$pid)])[40]
f <- file.path(MD_V2, paste0(doc, ".md"))
orig <- readLines(f, warn = FALSE, encoding = "UTF-8")
put <- function(l) writeLines(enc2utf8(l), f, useBytes = TRUE)
h <- which(orig == "---")[2]
at <- which(str_detect(orig, P_MARK_RX))
check(why(read_v2()) == "", "the copy reads clean: every hash holds")
put(append(orig, c("", "", ""), after = h))
check(why(read_v2()) == "", "three lines added at the top of ", doc, " move every line number, and it still reads clean")
put(append(orig, c("", ""), after = at[3] - 1L))
check(why(read_v2()) == "", "blank lines added between two passages change nothing")
body <- which(seq_along(orig) > at[2] & seq_along(orig) < at[3] & str_detect(orig, "[A-Za-z]{4,}") & !str_detect(orig, P_MARK_RX))[1]
changed <- orig; changed[body] <- paste0(changed[body], " Zorblatt")
put(changed)
pid2 <- str_match(orig[at[2]], P_MARK_RX)[, 2]
msg <- why(read_v2())
check(str_detect(msg, "no longer match the catalog's hash") && str_detect(msg, fixed(pid2)) && str_detect(msg, "Nothing was built"), "one word added to ", pid2, " stops the build and names it")
put(orig[-at[2]])
check(str_detect(why(read_v2()), "have no marker"), "a marker taken out stops the build")
put(append(orig, orig[at[2]], after = at[4]))
check(str_detect(why(read_v2()), "twice"), "a marker written twice stops the build")
put(changed)
rehash_v2()
check(why(read_v2()) == "" && length(list.files(CAT_V2, "_before_")) >= 1L, "after rehash the edit is accepted, and the catalog file as it was is kept beside the new one")
MD_V2 <- real[1]; CAT_V2 <- real[2]
unlink(tmp, recursive = TRUE)

# ---- the export against the current one ----------------------------------------------------------------------
new <- memory_store(file.path(OUT_V2, "full")); cur <- memory_store("export/full")
pv <- v2_csv("provenance.csv")
short <- function(legacy) sprintf("%s.p%s", pv$doc[match(str_remove(legacy, "#[^#]*$"), pv$legacy_id)], str_extract(legacy, "\\d+$"))
check(setequal(short(cur$t$passages$passage_id), new$t$passages$passage_id) && nrow(new$t$passage_aliases) == nrow(cur$t$passage_aliases),
      "the same passages are kept and the same are set aside as duplicates (", nrow(new$t$passages), " and ", nrow(new$t$passage_aliases), ")")
j <- match(short(cur$t$passages$passage_id), new$t$passages$passage_id)
differ <- sum(cur$t$passages$text != new$t$passages$text[j])
check(differ <= 300L, differ, " passages have another text than in the current export (corrections, and setup chunks no longer dropped as furniture)")
check(nrow(new$t$formulas) == nrow(cur$t$formulas) && nrow(new$t$code) == nrow(cur$t$code) && sum(new$t$code$usable) >= sum(cur$t$code$usable) - 5L,
      "formulas ", nrow(new$t$formulas), ", code blocks ", nrow(new$t$code), " (usable ", sum(new$t$code$usable), " against ", sum(cur$t$code$usable), ")")
check(all(new$t$docs$source == "library") && all(new$t$docs$course == "") && !any(str_detect(c(new$t$docs$title, new$t$docs$id, new$t$passages$passage_id), SCHOOL_RX)),
      "no id, title, source or course in the export names a course or a school")
sec <- readRDS(file.path(OUT_V2, "full", "sections.rds"))
check(all(str_detect(sec$section_id, "^D\\d{3}\\.s\\d{4}$")), nrow(sec), " sections, named like D017.s0004")

# ---- the search: the gold questions, as tests/baseline.R scores them --------------------------------------------
g <- gold_questions("tests/gold.csv", cur$t$docs$id)
of_cur <- docs_of(cur)
x <- bind_rows(tibble(passage_id = new$t$passages$passage_id, doc_id = new$t$passages$doc_id),
               tibble(passage_id = new$t$passage_aliases$passage_id, doc_id = str_sub(new$t$passage_aliases$alias_id, 1L, 4L))) |> distinct()
of_new <- split(x$doc_id, x$passage_id)
run <- function(store, of, doc_of, search = search_library) metrics(g |> mutate(rank = map2_int(question, doc_id, function(q, d)
  first_rank(search(store, q, k = DEPTH, mode = "keyword", rerank = FALSE, key = "", profile = "test")$passages$passage_id, doc_of(d), of))))
# search_library() finds a passage's document by cutting the id at "#". Short ids have none, so its limit of
#   two passages per document does nothing on them. The same function with the cut made at "#" or ".":
src <- paste(readLines("R/retrieve.R", warn = FALSE), collapse = "\n")
old_cut <- 'str_remove(P$id, "#[^#]*$")'
check(str_count(src, fixed(old_cut)) == 1L, "R/retrieve.R cuts the document out of a passage id in one place")
env <- new.env(parent = globalenv())
eval(parse(text = str_replace(src, fixed(old_cut), 'str_remove(P$id, "[#.][^#.]*$")')), envir = env)
out <- bind_rows(run(cur, of_cur, identity) |> mutate(search = "current export", .before = 1),
                 run(new, of_new, function(d) pv$doc[match(d, pv$legacy_id)]) |> mutate(search = "export_v2, R/retrieve.R as it is", .before = 1),
                 run(new, of_new, function(d) pv$doc[match(d, pv$legacy_id)], env$search_library) |> mutate(search = "export_v2, id cut at # or .", .before = 1))
write_csv(out, "tests/score_build_v2.csv", eol = "\n")
print(as.data.frame(mutate(out, across(c(hit1, hit5, hit10, mrr), function(v) round(v, 3)))), row.names = FALSE)
check(all(abs(unlist(out[3, c("hit1", "hit5", "hit10")]) - unlist(out[1, c("hit1", "hit5", "hit10")])) <= 0.03),
      "with the id cut right, export_v2 scores within 0.03 of the current export on hit@1, hit@5 and hit@10")
message("All checks passed.")
