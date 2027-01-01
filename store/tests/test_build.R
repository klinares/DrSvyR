# Run from inside store/, after build/make.R:  Rscript --no-init-file tests/test_build.R
# The build from markdown/ and catalog/: it does not depend on line numbers, it stops on a changed
#   text, and its export holds the catalog's passages under short ids. No model. Prints counts and ids, never text.

suppressPackageStartupMessages({ library(tidyverse) })
stopifnot("run from inside store/" = basename(getwd()) == "store")
source("build/build_store.R")   # definitions only when sourced
walk(c("R/memory.R", "R/embed.R", "tests/score.R"), source)
MODEL_PROFILE <- "test"; RETRIEVAL_MODE <- "keyword"; RERANK <- FALSE
ok <- function(...) message("ok  ", ...)
check <- function(cond, ...) if (!isTRUE(cond)) stop("FAILED: ", ..., call. = FALSE) else ok(...)
why <- function(expr) tryCatch({ expr; "" }, error = function(e) conditionMessage(e))

# ---- line numbers do not matter; a changed text stops the build ------------------------------------------------
tmp <- tempfile("build_"); dir.create(tmp)
file.copy(c(MD_SRC, CAT_SRC), tmp, recursive = TRUE)
real <- c(MD_SRC, CAT_SRC)
MD_SRC <- file.path(tmp, "markdown"); CAT_SRC <- file.path(tmp, "catalog")
kc <- src_csv("code.csv"); pc <- src_csv("passages.csv")
doc <- setdiff(pc$doc, kc$doc[!nzchar(kc$pid)])[40]
f <- file.path(MD_SRC, paste0(doc, ".md"))
orig <- readLines(f, warn = FALSE, encoding = "UTF-8")
put <- function(l) writeLines(enc2utf8(l), f, useBytes = TRUE)
h <- which(orig == "---")[2]
at <- which(str_detect(orig, P_MARK_RX))
check(why(read_sources()) == "", "the copy reads clean: every hash holds")
put(append(orig, c("", "", ""), after = h))
check(why(read_sources()) == "", "three lines added at the top of ", doc, " move every line number, and it still reads clean")
put(append(orig, c("", ""), after = at[3] - 1L))
check(why(read_sources()) == "", "blank lines added between two passages change nothing")
body <- which(seq_along(orig) > at[2] & seq_along(orig) < at[3] & str_detect(orig, "[A-Za-z]{4,}") & !str_detect(orig, P_MARK_RX))[1]
changed <- orig; changed[body] <- paste0(changed[body], " Zorblatt")
put(changed)
pid2 <- str_match(orig[at[2]], P_MARK_RX)[, 2]
msg <- why(read_sources())
check(str_detect(msg, "no longer match the catalog's hash") && str_detect(msg, fixed(pid2)) && str_detect(msg, "Nothing was built"), "one word added to ", pid2, " stops the build and names it")
put(orig[-at[2]])
check(str_detect(why(read_sources()), "have no marker"), "a marker taken out stops the build")
put(append(orig, orig[at[2]], after = at[4]))
check(str_detect(why(read_sources()), "twice"), "a marker written twice stops the build")
put(changed)
rehash_sources()
check(why(read_sources()) == "" && length(list.files(CAT_SRC, "_before_")) >= 1L, "after rehash the edit is accepted, and the catalog file as it was is kept beside the new one")
MD_SRC <- real[1]; CAT_SRC <- real[2]
unlink(tmp, recursive = TRUE)

# ---- the export ---------------------------------------------------------------------------------------------
# The comparison with the first store (the same passages kept and set aside, texts apart from corrections,
#   the gold questions within 0.03) was run while that store was there; tests/score_against_first_store.csv keeps its
#   figures. tests/test_full.R now holds the search to the first store's recorded scores.
new <- memory_store(file.path(OUT_DIR, "full"))
P <- src_csv("passages.csv")
check(setequal(c(new$t$passages$passage_id, new$t$passage_aliases$alias_id), P$pid[P$pid %in% c(new$t$passages$passage_id, new$t$passage_aliases$alias_id)]) &&
        all(new$t$passages$passage_id %in% P$pid) && all(new$t$passage_aliases$alias_id %in% P$pid),
      "every kept passage (", nrow(new$t$passages), ") and every one set aside as a duplicate (", nrow(new$t$passage_aliases), ") is a passage of the catalog")
FIG_LABEL <- "*[Figure description, written by a model, not text from the page: "
labelled <- sum(str_detect(new$t$passages$text, fixed(FIG_LABEL)))
check(labelled > 300L, labelled, " passages hold a labelled figure description")
check(nrow(new$t$formulas) == 4228L && nrow(new$t$code) == 5113L && sum(new$t$code$usable) >= 4200L &&
        nrow(new$t$formulas) <= nrow(src_csv("formulas.csv")) && nrow(new$t$code) <= nrow(src_csv("code.csv")),
      "formulas ", nrow(new$t$formulas), ", code blocks ", nrow(new$t$code), " (usable ", sum(new$t$code$usable), "), as when the first store was compared, none beyond the catalog")
check(all(new$t$docs$source == "library") && all(new$t$docs$course == "") && !any(str_detect(c(new$t$docs$title, new$t$docs$id, new$t$passages$passage_id), SCHOOL_RX)),
      "no id, title, source or course in the export names a course or a school")
sec <- readRDS(file.path(OUT_DIR, "full", "sections.rds"))
check(all(str_detect(sec$section_id, "^D\\d{3}\\.s\\d{4}$")), nrow(sec), " sections, named like D017.s0004")
check(!any(str_detect(new$t$docs$title, "SURV/")), "no title holds the leftover of a course code")

# ---- the receipt --------------------------------------------------------------------------------------------
# catalog/receipt.csv holds each file's sha256 with LF line endings, which is how git keeps them, so
#   it is the same on a machine that checks the files out with CRLF.
lf_sha <- function(f) {
  b = readBin(f, "raw", file.size(f))
  cr = b == as.raw(13L) & c(b[-1L], as.raw(0L)) == as.raw(10L)
  digest::digest(b[!cr], algo = "sha256", serialize = FALSE)
}
R <- read_csv(file.path(real[2], "receipt.csv"), col_types = cols(.default = col_character()))
R_at <- file.path(dirname(real[1]), R$file)
check(nrow(R) == 483L && all(file.exists(R_at)) && identical(unname(map_chr(R_at, lf_sha)), R$sha256),
      "the receipt's ", nrow(R), " files are there and each has the checksum it records")
message("All checks passed.")
