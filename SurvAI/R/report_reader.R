# report_reader.R: ExpeRt's report reader. The pages of an uploaded report (report_text(),
#   R/doc_read.R) are summarised: one model call when the text fits, else one per part and one to
#   combine. With con, the last of these calls is also given passages of the library on what the
#   report describes, for the summary's section 9. Function definitions and constants only.

REPORT_MAX_CHARS <- 300000L   # one call up to this; longer reports are split by pages
REPORT_MAX_PARTS <- 4L         # a report that needs more parts than this is refused before any call

# Pages grouped into parts of at most REPORT_MAX_CHARS characters (a longer single page is its own part).
report_parts <- function(pages) {
  n = nchar(pages) + 20L
  if (sum(n) <= REPORT_MAX_CHARS) return(list(seq_along(pages)))
  grp = accumulate(n[-1], function(st, x) if (st$size + x > REPORT_MAX_CHARS) list(g = st$g + 1L, size = x) else list(g = st$g, size = st$size + x),
                   .init = list(g = 1L, size = n[1]))
  unname(split(seq_along(pages), map_int(grp, "g")))
}

# The characters count too: a single page longer than a part is still one part.
report_too_long <- function(pages)
  length(report_parts(pages)) > REPORT_MAX_PARTS || sum(nchar(pages)) > REPORT_MAX_PARTS * REPORT_MAX_CHARS

report_calls <- function(parts) if (length(parts) == 1L) 1L else length(parts) + 1L

PART_NOTE <- paste("This is part %d of %d of the report (pages %d to %d). Fill the structure from this part only, with page",
                   "numbers; write \"not in this part\" where this part is silent.")
COMBINE_NOTE <- paste("Below are summaries of the parts of one report, each in the same structure. Combine them into one,",
                      "keeping every page number; an item is \"not stated\" only when no part states it.")

PART_CUT <- "**A part of this report was read only partly, at the reply's length limit: this summary may miss points.**"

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
  gathered_from(r, list(question = "", mode = "lookup"), con = con)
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
  text = as.character(rs[[length(rs)]])
  # A part that was cut short is not seen in the combined summary, so it is said there.
  if (!str_detect(text, fixed(CUT_SHORT)) && any(map_lgl(rs, function(r) str_detect(r, fixed(CUT_SHORT)))))
    text = paste0(text, "\n\n", PART_CUT)
  list(text = text, gathered = lib, calls = length(rs), usd = sum(map_dbl(rs, function(r) attr(r, "usage")$usd %||% NA_real_)))
}
