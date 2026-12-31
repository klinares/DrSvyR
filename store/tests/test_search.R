# Run from inside store/, after build/make.R:  Rscript --no-init-file tests/test_search.R
# library_search() on export_v2/full: design facts, sections, support, book references and the log.
#   No model, no embedding, no network. Prints counts and scores, never passage text.

stopifnot("run from inside store/" = basename(getwd()) == "store")
suppressPackageStartupMessages({ library(tidyverse) })
walk(c("R/retrieve.R", "R/memory.R", "R/embed.R", "R/design_facts.R", "R/support.R", "R/search_log.R",
       "R/library_search.R", "build/sections.R", "tests/score.R"), source)
MODEL_PROFILE <- "test"
RETRIEVAL_MODE <- "keyword"
RERANK <- FALSE

ok <- function(...) message("ok  ", ...)
check <- function(cond, ...) if (!isTRUE(cond)) stop("FAILED: ", ..., call. = FALSE) else ok(...)
stops <- function(expr) tryCatch({ force(expr); "" }, error = conditionMessage)

# Any HTTP request made through httr2 stops the test.
httr2::local_mocked_responses(function(req) stop("A network request was made.", call. = FALSE), env = globalenv())

# Runs of 8 words, written here and not taken from the code under test.
runs8 <- function(x) {
  w <- unlist(str_extract_all(str_to_lower(paste(x, collapse = " ")), "[[:alnum:]]+"))
  if (length(w) < 8) character() else map_chr(seq_len(length(w) - 7), function(i) str_c(w[i:(i + 7)], collapse = " "))
}

store <- memory_store("export_v2/full")
passages <- store$t$passages
sections <- readRDS("export_v2/full/sections.rds")
map_full <- readRDS("export_v2/full/passage_section.rds")
themes <- readRDS("export_v2/full/themes.rds")
direct <- function(q, k, ...) search_library(store, q, k = k, mode = "keyword", rerank = FALSE, key = "", profile = "test", ...)
q1 <- "how do I estimate the variance of a mean from a stratified cluster sample"
gold <- gold_questions("tests/gold.csv", store$t$docs$id)
some <- c(q1, gold$question[seq(1, nrow(gold), by = 10)])

# ---- a failed embedding call says nothing the endpoint said --------------------------------------------------

embed_failed <- function(body) {
  httr2::local_mocked_responses(function(req)
    httr2::response(status_code = 200L, headers = list("content-type" = "application/json"), body = charToRaw(body)))
  stops(embed_texts("RESPONDENT 123-45-6789", list(base_url = "http://127.0.0.1:9", id = "m", dimensions = NA, max_chars = 100L, batch = 1L), "k"))
}
said <- map_chr(c("{\"error\": {\"message\": \"cannot embed RESPONDENT 123-45-6789\"}}", "RESPONDENT 123-45-6789"), embed_failed)
check(all(str_detect(said, "Embedding call failed: .*HTTP 200")) && !any(str_detect(said, "RESPONDENT|123-45|cannot embed")),
      "a failed embedding call gives the status and none of the endpoint's words")

# ---- mode, calls and columns --------------------------------------------------------------------------------

res <- library_search(store, q1)
check(identical(attr(res, "mode"), "keyword") && identical(as.integer(attr(res, "calls")), 0L), "mode is keyword and calls = 0")
columns <- c("section_id", "passage_ids", "doc_id", "title", "doc_type", "heading", "pages", "score", "support", "show_text", "text")
check(identical(names(res), columns) && nrow(res) == 6L && !anyDuplicated(res$section_id) && is.list(res$passage_ids) &&
        identical(names(library_search(store, q1, unit = "passage")), columns), "the columns of the interface; 6 distinct sections")

# ---- the order is search_library()'s ------------------------------------------------------------------------

same_order <- map_lgl(some, function(q)
  identical(unlist(library_search(store, q, unit = "passage")$passage_ids), direct(q, 6L)$passages$passage_id))
check(all(same_order), "no facts, no themes: passage order equals search_library()'s for ", length(some), " questions")

grouped <- map_lgl(some, function(q) {
  r <- library_search(store, q)
  d <- direct(q, 6L * SECTION_POOL)$passages
  sec <- map_full$section_id[match(d$passage_id, map_full$passage_id)]
  want <- head(unique(sec), 6L)
  identical(r$section_id, want) && identical(r$passage_ids, map(want, function(s) d$passage_id[sec == s])) &&
    identical(r$score, d$score[match(want, sec)]) && identical(r$text, section_text(passages, map_full, want)) &&
    identical(r$pages, sections$pages[match(want, sections$section_id)])
})
check(all(grouped), "sections are those hits grouped, best first, with the section's whole text and pages")

# ---- design facts -------------------------------------------------------------------------------------------

yn <- c("yes", "no", "unknown")
fixed_list <- list(weights = yn, strata = yn, cluster = yn, replicates = yn, fpc = yn,
                   mode = c("face_to_face", "telephone", "web", "mail", "mixed", "unknown"),
                   sample_type = c("probability", "nonprobability", "unknown"))
want_pairs <- unlist(imap(fixed_list, function(v, f) paste(f, v)), use.names = FALSE)
facts_map <- read_design_facts()
have_pairs <- paste(facts_map$fact, facts_map$value)
check(identical(names(facts_map), c("fact", "value", "theme_ids", "phrase")) && !anyDuplicated(have_pairs) &&
        setequal(have_pairs, want_pairs), "design_facts.csv holds exactly the ", length(want_pairs), " facts and values")
ids <- unlist(str_split(facts_map$theme_ids, ";"))
ids <- ids[nzchar(ids)]
check(length(ids) > 0 && all(ids %in% themes$theme_id), "every theme id in it exists (", n_distinct(ids), " themes)")
blank <- facts_map$value == "unknown"
check(all(facts_map$theme_ids[blank] == "") && all(facts_map$phrase[blank] == ""), "'unknown' rows are blank")

unknown_facts <- map(fixed_list, function(v) "unknown")
check(all(map_lgl(some, function(q) identical(library_search(store, q), library_search(store, q, facts = unknown_facts)))),
      "'unknown' facts give the same result as none")
check(str_detect(stops(library_search(store, q1, facts = list(mode = "landline"))), "landline"), "mode = 'landline' stops and names it")
check(str_detect(stops(library_search(store, q1, facts = list(colour = "yes"))), "colour") &&
        str_detect(stops(library_search(store, q1, facts = list("yes"))), "name") &&
        str_detect(stops(library_search(store, q1, themes = "no_such_theme")), "no_such_theme"),
      "an unknown fact, a fact with no name and an unknown theme stop")

facts <- list(cluster = "yes", mode = "telephone", weights = "unknown")
terms <- design_fact_terms(facts)
theme_ids <- c("missing_data", terms$tags$theme)
with_facts <- function(use) library_search(store, q1, facts = facts, themes = "missing_data", unit = "passage", use = use)
with_tags <- function(queries, tags) search_library(store, queries, k = 6L, question = q1, tags = tags, mode = "keyword",
                                                    rerank = FALSE, key = "", profile = "test")$passages$passage_id
both <- with_facts(c("tags", "phrases"))
check(length(terms$phrases) == 2L && identical(attr(both, "queries"), terms$phrases) &&
        identical(unlist(both$passage_ids), with_tags(terms$phrases, list(theme = theme_ids))) &&
        !identical(unlist(both$passage_ids), direct(q1, 6L)$passages$passage_id),
      "facts and themes: search_library() gets the tags and, as extra queries, the phrases; the question is unaltered")
check(identical(unlist(with_facts("tags")$passage_ids), with_tags(q1, list(theme = theme_ids))) &&
        identical(unlist(with_facts("phrases")$passage_ids), with_tags(terms$phrases, list())) &&
        identical(unlist(with_facts(character())$passage_ids), direct(q1, 6L)$passages$passage_id),
      "use switches tags and phrases off, one at a time and together")

# ---- book and textbook references ---------------------------------------------------------------------------

found <- map(some, function(q) list(library_search(store, q), library_search(store, q, unit = "passage"))) |>
  list_flatten() |> list_rbind()
book <- found$doc_type %in% c("book", "textbook")
check(any(book) && !any(found$show_text[book]) && all(found$show_text[!book]) && all(nzchar(found$text)),
      "show_text is FALSE on all ", sum(book), " book and textbook results (TRUE on the other ", sum(!book), "); text is kept")
leaks <- function(x) map_lgl(seq_len(nrow(x)), function(i) any(runs8(citation(x[i, ])) %in% runs8(x$text[i])))
check(!any(leaks(found[book, ])), "no citation of those results holds an 8-word run of its text")

# Every book and textbook section and passage of the store, not only the ones these searches found.
docs <- store$t$docs
books <- docs$id[docs$doc_type %in% c("book", "textbook")]
book_sections <- sections |> filter(doc_id %in% books)
all_sections <- book_sections |>
  transmute(title = docs$title[match(doc_id, docs$id)], heading, pages,
            text = section_text(passages, map_full, section_id))
all_passages <- passages |> filter(doc_id %in% books) |>
  transmute(title = docs$title[match(doc_id, docs$id)], heading = coalesce(heading_path, ""), pages = coalesce(pages, ""), text)
every <- bind_rows(all_sections, all_passages)
cites <- map_chr(seq_len(nrow(every)), function(i) citation(every[i, ]))
check(!any(map_lgl(seq_len(nrow(every)), function(i) any(runs8(cites[i]) %in% runs8(every$text[i])))) && all(nzchar(cites)),
      "nor of any of the ", nrow(all_sections), " book sections and ", nrow(all_passages), " book passages; none is empty")
full_ref <- map_chr(seq_len(nrow(every)), function(i) citation(every[i, c("title", "heading", "pages")] |> mutate(text = "")))
message("    ", sum(cites != full_ref), " of them are shortened because the full reference is written out in the text")
check(all(startsWith(cites, str_sub(every$title, 1L, 5L))), "every one still begins with its title")

# ---- support ------------------------------------------------------------------------------------------------

off <- c("How do I bake sourdough bread at home?", "What is the best route to drive from Denver to Seattle?",
         "How do I fix a leaking kitchen faucet?", "Who won the football championship last year?",
         "What is the capital city of Mongolia?", "How do vaccines train the immune system?",
         "How should I tune the carburetor on a motorcycle engine?",
         "What mortgage rate can I expect for a thirty year loan?",
         "How do I compute the Allan variance of an atomic clock?",
         "What is the Black-Scholes price of a European call option?")
s_gold <- map_dbl(gold$question, function(q) support_score(store, q))
s_off <- map_dbl(off, function(q) support_score(store, q))
message(sprintf("    support, gold (n = %d): min %.3f, median %.3f; off-topic (n = %d): median %.3f, max %.3f",
                length(s_gold), min(s_gold), median(s_gold), length(s_off), median(s_off), max(s_off)))
check(length(s_gold) == 103L && length(s_off) == 10L && median(s_off) < median(s_gold),
      "10 off-topic questions score lower support at the median than the 103 gold questions")
check(all(c(s_gold, s_off) >= 0 & c(s_gold, s_off) <= 1) && support_score(store, "the of and") == 0 &&
        support_score(store, "qqzzxv wwkkj") == 0, "support is between 0 and 1; 0 with no terms or no known term")

# By hand on two passages' worth of terms: the best passage, unknown terms at the highest idf.
ix <- store$index$passage
q2 <- "stratified cluster variance qqzzxv"
t2 <- query_terms(q2)
idf <- store$t$term_stats$idf[match(t2, store$t$term_stats$term)]
idf[is.na(idf)] <- log(1 + (length(ix$ids) + 0.5) / 0.5)
by_hand <- store$t$terms |> filter(term %in% t2) |> summarise(share = sum(idf[match(term, t2)]) / sum(idf), .by = passage_id)
check(isTRUE(all.equal(support_score(store, q2), max(by_hand$share))) && max(by_hand$share) < 1,
      "support equals the best passage's idf share worked out from the term table")
check(identical(unique(library_search(store, q1)$support), support_score(store, q1)),
      "library_search() reports the support of the original question")

# ---- the log ------------------------------------------------------------------------------------------------

dir <- tempfile("log")
asked <- "What is the finite population correction for Zorblatt households?"
scrub <- function(x) str_squish(str_remove_all(x, "Zorblatt"))
r <- library_search(store, asked, facts = list(fpc = "yes"), k = 6L, log_dir = dir, clean = scrub,
                    session = "test-1", tool = "test", role = "reader", note = "about Zorblatt")
line <- readLines(file.path(dir, "test-1.jsonl"), encoding = "UTF-8")
j <- jsonlite::fromJSON(line[1], simplifyVector = FALSE)
keys <- c("time", "session", "tool", "role", "question", "facts", "themes", "queries", "mode", "use", "passages",
          "section_ids", "support", "store_version", "seconds", "note")
check(length(line) == 1L && identical(names(j), keys), "one search, one line, which parses as JSON with the listed fields")
check(identical(j$store_version, store$meta$version) && identical(j$mode, "keyword") && j$session == "test-1" &&
        j$tool == "test" && j$role == "reader" && identical(j$facts, list(fpc = "yes")) && isTRUE(all.equal(j$support, attr(r, "support"))),
      "it holds the store version, mode, session, tool, role, facts and support")
logged <- map_chr(j$passages, "id")
check(setequal(logged, unlist(r$passage_ids)) && identical(unlist(j$section_ids), r$section_id) &&
        all(map_lgl(j$passages, function(p) identical(names(p), c("id", "rank", "score")))),
      "passage ids with ranks and scores (", length(logged), ") and section ids of what was returned")
# Passage and section ids are file names, which the log must hold; every other value is checked.
values <- unlist(j[setdiff(names(j), c("passages", "section_ids"))], use.names = FALSE)
returned <- passages$text[match(logged, passages$passage_id)]
shown <- c(r$text, returned)
check(any(r$doc_type %in% c("book", "textbook")) && !any(map_lgl(values, function(v) any(runs8(v) %in% runs8(shown)))),
      "the line holds no 8-word run of any returned passage (ids apart); book results among them")
check(!any(map_lgl(shown, function(t) str_detect(line, fixed(str_sub(str_squish(t), 1L, 60L))))),
      "nor the first 60 characters of any")
check(!str_detect(line, "Zorblatt") && identical(j$question, scrub(asked)) && j$note == "about",
      "a planted word is removed by the clean function, from the question and the note")
library_search(store, asked, log_dir = dir, session = "test-1") |> invisible()
two <- readLines(file.path(dir, "test-1.jsonl"), encoding = "UTF-8")
check(length(two) == 2L && str_detect(two[2], "Zorblatt") && identical(jsonlite::fromJSON(two[2])$question, asked),
      "without clean the word is there; a second search adds a second line")
files_before <- list.files(c(".", dir), recursive = TRUE)
check(is.null(log_search(NULL, list(question = "x"))) && identical(files_before, list.files(c(".", dir), recursive = TRUE)),
      "a NULL log_dir writes nothing")
check(str_detect(stops(library_search(store, q1, log_dir = dir, session = "../out")), "session"),
      "a session that is not a plain file name stops")
extra_dir <- tempfile("log")
log_search(extra_dir, list(session = "s", question = "q", text = "SHOULD NOT APPEAR",
                           passages = data.frame(id = "d#p1", rank = 1L, score = 1, text = "SHOULD NOT APPEAR")))
check(!str_detect(readLines(file.path(extra_dir, "s.jsonl")), "SHOULD NOT APPEAR"),
      "text handed to log_search() in other fields or columns is not written")
unlink(c(dir, extra_dir), recursive = TRUE)
message("All checks passed.")
