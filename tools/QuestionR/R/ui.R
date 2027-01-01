# ui.R for QuestionR
# What a result is made of and how it is drawn: the blocks of a review and of written items (drawn
#   once as HTML for the page and for Word, and once as text, so the two can never say different
#   things), the cards of the items, Copy for Word and the run log, and the pieces of the Methodology
#   page that are read from files. The tab, the cards of the fields and Methodology are
#   R/tool_questionr.R. No flow logic: R/review.R does that. Function definitions and constants only.


# ---- shared helpers ----------------------------------------------------------

# A note to read, and a warning; www/questionr.css styles them.
advice_box <- function(...) shiny::tags$div(class = "qr-advice", ...)
warn_box <- function(...) shiny::tags$div(class = "qr-warn", ...)


# ---- what Methodology reads from files ---------------------------------------------------------

GOLD_SUMMARY_FILE <- file.path("www", "gold_summary.md")
SOURCES_FILE <- file.path("www", "sources.csv")

# The materials a Source line can name: key, store_doc (the document's number in the library, store/),
#   citation. The tool keeps no copy of a material: the library holds each one, checked page by page.
read_sources <- function(path = SOURCES_FILE) utils::read.csv(path, colClasses = "character", encoding = "UTF-8")

# The reflex files as the Methodology page names them, in its order. For the page only: the files and
#   the prompts keep their own titles.
REFLEX_GROUP_NAMES <- c(core.md = "General rules", generate.md = "Writing questions", attitudinal.md = "Attitude questions",
                        behavioral.md = "Behavior questions", sensitive.md = "Sensitive questions", scales.md = "Response options and scales", mode.md = "Survey mode",
                        evaluate.md = "Reviewing a questionnaire", refine.md = "Editing drafts")

# A reflex's name on the page: its Label, else its id in words with a capital ("Response process").
reflex_name <- function(r) if (is.na(r$label)) { w = gsub("_", " ", r$id); paste0(toupper(substr(w, 1, 1)), substring(w, 2)) } else r$label

# The reflexes, folded away: one closed panel, inside it one closed panel per file (its plain name
#   and number of rules), general rules first and within them the eight general guidelines first in
#   the order of the slide (their Source says "general guideline N"); one entry per reflex: its name
#   in bold, the first sentence of its Say, and its Source in small type.
reflexes_ui <- function(dir = REFLEXES_DIR)
  tags$details(class = "mb-3", tags$summary("Show the AI reflexes"),
    purrr::map(names(REFLEX_GROUP_NAMES), function(f) {
      s = read_reflex_file(f, dir)
      rs = unname(s$reflexes)
      g = suppressWarnings(as.integer(sub("^.*general guideline ([0-9]+).*$", "\\1", purrr::map_chr(rs, function(r) if (is.na(r$source)) "" else r$source))))
      rs = rs[order(is.na(g), g)]
      tags$details(class = "ms-3", tags$summary(paste0(REFLEX_GROUP_NAMES[[f]], " (", length(rs), if (length(rs) == 1L) " rule)" else " rules)")),
        tags$ul(purrr::map(rs, function(r)
          tags$li(tags$strong(reflex_name(r)), " ",
                  sub("^(.+?[.?!]) .*$", "\\1", trimws(gsub("\\s+", " ", r$say)), perl = TRUE),
                  if (!is.na(r$source)) tagList(tags$br(), tags$small(class = "text-muted", r$source))))))
    }))

# The materials, from sources.csv: the citation, then the document's number in the library.
sources_ui <- function(sources)
  tags$ul(purrr::map(seq_len(nrow(sources)), function(i)
    tags$li(sources$citation[i], " ", tags$small(class = "text-muted", paste0("Library document ", sources$store_doc[i], ".")))))

# ==== what a result is made of =====================================================================

# ---- the pages that are markdown files ---------------------------------------------------

METHODOLOGY_FILE <- file.path("www", "methodology.md")

# A markdown text drawn as written (commonmark with GitHub tables, a table given Bootstrap's own
#   table classes).
md_html <- function(txt)
  tags$div(class = "qr-note", HTML(gsub("<table>", "<table class=\"table table-sm\">", shiny::markdown(txt), fixed = TRUE)))


# ---- a document as blocks, drawn twice ------------------------------------------------------

# Each block has a `type`: "h" (text, level), "p" (text; marks: words to highlight; em; strong) or
#   "list" (items; tags: a small tag before each item). changed marks a paragraph, or each item of a
#   list, that a rewrite changed: "(changed)" after it, small on the page and as it is in Word.
blk_h <- function(text, level = 2L) list(type = "h", text = text, level = level)
blk_p <- function(text, em = FALSE, marks = character(0), indent = FALSE, strong = FALSE, changed = FALSE)
  list(type = "p", text = text, em = em, marks = marks, indent = indent, strong = strong, changed = changed)
blk_list <- function(items, tags = NULL, indent = FALSE, changed = FALSE)
  list(type = "list", items = as.character(items), tags = tags, indent = indent, changed = rep_len(changed, length(items)))

CHANGED_TAG <- "(changed)"
changed_tag <- function(on) if (isTRUE(on)) tags$small(class = "text-muted ms-1", CHANGED_TAG)

# A text with each of the marked words wrapped in <mark>, the rest escaped. A mark is found
#   whatever its case and spacing; one that is not in the text marks nothing.
marked_html <- function(text, marks) {
  marks = marks[nzchar(trimws(marks))]
  if (!length(marks)) return(htmltools::htmlEscape(text))
  escaped = gsub("([][{}()+*^$|\\\\?.])", "\\\\\\1", trimws(marks))
  pat = paste0("(", paste(gsub("\\s+", "\\\\s+", escaped), collapse = "|"), ")")
  pieces = regmatches(text, gregexpr(pat, text, ignore.case = TRUE, perl = TRUE), invert = NA)[[1]]
  paste0(purrr::imap_chr(pieces, function(x, i)
    if (i %% 2L == 0L) paste0("<mark>", htmltools::htmlEscape(x), "</mark>") else htmltools::htmlEscape(x)), collapse = "")
}

# The blocks as plain HTML: headings, paragraphs and lists, which is what Word keeps when it is
#   pasted.
doc_html <- function(blocks)
  tagList(purrr::map(blocks, function(b) switch(b$type,
    h = if (b$level <= 2L) tags$h4(b$text) else tags$h5(b$text),
    p = tags$p(style = paste0("white-space: pre-line;", if (isTRUE(b$indent)) " margin-left: 2em;"),
               HTML(sprintf(if (isTRUE(b$strong)) "<strong>%s</strong>" else if (b$em) "<em>%s</em>" else "%s",
                            marked_html(b$text, b$marks))), changed_tag(b$changed)),
    list = tags$ul(style = if (isTRUE(b$indent)) "margin-left: 2em;", purrr::imap(b$items, function(x, i)
      tags$li(if (length(b$tags)) tags$span(class = "badge text-bg-light border me-1", b$tags[[i]]), x, changed_tag(b$changed[i])))))))

# The same blocks as plain text.
doc_text <- function(blocks)
  paste(purrr::map_chr(blocks, function(b) switch(b$type,
    h = paste0(b$text, "\n", strrep(if (b$level <= 2L) "=" else "-", nchar(b$text))),
    p = paste0(if (isTRUE(b$indent)) "    ", b$text, if (isTRUE(b$changed)) paste0(" ", CHANGED_TAG)),
    list = paste0(if (isTRUE(b$indent)) "    ", "- ", if (length(b$tags)) paste0("[", b$tags, "] "), b$items,
                  ifelse(b$changed %in% TRUE, paste0(" ", CHANGED_TAG), ""), collapse = "\n"))),
    collapse = "\n\n")


# ---- a review, as blocks ------------------------------------------------------------------

# A question's header, "Question 2 (Q3222)": its position, and its label in brackets when it has one.
question_header <- function(q)
  paste0("Question ", q$pos, if (!identical(q$id, as.character(q$pos))) paste0(" (", q$id, ")"))

# A question's chip: Fix, Consider, None found, or Not reviewed when its part did not come back.
question_chip <- function(q)
  if (!q$reviewed) "Not reviewed" else if (n_level(q, "fix")) "Fix" else if (length(q$flags)) "Consider" else "None found"

CHIP_CLASS <- c(Fix = "text-bg-danger", Consider = "text-bg-warning", `None found` = "text-bg-light border",
                `Not reviewed` = "text-bg-secondary")

# A question with a fix flag, as it opens: its summary, then the rewrite on the one card under
#   "Suggested wording", each line that is not in the question as pasted tagged; then each programming
#   instruction of the rewrite that is not in the original, tagged. Nothing new, no Programming line.
fix_blocks <- function(q) {
  new = purrr::discard(programming_parts(q$rewrite$programming), occurs_in, text = q$text)
  c(if (nzchar(q$summary)) list(blk_p(q$summary)), list(blk_p("Suggested wording", em = TRUE)),
    question_blocks(q$rewrite, original = q$text),
    purrr::map(new, function(x) blk_p(paste("Programming:", x), em = TRUE, changed = TRUE)))
}

# Its flags, one line each, "label: "quoted words". Why.", with the level as a small tag.
flag_blocks <- function(q)
  list(blk_list(purrr::map_chr(q$flags, function(fl) paste0(fl$label, ": \"", fl$quote, "\". ", fl$why)),
                tags = purrr::map_chr(q$flags, function(fl) paste(c(fl$level, if (!isTRUE(fl$found)) "quote not found in your text"), collapse = ", "))))

# Its Details: the question as pasted with the quoted words highlighted, the flags, and the rewrite's
#   programming text in full.
details_blocks <- function(q)
  c(list(blk_p(q$text, marks = purrr::map_chr(q$flags, "quote"))), flag_blocks(q),
    if (nzchar(q$rewrite$programming %||% "")) list(blk_p(paste("Programming:", q$rewrite$programming), em = TRUE)))

# The review as it is copied to Word: the bottom line, then each question with a fix flag, its header,
#   summary and suggested wording; with details, its flags too.
review_blocks <- function(sh, details = FALSE, verdict = NULL)
  c(list(blk_h("Bottom line", 2L)), purrr::map(bottom_line(sh), blk_p), verdict_blocks(sh, verdict),
    unlist(purrr::map(purrr::keep(sh$questions, function(q) question_chip(q) == "Fix"), function(q)
      c(list(blk_h(question_header(q), 3L)), fix_blocks(q), if (details) flag_blocks(q))), recursive = FALSE))

# "How this was produced": date, model, the groups of reflexes by the names the Methodology page
#   gives them with their versions, number of calls, seconds.
produced_lines <- function(files, calls, m = APP_MODEL, time = Sys.time(), dir = REFLEXES_DIR) {
  named = function(x) if (x %in% names(REFLEX_GROUP_NAMES)) REFLEX_GROUP_NAMES[[x]] else x
  versions = purrr::map_chr(files, function(x) paste0(named(x), " ", read_reflex_file(x, dir)$version))
  secs = sum(purrr::map_dbl(calls, function(x) as.numeric(x$seconds %||% 0)), na.rm = TRUE)
  # A turn of the team is more than one request: its record counts them, and a review's call is one.
  requests = sum(purrr::map_dbl(calls, function(x) as.numeric(x$requests %||% 1)))
  c(paste0("Date: ", format(time, "%Y-%m-%d %H:%M")), paste0("Model: ", m$id, " (", llm_host(m), ")"),
    paste0("Groups of AI reflexes and their versions: ", paste(versions, collapse = "; ")),
    paste0("Calls: ", requests), paste0("Seconds: ", round(secs)))
}


# ---- the drafted items, as the analyst has them -------------------------------------------

# state$items is the draft's items, each with every field (full_item()) and a uid, its place in the
#   draft, in the order shown; state$edits holds only what the analyst changed, by uid.
#   The page numbers the items and never shows a role's own ids, so a note that names an item by its
#   id (programming, changes, why) is rewritten to the number the analyst sees.
draft_items <- function(reply) {
  items = unname(reply$items %||% list())
  ids = purrr::map_chr(items, function(it) as.character(it$id %||% ""))
  at = which(nzchar(ids))
  numbered = function(x) {
    if (!is.character(x) || length(x) != 1L) return(x)
    purrr::reduce(at[order(-nchar(ids[at]))], function(txt, i)
      gsub(paste0("(?<![A-Za-z0-9_])\\Q", ids[i], "\\E(?![A-Za-z0-9_])"), paste("Question", i), txt, perl = TRUE), .init = x)
  }
  purrr::imap(items, function(it, i) {
    full = full_item(it)
    c(purrr::modify_at(full, intersect(c("programming", "changes", "why"), names(full)), numbered), list(uid = as.character(i)))
  })
}

item_remove <- function(items, uid) purrr::discard(items, function(it) identical(it$uid, uid))

option_text <- function(o) paste(unlist(o), collapse = " ")

# An item with the analyst's changes put on it: `intro`, `stem`, options and rows (new texts by
#   number). An option or a row whose text is cleared is taken out.
apply_edits <- function(it, ed) {
  if (is.null(ed)) return(it)
  get = function(k, old) ed[[k]] %||% old
  texts = function(xs, k) {
    now = purrr::imap_chr(purrr::map_chr(xs %||% list(), option_text), function(o, j) get(paste0(k, j), o))
    as.list(now[nzchar(trimws(now))])
  }
  it$intro = get("intro", it$intro)
  it$stem = get("stem", it$stem)
  it$options = texts(it$options, "o")
  it$rows = texts(it$rows, "r")
  it$parts = purrr::imap(it$parts, function(p, j) {
    k = paste0("p", j, "_")
    p$when = get(paste0(k, "when"), p$when %||% "")
    p$stem = get(paste0(k, "stem"), p$stem %||% "")
    p$options = texts(p$options, paste0(k, "o"))
    p
  })
  it
}

# Every text of an item the analyst can edit, by its box name: intro, stem, o1.., r1.. (rows), and for
#   part j pj_when, pj_stem, pj_o1..
item_fields <- function(it) {
  o = function(xs, k) purrr::set_names(purrr::map_chr(xs %||% list(), option_text), paste0(k, seq_along(xs %||% list())))
  c(intro = it$intro, stem = it$stem, o(it$options, "o"), o(it$rows, "r"),
    unlist(purrr::imap(it$parts, function(p, j) {
      k = paste0("p", j, "_")
      c(purrr::set_names(c(p$when %||% "", p$stem %||% ""), paste0(k, c("when", "stem"))), o(p$options, paste0(k, "o")))
    })))
}

# The box ids on the page, and what the analyst changed in them: get(id) gives what is in a box. An
#   item's edits are its changed fields, by box name.
edit_input_id <- function(uid, ...) paste(c("ed", uid, ...), collapse = "_")

edits_from_inputs <- function(items, get)
  purrr::compact(purrr::set_names(purrr::map(items, function(it) {
    now = purrr::imap(item_fields(it), function(old, k) { v = get(edit_input_id(it$uid, k)); if (!is.null(v) && !identical(v, old)) v })
    now = purrr::compact(now)
    if (length(now)) now
  }), purrr::map_chr(items, "uid")))

final_items <- function(items, edits)
  purrr::map(items, function(it) c(apply_edits(it, edits[[it$uid]]), list(edited = !is.null(edits[[it$uid]]))))

WRITE_NOTICE <- paste("Drafted by an AI assistant in a postdoc role, then checked and edited by one in a faculty reviewer",
                      "role, against written criteria. Not a pretest.")
WRITE_NOTICE_UNEDITED <- paste("Drafted by an AI assistant in a postdoc role against written criteria. The faculty reviewer's",
                               "edit is not in these items. Not a pretest.")
write_notice <- function(w) if (identical(w$refine$status, "ok")) WRITE_NOTICE else WRITE_NOTICE_UNEDITED

# How the faculty reviewer's second look ended. Agreement is about the edit, never about a question.
VERDICT_LINES <- c(
  agreed = "The faculty reviewer agreed that this edit may be shown.",
  revised = "The faculty reviewer agreed after one revision by the postdoc.",
  disagreed = paste("The faculty reviewer does not agree: these are the postdoc's draft, not edited.",
                    "Each objection is beside its item."),
  none = "The faculty reviewer gave no verdict. This is not an approval.")

# The same for a review. Agreement is about the review, never about a question.
REVIEW_VERDICT_LINES <- c(
  agreed = "The faculty reviewer agreed that this review may be shown.",
  revised = "The faculty reviewer agreed after one revision by the postdoc.",
  disagreed = "The faculty reviewer does not agree with all of this review. Each objection is beside its question.",
  none = "The faculty reviewer gave no verdict. This is not an approval.")

# The line of a result, with why when there is one; NULL when the reviewer was not asked. With no
#   verdict, any objections held are the first check's, made before the revision that is shown.
verdict_line <- function(v) if (!is.null(v)) {
  review = identical(v$job, "evaluate")
  paste(c((if (review) REVIEW_VERDICT_LINES else VERDICT_LINES)[[v$outcome]], v$why,
          if (v$outcome == "none" && length(v$issues))
            paste("What it objected to in the first", if (review) "review is beside each question." else "draft is beside each item.")),
        collapse = " ")
}

# A reviewer may name a rule by its id ("plain_words"); the analyst reads its name, as on the
#   Methodology page. Only ids of more than one word are looked for, since a one-word id is also a word.
plain_ids <- function(x, dir = REFLEXES_DIR) {
  rx = unlist(purrr::map(REFLEX_FILES, function(f) unname(read_reflex_file(f, dir)$reflexes)), recursive = FALSE)
  rx = purrr::keep(rx, function(r) grepl("_", r$id, fixed = TRUE))
  rx = rx[order(-nchar(purrr::map_chr(rx, "id")))]
  purrr::reduce(rx, function(s, r)
    gsub(paste0("\\b\\Q", r$id, "\\E\\b"), paste0("\"", gsub("\\", "", reflex_name(r), fixed = TRUE), "\""), s, perl = TRUE, ignore.case = TRUE),
    .init = x)
}

# The objections of a result as lines, by the item's position in the draft (its uid), or by the
#   question's position in a review ("0" for the questionnaire as a whole).
objections_of <- function(v) {
  lead = if (!identical(v$outcome, "none")) "The faculty reviewer does not agree:"
         else paste("The faculty reviewer objected to the first", if (identical(v$job, "evaluate")) "review:" else "draft:")
  lines = purrr::map_chr(v$issues %||% list(), function(x) paste(lead, plain_ids(x$problem)))
  split(lines, purrr::map_chr(v$issues %||% list(), function(x) as.character(x$item %||% x$question)))
}

# How a review's second look ended, and every objection held, each under the question it is about.
verdict_blocks <- function(sh, v) {
  if (is.null(v)) return(list())
  objections = objections_of(v)
  about = function(k) {
    q = purrr::detect(sh$questions, function(q) as.character(q$pos) == k)
    if (is.null(q)) "The questionnaire as a whole" else question_header(q)
  }
  lines = unlist(purrr::imap(objections, function(x, k) paste0(about(k), ". ", x)), use.names = FALSE)
  c(list(blk_p(verdict_line(v))), if (length(lines)) list(blk_list(lines)))
}

# What an open question collects, in plain words; a part's lead ("If Yes:").
answer_line <- function(open_format) paste("Answer:", open_format)
part_lead <- function(when) {
  w = trimws(when %||% "")
  if (!nzchar(w)) return("")
  w = paste0(toupper(substr(w, 1, 1)), substring(w, 2))
  if (grepl("[:.]$", w)) w else paste0(w, ":")
}

# A filter part, asked before the item: its `when` says "before the item".
is_before <- function(p) grepl("^\\s*before the item", p$when %||% "", ignore.case = TRUE)

# One part as blocks, indented: its lead and stem, then its options or answer format.
part_blocks <- function(p) {
  opts = purrr::map_chr(p$options %||% list(), option_text)
  c(list(blk_p(trimws(paste(part_lead(p$when), p$stem)), indent = TRUE)),
    if (length(opts)) list(blk_list(opts, indent = TRUE))
    else if (nzchar(p$open_format %||% "")) list(blk_p(answer_line(p$open_format), indent = TRUE)))
}

# One question laid out the way it is asked, for both tabs: any filter asked before it (indented), the
#   intro (left out when it is or holds the stem), the stem in bold, the options one per line, the
#   rows one per line under a small "Items" lead, what an open question collects, then the other
#   parts, indented. The programming text is not on it. With the original question as pasted, a
#   line of the intro, stem, options or rows that is not in it is tagged as changed.
question_blocks <- function(q, original = NULL) {
  texts = function(x) purrr::map_chr(x %||% list(), option_text)
  changed = function(x) if (is.null(original)) rep(FALSE, length(x)) else !purrr::map_lgl(x, occurs_in, text = original)
  opts = texts(q$options)
  rows = texts(q$rows)
  intro = q$intro %||% ""
  if (nzchar(intro) && grepl(evidence_quote(q$stem), evidence_quote(intro), fixed = TRUE)) intro = ""
  before = purrr::map_lgl(q$parts %||% list(), is_before)
  c(unlist(purrr::map(q$parts[before], part_blocks), recursive = FALSE),
    if (nzchar(intro)) list(blk_p(intro, changed = changed(intro))),
    list(blk_p(q$stem, strong = TRUE, changed = changed(q$stem))),
    if (length(opts)) list(blk_list(opts, changed = changed(opts))),
    if (length(rows)) list(blk_p("Items", em = TRUE), blk_list(rows, changed = changed(rows))),
    if (!length(opts) && nzchar(q$open_format %||% "")) list(blk_p(answer_line(q$open_format))),
    unlist(purrr::map(q$parts[!before], part_blocks), recursive = FALSE))
}

# The final questions as blocks, under the one sentence and how the faculty reviewer's look ended:
#   each with its domain, its card and any objection to it; then "Before you field these" when
#   anything was left for the analyst. objections: a line per uid (objections_of()).
draft_blocks <- function(chosen, needs = list(), notice = WRITE_NOTICE, verdict = NULL, objections = list())
  c(list(blk_p(notice, em = TRUE)), if (length(verdict)) list(blk_p(verdict)),
    unlist(purrr::imap(chosen, function(it, i)
      c(list(blk_h(paste("Question", i), 3L)), if (nzchar(it$domain)) list(blk_p(it$domain, em = TRUE)), question_blocks(it),
        purrr::map(objections[[it$uid %||% ""]], blk_p))),
      recursive = FALSE),
    if (length(needs)) list(blk_h("Before you field these", 2L), blk_list(purrr::map_chr(needs, option_text))))


# ---- the report ---------------------------------------------------------------------------------

QUESTIONR_VERSION <- "0.11"


# ==== drawing ======================================================================================

# ---- shared pieces -------------------------------------------------------------------

# A message for the page, never a stack trace. Long endpoint messages are cut.
plain_message <- function(e) substr(conditionMessage(e), 1, 600)

# A part with nothing to show yet (req() stopped it) stays empty: that is not a failure to draw it.
safe_ui <- function(expr)
  tryCatch(expr, error = function(e)
    if (inherits(e, "shiny.silent.error")) stop(e) else warn_box(tags$strong("This part could not be drawn. "), plain_message(e)))

# The drafting tasks, as the kind of item offers them.
DRAFT_TASKS <- names(purrr::keep(TASKS, function(t) t$kind == "draft"))


# ---- drawing a result -------------------------------------------------------------------------

# A button that sets one input of a module to a value when it is pressed.
set_button <- function(label, input, value, ns, class = "btn btn-sm btn-outline-secondary")
  tags$button(type = "button", class = class, label,
              onclick = sprintf("Shiny.setInputValue('%s', '%s', {priority: 'event'})", ns(input), value))

# The review page, top to bottom: the bottom line; one row per question in pasted order, its header
#   and chip (a question with a fix flag open on its summary and suggested wording, one with only
#   points to consider closed on its summary, each with a closed Details; a question with no flag one
#   line); and, closed, how it was produced. A part that did not come back is said, with a button to
#   run it again.
review_page <- function(rv, ns) {
  sh = shape_review(rv)
  failed = which(!purrr::map_lgl(rv$batches, function(b) identical(b$status, "ok")))
  objections = objections_of(rv$verdict)
  said = function(k) purrr::map(objections[[k]], warn_box)
  row = function(q) {
    at = as.character(q$pos)
    chip = question_chip(q)
    head = tagList(tags$span(class = "fw-semibold me-2", question_header(q)), tags$span(class = paste("badge", CHIP_CLASS[[chip]]), chip))
    if (!length(q$flags)) return(tags$div(class = "border-bottom py-1", head, said(at)))
    tags$details(class = "border-bottom py-1", open = if (chip == "Fix" || length(objections[[at]])) NA, tags$summary(head),
                 tags$div(class = "ms-3 mt-2", said(at),
                          doc_html(if (chip == "Fix") fix_blocks(q) else if (nzchar(q$summary)) list(blk_p(q$summary))),
                          tags$details(class = "mb-2", tags$summary(class = "small", "Details"), doc_html(details_blocks(q)))))
  }
  tagList(
    if (length(failed)) warn_box(
      tags$strong("Part of the review did not come back. "), "Its questions are marked as not reviewed, not as clear.",
      tags$ul(class = "mb-0", purrr::map(failed, function(i) tags$li(
        rv$batches[[i]]$error, " ", set_button("Run this part again", "rerun", i, ns, "btn btn-sm btn-primary"))))),
    if (!is.null(rv$verdict))
      if (rv$verdict$outcome %in% c("agreed", "revised")) tags$p(tags$em(verdict_line(rv$verdict)))
      else warn_box(verdict_line(rv$verdict)),
    tags$h4("Bottom line"), purrr::map(bottom_line(sh), tags$p), said("0"),
    tags$div(class = "qr-rows", purrr::map(sh$questions, row)))
}

# The models are those the calls record; APP_MODEL names the endpoint.
produced_panel <- function(files, calls) {
  models = unique(unlist(purrr::map(calls, "model")))
  used = utils::modifyList(APP_MODEL, list(id = paste(models %||% APP_MODEL$id, collapse = ", ")))
  tags$details(class = "mt-3", tags$summary("How this was produced"),
               tags$ul(class = "small", purrr::map(produced_lines(files, calls, used), tags$li)))
}

# Copy for Word, at the bottom of a result. What is copied is the blocks drawn black on white in a box
#   off the screen, because a browser copies the colours it shows. key names the result ("ev" or
#   "wr"): the box is word_<key>. extra goes above the button (the review's "Include details"). The
#   one download, the report, is below the results (R/tool_questionr.R).
copy_and_log <- function(blocks, ns, key, secrets = character(0), extra = NULL)
  tagList(
    extra,
    tags$div(id = ns(paste0("word_", key)), class = "qr-word", style = "position:absolute; left:-10000px; top:0; width:700px;",
             HTML(scrub_secrets(paste(as.character(doc_html(blocks)), collapse = "\n"), secrets))),
    tags$p(class = "mt-4",
           tags$button(type = "button", class = "btn btn-sm btn-primary me-2", "Copy for Word",
                       onclick = sprintf(paste0(
                         "var el=document.getElementById('%s'); var ok=false; try{var r=document.createRange(); ",
                         "r.selectNodeContents(el); var s=window.getSelection(); s.removeAllRanges(); s.addRange(r); ",
                         "ok=document.execCommand('copy'); s.removeAllRanges();}catch(e){} ",
                         "this.nextElementSibling.textContent= ok ? ' Copied.' : ' Not copied: your browser blocked it.';"), ns(paste0("word_", key)))),
           tags$span(class = "small me-3")))

# One final question, numbered i: its domain, then the card of question_blocks() in boxes that can be
#   edited (the stem's in bold); then, closed, its Details; and the button that takes it out. ed is
#   what was changed before; checks the labels of the criteria the faculty reviewer applied.
item_card <- function(it, i, ns, ed = NULL, checks = character(0), objections = character(0)) {
  id = function(k) ns(edit_input_id(it$uid, k))
  area = function(k, value, style = NULL)
    tagAppendAttributes(textAreaInput(id(k), NULL, value = ed[[k]] %||% value, width = "100%", resize = "vertical",
                                      rows = max(1L, ceiling(nchar(value) / 90))), style = style, .cssSelector = "textarea")
  boxes = function(xs, k) purrr::imap(purrr::map_chr(xs %||% list(), option_text), function(o, j)
    textInput(id(paste0(k, j)), NULL, value = ed[[paste0(k, j)]] %||% o, width = "100%"))
  answer_ui = function(q, k)
    tagList(boxes(q$options, paste0(k, "o")),
            if (length(q$rows)) tagList(tags$p(class = "small text-muted mb-1", tags$em("Items")), boxes(q$rows, "r")),
            if (!length(q$options) && nzchar(q$open_format %||% "")) tags$p(class = "mb-1", answer_line(q$open_format)))
  part_ui = function(p, j) {
    k = paste0("p", j, "_")
    tags$div(style = "margin-left: 2em;",
             textInput(id(paste0(k, "when")), NULL, value = ed[[paste0(k, "when")]] %||% (p$when %||% ""), width = "100%"),
             area(paste0(k, "stem"), p$stem %||% ""), answer_ui(p, k))
  }
  before = purrr::map_lgl(it$parts, is_before)
  tags$div(class = "card mb-2", tags$div(
    class = "card-body py-2",
    tags$h6(class = "mb-0", paste("Question", i)),
    if (nzchar(it$domain)) tags$p(class = "small text-muted mb-1", tags$em(it$domain)),
    purrr::map(which(before), function(j) part_ui(it$parts[[j]], j)),
    if (nzchar(it$intro)) area("intro", it$intro),
    area("stem", it$stem, style = "font-weight: 600;"),
    answer_ui(it, ""),
    purrr::map(which(!before), function(j) part_ui(it$parts[[j]], j)),
    purrr::map(objections, warn_box),
    item_details(it, checks),
    set_button("Remove", "remove", it$uid, ns)))
}

# An item's Details, closed: its programming line, what the faculty reviewer changed, and the criteria applied.
item_details <- function(it, checks = character(0)) {
  lines = c(if (nzchar(it$programming)) paste("Programming:", it$programming),
            if (nzchar(it$changes)) paste("What the faculty reviewer changed:", it$changes),
            if (length(checks)) paste("Criteria applied:", paste(checks, collapse = "; ")))
  if (length(lines))
    tags$details(class = "mb-2", tags$summary(class = "small", "Details"),
                 tags$ul(class = "small text-muted mb-1", purrr::map(lines, tags$li)))
}

# "How these were written", closed: the model behind each pass, and what the items leave out.
written_panel <- function(w) {
  edited = identical(w$refine$status, "ok")
  not_covered = unlist(final_reply(w)$not_covered)
  tags$details(class = "mt-3", tags$summary("How these were written"),
    tags$ul(class = "small",
      tags$li(paste0("Drafted by ", w$draft$model, " as the postdoc",
                     if (edited) paste0("; edited by ", w$refine$model, " as the faculty reviewer") else "; not edited", ".")),
      if (length(not_covered)) tags$li(paste("Not covered:", paste(not_covered, collapse = "; ")))))
}
