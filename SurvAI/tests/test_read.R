# test_read.R: the store reader, the document reader and the fixtures. Run from inside SurvAI/:
#   Rscript --no-init-file tests/test_read.R
# No model and no network.

source("tests/load.R")

defined <- unlist(map(list.files("R", "[.]R$", full.names = TRUE), function(f) {
  map_chr(keep(as.list(parse(f, keep.source = FALSE)), function(e) {
    is.call(e) && deparse(e[[1]])[1] %in% c("<-", "=") && is.symbol(e[[2]])
  }), function(e) as.character(e[[2]]))
}))
ok("no name is defined twice in R/", !anyDuplicated(defined))

# ---- the store ------------------------------------------------------------------------------------

export <- "../store/export_v2/base"   # the base export: the store before themes, sections and doc_type are added
Sys.unsetenv("EST_STORE_DIR")
ok("store_dir() is data/store", store_dir() == "data/store")
Sys.setenv(EST_STORE_DIR = "somewhere/else")
ok("store_dir() takes EST_STORE_DIR first", store_dir() == "somewhere/else")
Sys.unsetenv("EST_STORE_DIR")

store <- store_open(export)
ok("store_open() reads a folder once per process", identical(store, store_open(export)) &&
     length(ls(STORE_CACHE)) == 1)

log_dir <- file.path(tempdir(), "est_read_log")
unlink(log_dir, recursive = TRUE)
facts <- list(weights = "yes", strata = "yes", cluster = "yes", replicates = "no",
              fpc = "unknown", mode = "face_to_face", sample_type = "probability")
question <- "how do I estimate the variance with strata and clusters"
first <- store_search(store, question, facts, log_dir = log_dir)
ok("6 passages come back", nrow(first) == 6)
ok("with the columns of the interface", identical(names(first), c(
  "passage_id", "title", "heading_path", "pages", "score", "support", "show_text", "text")))
ok("their ids exist in the store", all(first$passage_id %in% store$t$passages$passage_id))
ok("they have text and scores in order", all(nzchar(first$text)) && !is.unsorted(rev(first$score)))
ok("support is a share between 0 and 1", all(first$support > 0 & first$support <= 1))
second <- store_search(store, question, facts, log_dir = log_dir)
ok("the same question gives the same ids", identical(first$passage_id, second$passage_id))

books <- store_search(store, "tidysurvey srvyr as_survey_design with replicate weights in R",
                      list(replicates = "yes"), log_dir = log_dir)
# the base export has short ids and no doc_type: nothing can tell a book, so no text is shown
is_book <- function(id) rep(TRUE, length(id))
short <- list(t = list(passages = tibble(passage_id = c("D001.p0001", "D002.p0001"), doc_id = c("D001", "D002")),
                       passage_aliases = tibble(passage_id = character(), alias_id = character()),
                       docs = tibble(id = c("D001", "D002"))))
ok("a library with short ids and no doc_type cannot tell a book: every passage is treated as one",
   identical(store_is_book(short, short$t$passages$passage_id), c(TRUE, TRUE)))
short$t$docs$doc_type <- c("lecture", "textbook")
ok("with doc_type the same library hides the textbook only",
   identical(store_is_book(short, short$t$passages$passage_id), c(FALSE, TRUE)))
rows <- bind_rows(first, books)
ok("the second search finds passages", nrow(books) > 0)
ok("with no doc_type every row has show_text FALSE",
   identical(rows$show_text, !is_book(rows$passage_id)))

ok("a question no passage answers has low support",
   store_support(store, "zzqx vvkj wwpt") == 0)
ok("and returns an empty table with the same columns",
   identical(names(store_search(store, "zzqx vvkj wwpt")), names(first)) &&
     nrow(store_search(store, "zzqx vvkj wwpt")) == 0)
ok_error("an unknown design fact is refused", store_search(store, question, list(strata = "maybe")),
         "fixed list")
ok_error("a blank question is refused", store_search(store, "  "), "one question")

invisible(store_search(store, "variance for case 1234567 in strata", log_dir = log_dir))
lines <- readLines(file.path(log_dir, "retrieval.jsonl"), encoding = "UTF-8")
entries <- map(lines, function(l) jsonlite::fromJSON(l, simplifyVector = TRUE))
ok("the log has one line per search and each parses", length(entries) == 4)
ok("a line holds ids, scores, facts, question and store version",
   identical(entries[[1]]$ids, first$passage_id) &&
     isTRUE(all.equal(entries[[1]]$scores, first$score, tolerance = 1e-6)) &&
     identical(entries[[1]]$facts$strata, "yes") && entries[[1]]$question == question &&
     entries[[1]]$store_version == store_version(store))
ok("a long number in a question is removed from the log",
   !any(grepl("1234567", lines)) && grepl("[removed]", entries[[4]]$question, fixed = TRUE))

words <- function(x) str_extract_all(tolower(paste(x, collapse = " ")), "[[:alnum:]]+")[[1]]
runs <- function(x, n = 8) {
  w <- words(x)
  if (length(w) < n) return(character())
  map_chr(seq_len(length(w) - n + 1), function(i) paste(w[i:(i + n - 1)], collapse = " "))
}
log_text <- paste(words(lines), collapse = " ")
passage_runs <- unique(unlist(map(rows$text, runs)))
ok("the log holds no run of 8 words of passage text",
   length(passage_runs) > 100 && !any(str_detect(log_text, fixed(passage_runs))))

ok("the export's version is its own", str_detect(store_version(store), "^[0-9a-f]{32}$"))
bare <- store
bare$meta$version <- NULL
ok("an export with no version is named by its export date",
   store_version(bare) == paste("unversioned export of", format(bare$meta$exported, "%Y-%m-%d")))

# A later export: a version, one more table, more columns in docs.
later <- file.path(tempdir(), "est_later_export")
unlink(later, recursive = TRUE)
dir.create(later)
invisible(file.copy(list.files(export, full.names = TRUE), later))
meta <- readRDS(file.path(later, "meta.rds"))
meta$version <- "test-version-2"
saveRDS(meta, file.path(later, "meta.rds"))
saveRDS(tibble(section_id = "x#s0001"), file.path(later, "sections.rds"))
docs <- readRDS(file.path(later, "docs.rds"))
marked <- sub("[#.][^#.]*$", "", first$passage_id[1])
docs$doc_type <- ifelse(docs$id == marked, "textbook", "lecture")
docs$added_column <- seq_len(nrow(docs))
saveRDS(docs, file.path(later, "docs.rds"))
newer <- store_open(later)
ok("a later export with an extra table and docs columns loads",
   store_version(newer) == "test-version-2")
again <- store_search(newer, question, facts)
ok("and gives the same passages", identical(again$passage_id, first$passage_id))
ok("its doc_type column hides the book's text and shows the rest",
   !any(again$show_text[sub("[#.][^#.]*$", "", again$passage_id) == marked]) &&
     all(again$show_text[sub("[#.][^#.]*$", "", again$passage_id) != marked]))
rm(newer)
unlink(later, recursive = TRUE)

# ---- documents ------------------------------------------------------------------------------------

fixtures <- "tests/fixtures"
note <- file.path(fixtures, "nhanes/design_note.md")
chunks <- doc_read(note)
squash <- function(x) gsub("[[:space:]]+", " ", x)
psu <- "give 30 primary sampling units (PSU) in 15 strata, with 2 PSU in each stratum"
ok("a markdown report reads into chunks with id, heading, page and text",
   identical(names(chunks), c("chunk_id", "heading", "page", "text")) && nrow(chunks) >= 3 &&
     !anyDuplicated(chunks$chunk_id) && all(is.na(chunks$page)))
ok("its stand-in heading is kept, as heading and as text",
   str_detect(chunks$heading[1], "^Stand-in for the technical report") &&
     str_detect(chunks$text[1], "not an NCHS document"))
hit <- doc_search(chunks, "how many primary sampling units in each stratum (PSU)?")
ok("doc_search finds the PSU sentence in the .md",
   any(str_detect(hit$text, fixed(psu))) && hit$heading[1] == "Variance estimation")
ok("counts are written as digits",
   all(map_lgl(c("9971", "9544", "15 strata", "30 primary"), function(n) any(str_detect(chunks$text, n)))))
ok("doc_search returns nothing for a query that shares no word", nrow(doc_search(chunks, "zzqx")) == 0)

# A PDF of the same note, drawn here.
pdf_path <- file.path(tempdir(), "design_note.pdf")
drawn <- unlist(map(readLines(note), function(l) {
  if (!nzchar(l)) "" else strwrap(sub("^#+ ", "", l), 85)
}))
grDevices::pdf(pdf_path, width = 8.5, height = 11, useKerning = FALSE)
walk(split(drawn, (seq_along(drawn) - 1) %/% 30), function(page) {
  graphics::par(mar = c(0, 0, 0, 0))
  graphics::plot.new()
  graphics::text(0, 1 - seq_along(page) / 32, page, adj = 0, cex = 0.8)
})
invisible(grDevices::dev.off())
from_pdf <- doc_read(pdf_path)
hit <- doc_search(from_pdf, "how many primary sampling units in each stratum (PSU)?")
ok("doc_search finds the PSU sentence in a PDF",
   any(str_detect(squash(hit$text), fixed(psu))) && all(!is.na(from_pdf$page)) &&
     max(from_pdf$page) == 2)
ok("chunks of the .md and the .pdf have different ids",
   !any(chunks$chunk_id %in% from_pdf$chunk_id))

txt_path <- file.path(tempdir(), "long.txt")
writeLines(c(paste(rep("The weight is in column pw.", 200), collapse = " "), "",
             strrep("word ", 800)), txt_path)
long <- doc_read(txt_path, name = "my report.txt")
ok("a long text is cut into chunks of bounded size with nothing lost",
   nrow(long) > 3 && max(nchar(long$text)) <= DOC_CHUNK_CHARS &&
     length(words(long$text)) == 200 * 6 + 800 && long$chunk_id[1] == "my_report.txt#c001")
ok_error("an unsupported file type is refused", doc_read(file.path(tempdir(), "x.rtf")), "not supported")
empty <- file.path(tempdir(), "empty.md")
invisible(file.create(empty))
ok_error("an empty document is refused", doc_read(empty), "No text")

# ---- a Word file -----------------------------------------------------------------------------------

stopifnot("a zip program is needed to write the Word fixtures" = nzchar(Sys.which("zip")))
docx_of <- function(body) {
  d <- tempfile(); dir.create(file.path(d, "word"), recursive = TRUE)
  writeLines(paste0('<?xml version="1.0"?><w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>',
                    body, "</w:body></w:document>"), file.path(d, "word", "document.xml"))
  old <- setwd(d); on.exit(setwd(old))
  utils::zip(file.path(d, "r.docx"), "word/document.xml", flags = "-q")
  file.path(d, "r.docx")
}
run <- function(x) paste0("<w:r>", x, "</w:r>")
word <- function(x) paste0("<w:t>", x, "</w:t>")

tabbed <- docx_of(paste0('<w:p><w:pPr><w:tabs><w:tab w:val="left" w:pos="720"/></w:tabs></w:pPr>',
                         run(paste0(word("Strata"), "<w:tab/>", word("15"), "<w:tab/>", word("45"), "<w:br/>", word("next"))),
                         "</w:p>"))
ok("a tab or a line break in a Word file keeps numbers apart, and a tab stop adds nothing",
   identical(doc_word_paragraphs(tabbed), "Strata 15 45 next") && identical(doc_read(tabbed)$text, "Strata 15 45 next") &&
     identical(unname(report_text(tabbed, "r.docx")$pages), "Strata 15 45 next"))

ranged <- docx_of(paste0("<w:p>", run(paste0(word("10"), "<w:noBreakHyphen/>", word("20"), '<w:ptab w:relativeTo="margin" w:alignment="right" w:leader="none"/>', word("7"))), "</w:p>"))
ok("a non-breaking hyphen in a Word file stays a hyphen, and an aligned tab is a space",
   identical(doc_word_paragraphs(ranged), "10-20 7"))

malformed <- docx_of("<w:p><secretrow123></w:p>")
refusal <- report_text(malformed, "r.docx")$note
failed <- tryCatch(doc_read(malformed), error = conditionMessage)
ok("malformed XML is refused in the tool's own words, not the parser's",
   identical(refusal, "This Word file could not be opened, or is too large.") && identical(failed, "The Word file could not be opened."))

ok("a Word file whose text is over the size limit is refused", local({
  held <- DOC_WORD_MAX_BYTES
  assign("DOC_WORD_MAX_BYTES", 100, envir = globalenv())
  on.exit(assign("DOC_WORD_MAX_BYTES", held, envir = globalenv()))
  is.null(doc_word_paragraphs(tabbed)) && !is.null(report_text(tabbed, "r.docx")$note)
}))

long_word <- docx_of(paste(rep(paste0("<w:p>", run(word(strrep("a", 299))), "</w:p>"), 200), collapse = ""))
ok("200 paragraphs of 299 characters make 20 pages of a Word file",
   length(report_text(long_word, "r.docx")$pages) == 20L)

boxed <- local({
  box <- paste0("<w:txbxContent><w:p>", run(word("15 PSUs")), "</w:p><w:p>", run(word("30")), "</w:p></w:txbxContent>")
  docx_of(paste0('<w:p xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006">', run(word("Before")),
                 run(paste0('<mc:AlternateContent><mc:Choice Requires="wps">', box, "</mc:Choice><mc:Fallback>", box,
                            "</mc:Fallback></mc:AlternateContent>")), "</w:p>"))
})
ok("a text box of a Word file is read once, its numbers apart",
   identical(doc_squash(doc_word_paragraphs(boxed)), "Before 15 PSUs 30"))
math_run <- function(x) paste0("<m:r><m:t>", x, "</m:t></m:r>")
equation <- docx_of(paste0('<w:p xmlns:m="http://schemas.openxmlformats.org/officeDocument/2006/math">', run(word("n = ")),
                           "<m:oMath>", math_run("1,200"), "<m:f><m:num>", math_run("3"), "</m:num><m:den>", math_run("40"),
                           "</m:den></m:f></m:oMath></w:p>"))
ok("the numbers of a Word equation are read, and a fraction's stay apart",
   identical(doc_word_paragraphs(equation), "n = 1,200 3 40"))

ok("one huge paragraph is too long for the report reader, and four full parts are not",
   length(report_parts(strrep("x", 2e6))) == 1L && report_too_long(strrep("x", 2e6)) &&
     !report_too_long(rep(strrep("x", 200000), 4)) && report_too_long(rep(strrep("x", 200000), 5)))

# ---- fixtures -------------------------------------------------------------------------------------

read_figures <- function(file) utils::read.csv(file.path(fixtures, file), colClasses = "character",
                                               encoding = "UTF-8")
published <- read_figures("nhanes/published.csv")
ok("published.csv has 18 rows", nrow(published) == 18 && !anyDuplicated(published$figure_id))
ok("none is a '20 and over' row",
   !any(str_detect(published$age_group, "20 and over")) &&
     !any(published$age_low == "20" & published$age_high == "") &&
     !any(str_detect(published$label, "20 and over")))
ok("9 cells from figure 1 and 9 from figure 3, each with SE and page",
   identical(as.vector(table(published$figure)), c(9L, 9L)) && all(published$published_se != "") &&
     identical(published$page, published$figure))
ok("values keep the digits as printed", "1.30" %in% published$published_se &&
     "2.00" %in% published$published_se)
adjusted <- read_figures("nhanes/age_adjusted.csv")
ok("the age-adjusted figure stands alone and says a right design does not reproduce it",
   nrow(adjusted) == 1 && adjusted$published_estimate == "12.4" && adjusted$published_se == "0.86" &&
     str_detect(adjusted$note, "does not reproduce"))

# The typed cells are what the right design gives on the course file, when it is here.
nhanes <- nhanes_path()
if (!is.null(nhanes)) {
  d <- haven::read_sas(nhanes)
  design <- survey::svydesign(id = ~SDMVPSU, strata = ~SDMVSTRA, weights = ~WTMEC2YR,
                              nest = TRUE, data = d)
  ours <- pmap_chr(published, function(variable, event_op, event_value, age_low, age_high,
                                       sex_code, ...) {
    v <- design$variables
    y <- match.fun(event_op)(v[[variable]], as.numeric(event_value))
    part <- v$RIDAGEYR >= as.numeric(age_low) &
      v$RIDAGEYR <= (if (age_high == "") Inf else as.numeric(age_high)) &
      (sex_code == "" | v$RIAGENDR %in% suppressWarnings(as.numeric(sex_code)))
    design$variables$y_event <- as.numeric(y)
    m <- survey::svymean(~y_event, subset(design, part), na.rm = TRUE)
    sprintf("%.1f %.2f", 100 * stats::coef(m), 100 * survey::SE(m))
  })
  printed <- sprintf("%.1f %.2f", as.numeric(published$published_estimate),
                     as.numeric(published$published_se))
  ok("all 18 estimates and SEs are reproduced by the right design", identical(ours, printed))
}

disguised <- paste(readLines(file.path(fixtures, "nhanes/design_note_disguised.md")), collapse = "\n")
ok("the disguised note names no survey, agency or column",
   !str_detect(disguised, regex("NHANES|CDC|NCHS|SDMV|WTMEC|WTINT|DEMO_I|LBX|LBD|RIDAGE|RIAGENDR",
                                ignore_case = TRUE)))
map_file <- utils::read.csv(file.path(fixtures, "nhanes/column_map.csv"))
ok("column_map.csv maps every design column, and each new name the note uses is in it",
   all(c("SDMVSTRA", "SDMVPSU", "WTMEC2YR", "WTINT2YR", "LBXTC", "LBDHDD", "RIDAGEYR", "RIAGENDR")
       %in% map_file$original) && !anyDuplicated(map_file$disguised) &&
     all(c("STRAT_CODE", "GROUP_CODE", "FINAL_WT_B", "FINAL_WT_A", "chol_total", "chol_hdl")
         %in% map_file$disguised))

api_note <- function(name) paste(doc_read(file.path(fixtures, "api", name))$text, collapse = " ")
ok("apistrat's note gives its counts in digits",
   str_detect(api_note("apistrat.md"), "200 schools") && str_detect(api_note("apistrat.md"), "3 strata"))
ok("apiclus1's note says every school in each selected district was taken",
   str_detect(api_note("apiclus1.md"), "every school in each selected district was taken") &&
     str_detect(api_note("apiclus1.md"), "15 school districts") &&
     str_detect(api_note("apiclus1.md"), "183 schools"))
ok("apiclus2's note gives both stages",
   str_detect(api_note("apiclus2.md"), "40 school districts") &&
     str_detect(api_note("apiclus2.md"), "126 schools"))
ok("the simple random sample note says there are no strata and no clusters",
   str_detect(api_note("srs.md"), "no strata and no clusters"))
ok("the silent note says nothing about clusters or districts",
   !str_detect(api_note("silent_on_clusters.md"), regex("cluster|district|stage|dnum|fpc",
                                                        ignore_case = TRUE)))

vignette <- read_figures("api/vignette_figures.csv")
ok("the vignette figure is 644.17 with SE 23.542",
   vignette$published_estimate == "644.17" && vignette$published_se == "23.542" &&
     vignette$fpc_used == "yes" && vignette$variance_method == "taylor")
installed <- system.file("doc/survey.pdf", package = "survey")
if (nzchar(installed)) {
  ok("and the installed survey vignette prints it",
     any(str_detect(pdftools::pdf_text(installed), "api00\\s+644\\.17\\s+23\\.542")))
} else cat("SKIPPED: the installed survey vignette is not there\n")
local({
  utils::data("api", package = "survey", envir = environment())
  m <- survey::svymean(~api00, survey::svydesign(id = ~dnum, weights = ~pw, data = apiclus1,
                                                 fpc = ~fpc))
  ok("and the declared design gives it",
     sprintf("%.2f %.3f", stats::coef(m), survey::SE(m)) == "644.17 23.542")
})

# A report page goes to the model as markdown, not as the page was laid out.
page <- c("", "", "Sample design", "", "Stratum      n     N", "  1         30   250", "", "", "The end.")
ok("a PDF page: spaces squeezed, blank lines not repeated, a heading marked, table rows on their own lines",
   identical(report_markdown(page, headings = TRUE), "## Sample design\n\nStratum n N\n1 30 250\n\nThe end."))
ok("a Word part: the same, with no heading marked",
   identical(report_markdown(page, headings = FALSE), "Sample design\n\nStratum n N\n1 30 250\n\nThe end."))

cat("All checks passed.\n")
