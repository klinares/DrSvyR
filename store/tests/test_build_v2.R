# Run from inside store/, after build/make.R:  Rscript --no-init-file tests/test_build_v2.R
# The build from markdown_v2/ and catalog_v2/: it does not depend on line numbers, it stops on a changed
#   text, and its export holds the catalog's passages under short ids. No model. Prints counts and ids, never text.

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

# ---- the export ---------------------------------------------------------------------------------------------
# The comparison with the first store (the same passages kept and set aside, texts apart from corrections,
#   the gold questions within 0.03) was run while that store was there; tests/score_build_v2.csv keeps its
#   figures. tests/test_full.R now holds the search to the first store's recorded scores.
new <- memory_store(file.path(OUT_V2, "full"))
P <- v2_csv("passages.csv")
check(setequal(c(new$t$passages$passage_id, new$t$passage_aliases$alias_id), P$pid[P$pid %in% c(new$t$passages$passage_id, new$t$passage_aliases$alias_id)]) &&
        all(new$t$passages$passage_id %in% P$pid) && all(new$t$passage_aliases$alias_id %in% P$pid),
      "every kept passage (", nrow(new$t$passages), ") and every one set aside as a duplicate (", nrow(new$t$passage_aliases), ") is a passage of the catalog")
FIG_LABEL <- "*[Figure description, written by a model, not text from the page: "
labelled <- sum(str_detect(new$t$passages$text, fixed(FIG_LABEL)))
check(labelled > 300L, labelled, " passages hold a labelled figure description")
check(nrow(new$t$formulas) == 4228L && nrow(new$t$code) == 5113L && sum(new$t$code$usable) >= 4200L &&
        nrow(new$t$formulas) <= nrow(v2_csv("formulas.csv")) && nrow(new$t$code) <= nrow(v2_csv("code.csv")),
      "formulas ", nrow(new$t$formulas), ", code blocks ", nrow(new$t$code), " (usable ", sum(new$t$code$usable), "), as when the first store was compared, none beyond the catalog")
check(all(new$t$docs$source == "library") && all(new$t$docs$course == "") && !any(str_detect(c(new$t$docs$title, new$t$docs$id, new$t$passages$passage_id), SCHOOL_RX)),
      "no id, title, source or course in the export names a course or a school")
sec <- readRDS(file.path(OUT_V2, "full", "sections.rds"))
check(all(str_detect(sec$section_id, "^D\\d{3}\\.s\\d{4}$")), nrow(sec), " sections, named like D017.s0004")
message("All checks passed.")
