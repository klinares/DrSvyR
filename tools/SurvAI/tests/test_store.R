# test_store.R: the library tool against the export store/ builds. Run from inside SurvAI/:
#   Rscript --no-init-file tests/test_store.R
# No model and no network. The search part is skipped, with a message, when the export is absent.

source("tests/load.R")

# ---- the copies ----------------------------------------------------------------------------------

copies <- c("R/design_facts.R" = "../../store/R/design_facts.R",
            "R/library_search.R" = "../../store/R/library_search.R",
            "R/search_log.R" = "../../store/R/search_log.R",
            "R/support.R" = "../../store/R/support.R",
            "R/memory.R" = "../../store/R/memory.R",
            "R/retrieve.R" = "../../store/R/retrieve.R",
            "www/design_facts.csv" = "../../store/themes/design_facts.csv")
if (dir.exists("../../store")) {
  walk2(names(copies), copies, function(mine, theirs) {
    ok(paste(mine, "has the md5 of its original"),
       identical(unname(tools::md5sum(mine)), unname(tools::md5sum(theirs))))
  })
} else {
  cat("SKIPPED: no ../../store folder, the copies are not compared\n")
}

# ---- the facts of a declaration ------------------------------------------------------------------

ok("no declaration gives no facts", identical(store_design_facts(NULL), list()))
said <- store_design_facts(decl_new(sampling = "probability", weight = "pw", strata = "stype",
                                    fpc = "fpc"))
ok("a declaration gives its facts and claims nothing it does not declare",
   identical(said, list(weights = "yes", strata = "yes", cluster = "unknown", replicates = "unknown",
                        fpc = "yes", mode = "unknown", sample_type = "probability")))
ok("the facts do not widen the search by default", identical(STORE_FACT_EXPANSION, character()))

# ---- the library tool on data/store --------------------------------------------------------------

Sys.unsetenv("EST_STORE_DIR")
export <- store_dir()
if (!file.exists(file.path(export, "meta.rds"))) {
  cat("SKIPPED: no", export, "(run build/copy_store.R); the library tool was not run against it\n")
} else {
  data(api, package = "survey")
  apistrat$secret_name <- sprintf("ZQXRESPONDENT%04d", seq_len(nrow(apistrat)))
  secret <- apistrat$secret_name[7]

  ok("store_dir() is data/store", export == "data/store")
  store <- store_open(export)
  ok("it has sections", store_has_sections(store))

  ctx <- est_context(apistrat, NULL, NULL, store, list(), log_dir = tempfile("est_store_log"))
  note <- purrr::keep(ctx$log, function(e) e$event == "library")
  ok("the run log names the store and its version",
     length(note) == 1 && grepl(export, note[[1]]$value, fixed = TRUE) &&
       grepl(store_version(store), note[[1]]$value, fixed = TRUE))
  ctx$decl <- decl_new(sampling = "probability", weight = "pw", strata = "stype", fpc = "fpc")

  tool <- role_library_tool(ctx, "retrieved")
  query <- paste("finite population correction in stratified sample variance estimation", secret)
  said <- tool(query = query)
  seen <- ctx$passages
  members <- readRDS(file.path(export, "passage_section.rds"))
  sections <- members$section_id[match(seen$passage_id, members$passage_id)]
  ok("passages come back", nrow(seen) > 0 && all(ctx$retrieved %in% store$t$passages$passage_id))
  ok("each with its ref and kind",
     identical(seen$ref, library_ref(seen$passage_id)) &&
       all(seen$kind %in% c(LIBRARY_KINDS, LIBRARY_KIND_OTHER)) &&
       all(map_lgl(seq_len(nrow(seen)), function(i) {
         grepl(paste0("passage id: ", seen$ref[i], "\n", seen$kind[i], " | "), said, fixed = TRUE)
       })))
  ok("and no real passage or section id is in what the model is told",
     length(sections) > 0 && !anyNA(sections) &&
       !any(str_detect(said, fixed(c(seen$passage_id, sections)))))

  found <- store_search(store, "finite population correction", store_design_facts(ctx$decl))
  ok("and a reference", all(nzchar(found$reference)) && all(nzchar(found$section_id)))
  ok("the text is the whole section",
     all(map_lgl(seq_len(nrow(found)), function(i) {
       ids <- members$passage_id[members$section_id == found$section_id[i]]
       stored <- store$t$passages$text[match(ids, store$t$passages$passage_id)]
       all(str_detect(found$text[i], fixed(neutral_text(stored))))
     })))

  books <- store_search(store, "tidysurvey srvyr as_survey_design with replicate weights in R")
  is_book <- function(id) {   # by the kind of the passage's document, read from the store's own table
    docs <- store$t$docs
    docs$doc_type[match(sub("[#.][^#.]*$", "", id), docs$id)] %in% c("book", "textbook")
  }
  ok("a book is reached and its text is not for the user",
     any(is_book(books$passage_id)) && !any(books$show_text[is_book(books$passage_id)]))
  words <- function(x) str_extract_all(tolower(paste(x, collapse = " ")), "[[:alnum:]]+")[[1]]
  runs <- function(x, n = 8) {
    w <- words(x)
    if (length(w) < n) return(character())
    map_chr(seq_len(length(w) - n + 1), function(i) paste(w[i:(i + n - 1)], collapse = " "))
  }
  book_rows <- books[!books$show_text, ]
  ok("a book's reference holds no run of 8 words of its text",
     !any(map2_lgl(book_rows$reference, book_rows$text,
                   function(r, t) any(runs(r) %in% runs(t)))))

  lines <- readLines(file.path(ctx$log_dir, "retrieval.jsonl"), encoding = "UTF-8")
  entry <- jsonlite::fromJSON(lines[1])
  ok("the retrieval is logged with store version, facts and ids",
     length(lines) == 1 && entry$store_version == store_version(store) && entry$facts$fpc == "yes" &&
       length(entry$use) == 0 && all(ctx$retrieved %in% entry$passages$id))
  ok("no respondent value is in the query log",
     !any(grepl("ZQXRESPONDENT", lines)) && grepl("[removed]", entry$question, fixed = TRUE))
  log_text <- paste(words(lines), collapse = " ")
  text_runs <- unique(unlist(map(found$text, runs)))
  ok("nor any run of 8 words of passage text",
     length(text_runs) > 100 && !any(str_detect(log_text, fixed(text_runs))))

  plain <- store_search(store, "finite population correction", list(fpc = "yes"))
  wide <- store_search(store, "finite population correction", list(fpc = "yes"),
                       use = c("tags", "phrases"))
  ok("facts alone change nothing, and the named setting can still widen the search",
     identical(plain$section_id, store_search(store, "finite population correction")$section_id) &&
       nrow(wide) > 0)
  none <- store_search(store, "zzqx vvkj wwpt")
  ok("a question no passage answers gives an empty table with the same columns",
     nrow(none) == 0 && identical(names(none), names(plain)))
  cat("characters returned by one call of the tool:", nchar(said), "\n")
}

cat("All checks passed.\n")
