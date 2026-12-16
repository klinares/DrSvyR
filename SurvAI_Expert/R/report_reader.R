# report.R: the Report reader. Text from a PDF (pdftools, when installed) or a Word file (its
#   word/document.xml read with xml2); one model call when the text fits, else one per part and one
#   to combine. With con, the last of these calls is also given passages of the library on what the
#   report describes, for the summary's section 9. Function definitions and constants only.

REPORT_MAX_CHARS <- 300000L   # one call up to this; longer reports are split by pages
WORD_PAGE_CHARS <- 3000L      # a Word file has no pages: its paragraphs are grouped into parts this long
REPORT_MIN_CHARS <- 200L      # less text than this in a PDF: taken to be a scan

# list(pages = text per page, paged = TRUE for a PDF, note = a message when there is no text)
report_text <- function(path, name) {
  ext = tolower(tools::file_ext(name))
  if (ext == "pdf") {
    if (!requireNamespace("pdftools", quietly = TRUE))
      return(list(pages = character(), paged = TRUE, note = "Reading a PDF needs the pdftools package, which is not installed here. Upload the Word version."))
    p = tryCatch(pdftools::pdf_text(path), error = function(e) character())
    if (sum(nchar(str_squish(p))) < REPORT_MIN_CHARS)
      return(list(pages = character(), paged = TRUE, note = "This PDF has no text layer (it looks like a scan), so it cannot be read here."))
    return(list(pages = p, paged = TRUE, note = NULL))
  }
  if (ext == "docx") {
    dir = tempfile()
    xml = tryCatch(utils::unzip(path, files = "word/document.xml", exdir = dir), error = function(e) character())
    if (!length(xml) || !file.exists(xml)) return(list(pages = character(), paged = FALSE, note = "This Word file could not be opened."))
    x = xml2::read_xml(xml)
    ns = xml2::xml_ns(x)
    paras = map_chr(xml2::xml_find_all(x, ".//w:p", ns), function(p) paste(xml2::xml_text(xml2::xml_find_all(p, ".//w:t", ns)), collapse = ""))
    unlink(dir, recursive = TRUE)
    paras = paras[nzchar(str_squish(paras))]
    if (!length(paras)) return(list(pages = character(), paged = FALSE, note = "This Word file has no text."))
    grp = cumsum(c(0, utils::head(cumsum(nchar(paras)), -1)) %/% WORD_PAGE_CHARS)
    return(list(pages = map_chr(split(paras, grp), paste, collapse = "\n"), paged = FALSE, note = NULL))
  }
  list(pages = character(), paged = FALSE, note = "Upload a PDF or a Word (.docx) file.")
}

page_text <- function(pages, paged) paste0(if (paged) paste0("[Page ", seq_along(pages), "]\n") else "", pages, collapse = "\n\n")

# Pages grouped into parts of at most REPORT_MAX_CHARS characters (a longer single page is its own part).
report_parts <- function(pages) {
  n = nchar(pages) + 20L
  if (sum(n) <= REPORT_MAX_CHARS) return(list(seq_along(pages)))
  grp = accumulate(n[-1], function(st, x) if (st$size + x > REPORT_MAX_CHARS) list(g = st$g + 1L, size = x) else list(g = st$g, size = st$size + x),
                   .init = list(g = 1L, size = n[1]))
  unname(split(seq_along(pages), map_int(grp, "g")))
}

report_calls <- function(parts) if (length(parts) == 1L) 1L else length(parts) + 1L

PART_NOTE <- paste("This is part %d of %d of the report (pages %d to %d). Fill the structure from this part only, with page",
                   "numbers; write \"not in this part\" where this part is silent.")
COMBINE_NOTE <- paste("Below are summaries of the parts of one report, each in the same structure. Combine them into one,",
                      "keeping every page number; an item is \"not stated\" only when no part states it.")

# What to look up in the library for a report: the topics its own text names, most mentioned first. No call.
REPORT_TOPICS <- c(
  "multistage cluster sample design effect" = "multi-?stage|cluster|primary sampling unit|\\bPSUs?\\b",
  "stratified sample allocation" = "stratif|\\bstrata\\b|\\bstratum\\b",
  "probability proportional to size sampling" = "proportional to size|\\bPPS\\b",
  "replicate weights jackknife BRR bootstrap variance" = "replicat|jackknife|balanced repeated|\\bBRR\\b|bootstrap",
  "Taylor series linearization variance" = "taylor|lineariz",
  "raking poststratification calibration to control totals" = "raking|\\braked\\b|post-?stratif|calibrat|control total",
  "nonresponse adjustment weighting classes propensity" = "nonresponse adjust|non-response adjust|weighting class|propensity",
  "weight trimming bias variance" = "trimm",
  "imputation item nonresponse hot deck" = "imput|hot deck",
  "response rate nonresponse bias analysis" = "response rate|nonresponse bias|non-response bias|AAPOR",
  "nonprobability sample opt-in panel inference" = "nonprobab|non-probab|opt-in|convenience sample|quota sample",
  "dual frame telephone coverage" = "dual.frame|random digit|\\bRDD\\b|cell ?phone",
  "mode effects mixed-mode" = "mode effect|mixed.mode|multi.?mode")
REPORT_QUERIES <- 5L
REPORT_PASSAGES <- 8L
report_queries <- function(pages) {
  n = map_int(REPORT_TOPICS, function(rx) sum(str_count(pages, regex(rx, ignore_case = TRUE))))
  q = names(sort(n[n > 0], decreasing = TRUE))
  if (length(q)) head(q, REPORT_QUERIES) else "complex survey design weights variance estimation"
}
report_library <- function(rep, con, profile, key) {
  r = search_library(con, report_queries(rep$pages), question = "", k = c(passages = REPORT_PASSAGES, formulas = 0L, code = 0L), profile = profile, key = key, rerank = FALSE)
  gathered_from(r, list(question = "", mode = "lookup"))
}

# list(text, calls, usd): one call per part, and one to combine the parts when there are several.
#   With con, also gathered, what the summary's citations point to.
read_report <- function(rep, profile = MODEL_PROFILE, key = profile_key(profile), con = NULL) {
  m = call_model_for(profile, "report")
  sys = paste0(if (!is.null(con)) paste0(read_reflex("persona.md"), "\n\n"), read_reflex("report.md"))
  lib = if (!is.null(con)) report_library(rep, con, profile, key)
  last_sys = if (!is.null(lib)) paste0("\n\n", read_reflex("report_library.md")) else ""
  last_user = if (!is.null(lib)) paste0("\n\nPassages from the library:\n\n", sources_text(lib)) else ""
  if (length(report_parts(rep$pages)) == 1L) { sys = paste0(sys, last_sys); one_user = last_user } else one_user = ""
  parts = report_parts(rep$pages)
  note = function(i) if (length(parts) > 1) paste0("

", sprintf(PART_NOTE, i, length(parts), min(parts[[i]]), max(parts[[i]]))) else ""
  rs = map(seq_along(parts), function(i) call_model(m, "report", paste0(sys, note(i)), paste0(page_text(rep$pages[parts[[i]]], rep$paged), one_user), key))
  if (length(parts) > 1)
    rs = c(rs, list(call_model(m, "report", paste0(sys, "

", COMBINE_NOTE, last_sys), paste0(paste(map_chr(rs, as.character), collapse = "

---

"), last_user), key)))
  list(text = as.character(rs[[length(rs)]]), gathered = lib, calls = length(rs), usd = sum(map_dbl(rs, function(r) attr(r, "usage")$usd %||% NA_real_)))
}
