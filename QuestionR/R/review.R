# review.R for QuestionR
# What R checks and builds for itself, and what happens in each task, with no Shiny in it: the
#   shape and limits of every reply, the questions and parts of a pasted questionnaire, the quote
#   check, the review as the analyst is shown it down to its bottom line; then the flows (a review
#   in parts, a draft and its edit) and the run log. A screen calls these and draws what they return,
#   so every flow runs in a test without a browser. Function definitions and constants only.


# ==== checks: replies, questions, the bottom line =================================================

# ---- reply schemas ---------------------------------------------------------------

# What a reply must hold, per kind of call: fields (top-level field -> type), each (for a list of
#   objects, field -> type), rules (REPLY_RULES run once the shape is right). Types: text (non-empty),
#   string, list, object (null when missing), id (a label or a number); a trailing "?" lets a field
#   be missing.
REPLY_SCHEMAS <- list(
  draft = list(
    fields = c(items = "list", not_covered = "list?", needs_from_analyst = "list?"),
    each = list(items = c(id = "text", domain = "text", intro = "string?", stem = "text", options = "list?",
                          open_format = "string?", rows = "list?", parts = "list?", programming = "string?", why = "string?")),
    rules = c("item_count", "options_or_open", "item_limits")),
  refine = list(
    fields = c(items = "list", not_covered = "list?", needs_from_analyst = "list?"),
    each = list(items = c(id = "text", domain = "string?", intro = "string?", stem = "text", options = "list?",
                          open_format = "string?", rows = "list?", parts = "list?", programming = "string?", changes = "string?")),
    rules = c("item_count", "options_or_open", "item_limits")),
  items = list(
    fields = c(items = "list"),
    each = list(items = c(id = "id", flags = "list", summary = "string", rewrite = "object?")),
    rules = c("question_count", "flags_valid", "rewrites_valid")),
  instrument = list(
    fields = c(instrument = "list"),
    each = list(instrument = c(check = "text", stage = "text", level = "text", questions = "list", why = "text")),
    rules = c("instrument_valid")))

# The limits R holds a review to. MAX_FLAGS is a guard against a runaway reply, not a target.
MAX_FLAGS <- 8L
MAX_WHY_WORDS <- 30L
MAX_SUMMARY_WORDS <- 45L
MAX_CHANGES_WORDS <- 20L
MAX_INSTRUMENT_FLAGS <- 3L
STAGES <- c("comprehension", "retrieval", "judgment", "reporting")
LEVELS <- c("fix", "consider")

TYPE_WORDS <- c(text = "a non-empty string", string = "a string", list = "a list", object = "an object or null",
                id = "a question label or number")

# What a rewrite must hold: a stem, and options or an open_format (REPLY_RULES$rewrites_valid).
REWRITE_FIELDS <- c(intro = "string?", stem = "text", options = "list?", rows = "list?", open_format = "string?",
                    programming = "string?")

type_ok <- function(x, type) {
  if (is.null(x)) return(endsWith(type, "?"))
  switch(sub("?", "", type, fixed = TRUE),
         text = is.character(x) && length(x) == 1L && !is.na(x) && nzchar(trimws(x)),
         string = is.character(x) && length(x) == 1L && !is.na(x),
         list = is.list(x),
         object = is.list(x) && (!length(x) || !is.null(names(x))),
         id = (is.character(x) && length(x) == 1L && !is.na(x) && nzchar(trimws(x))) ||
           (is.numeric(x) && length(x) == 1L && !is.na(x)),
         FALSE)
}

# The problems with one object against a field -> type spec, as sentences.
field_problems <- function(obj, spec, where = "") {
  if (!is.list(obj)) return(paste0(where, "is not a JSON object"))
  bad = purrr::keep(names(spec), function(k) !type_ok(obj[[k]], spec[[k]]))
  purrr::map_chr(bad, function(k)
    paste0(where, "'", k, "' ", if (is.null(obj[[k]])) "is missing"
           else paste0("must be ", TYPE_WORDS[[sub("?", "", spec[[k]], fixed = TRUE)]])))
}

n_words <- function(x) length(strsplit(trimws(x), "\\s+")[[1]])

# What is wrong with one flag, as sentences. checks is the ids of the CHECKLIST sent;
#   quoted says whether the flag cites words ("quote") or questions ("questions").
flag_problems <- function(fl, checks, where, quoted = TRUE) {
  if (!is.list(fl)) return(paste0(where, "is not a JSON object"))
  txt = function(k) if (type_ok(fl[[k]], "text")) trimws(fl[[k]]) else ""
  c(if (!txt("check") %in% checks) paste0(where, "cites the check '", txt("check"), "', which is not in the CHECKLIST"),
    if (!tolower(txt("stage")) %in% STAGES) paste0(where, "has the stage '", txt("stage"), "'; it must be one of ", paste(STAGES, collapse = ", ")),
    if (!tolower(txt("level")) %in% LEVELS) paste0(where, "has the level '", txt("level"), "'; it must be fix or consider"),
    if (quoted && !nzchar(txt("quote"))) paste0(where, "has no quote"),
    if (!quoted && !length(fl$questions)) paste0(where, "names no question"),
    if (!nzchar(txt("why"))) paste0(where, "has no why")
    else if (n_words(txt("why")) > MAX_WHY_WORDS) paste0(where, "has a why of ", n_words(txt("why")), " words; keep it to 25"))
}

# Checks that need more than a field's type. Each takes the parsed reply and the extra
#   arguments reply_validator() was given, and returns NULL or sentences.
REPLY_RULES <- list(
  # Exactly the number asked for.
  item_count = function(obj, n_items = NULL, ...) {
    n = length(obj$items)
    if (!is.null(n_items) && n != n_items)
      paste0("The reply holds ", n, if (n == 1L) " item" else " items", "; ", n_items, " ",
             if (n_items == 1L) "was" else "were", " asked for.")
  },
  # An item is closed (it has options) or open (it says what is entered).
  options_or_open = function(obj, ...) {
    bad = purrr::keep(obj$items, function(it) !length(it$options) && !type_ok(it$open_format, "text"))
    if (length(bad))
      paste0("Item ", paste(purrr::map_chr(bad, function(it) it$id %||% "?"), collapse = ", "),
             " has neither options nor an open_format.")
  },
  # At most three things asked of the analyst, one line of programming, every part an object with a
  #   stem, and a draft's why at most 30 words or a refine's changes at most 20.
  item_limits = function(obj, ...)
    c(if (length(obj$needs_from_analyst) > 3L) paste0("needs_from_analyst has ", length(obj$needs_from_analyst), " entries; the limit is 3"),
      unlist(purrr::imap(obj$items, function(it, i)
        c(if (type_ok(it$why, "text") && n_words(it$why) > MAX_WHY_WORDS) paste0("Item ", i, " has a why of ", n_words(it$why), " words; keep it to 25"),
          if (type_ok(it$changes, "text") && n_words(it$changes) > MAX_CHANGES_WORDS)
            paste0("Item ", i, " has changes of ", n_words(it$changes), " words; keep it to 15"),
          if (type_ok(it$programming, "text") && grepl("\n", it$programming, fixed = TRUE))
            paste0("Item ", i, " has more than one line of programming"),
          purrr::discard(purrr::imap_chr(it$parts %||% list(), function(p, j)
            if (!is.list(p) || !type_ok(p$stem, "text")) paste0("Item ", i, " part ", j, " has no stem") else NA_character_), is.na))))),
  # One entry per question of the part, so a question the model skipped is never shown as clear.
  question_count = function(obj, n_questions = NULL, ...) {
    n = length(obj$items)
    if (!is.null(n_questions) && n != n_questions)
      paste0("The reply reviews ", n, " questions; this part has ", n_questions, ". Give one entry per question, in order.")
  },
  flags_valid = function(obj, checks = character(0), ...)
    unlist(purrr::imap(obj$items, function(it, i) {
      where = paste0("Question ", i, " ")
      c(if (length(it$flags) > MAX_FLAGS) paste0(where, "has ", length(it$flags), " flags; the limit is ", MAX_FLAGS),
        unlist(purrr::imap(it$flags, function(fl, j) flag_problems(fl, checks, paste0(where, "flag ", j, " ")))))
    })),
  # A summary of at most 45 words (well over the 20 asked for, so a long one never costs a repeat
  #   call); a rewrite that is a question (a stem, and options or an open format); and a rewrite for
  #   every question with a fix flag.
  rewrites_valid = function(obj, ...)
    unlist(purrr::imap(obj$items, function(it, i) {
      where = paste0("Question ", i, " ")
      rw = it$rewrite
      fix = any(purrr::map_lgl(it$flags, function(fl) is.list(fl) && identical(tolower(paste(unlist(fl$level), collapse = "")), "fix")))
      c(if (type_ok(it$summary, "text") && n_words(it$summary) > MAX_SUMMARY_WORDS)
          paste0(where, "has a summary of ", n_words(it$summary), " words; keep it to 20"),
        if (fix && is.null(rw)) paste0(where, "has a fix flag and no rewrite"),
        if (is.list(rw)) c(field_problems(rw, REWRITE_FIELDS, paste0(where, "rewrite: ")),
                           if (!length(rw$options) && !type_ok(rw$open_format, "text"))
                             paste0(where, "rewrite has neither options nor an open_format")))
    })),
  instrument_valid = function(obj, checks = character(0), ...)
    c(if (length(obj$instrument) > MAX_INSTRUMENT_FLAGS)
        paste0("The reply gives ", length(obj$instrument), " points about the whole; the limit is ", MAX_INSTRUMENT_FLAGS),
      unlist(purrr::imap(obj$instrument, function(fl, j) flag_problems(fl, checks, paste0("Point ", j, " "), quoted = FALSE)))))

# A validator for qr_json(): stops with a readable sentence when the reply is not what the
#   format asks for. Extra arguments go to the rules. A reply that fails is a failed attempt, so
#   it is retried, and the sentence is what the analyst reads if every attempt fails.
reply_validator <- function(format, ...) {
  spec = REPLY_SCHEMAS[[format]]
  if (is.null(spec)) stop("There is no reply schema called '", format, "'.", call. = FALSE)
  extra = list(...)
  function(obj) {
    if (!is.list(obj)) stop("The reply is not what was asked for: it is not a JSON object.", call. = FALSE)
    problems = c(field_problems(obj, spec$fields),
                 unlist(purrr::imap(spec$each, function(el_spec, field)
                   if (is.list(obj[[field]])) unlist(purrr::imap(obj[[field]], function(el, i)
                     field_problems(el, el_spec, paste0(field, " ", i, ": ")))))))
    if (length(problems))
      stop("The reply is not what was asked for: ", paste(utils::head(problems, 4), collapse = "; "), ".", call. = FALSE)
    said = unlist(purrr::map(spec$rules, function(r) do.call(REPLY_RULES[[r]], c(list(obj), extra))))
    if (length(said)) stop(paste(utils::head(said, 4), collapse = ". "), ".", call. = FALSE)
    invisible(obj)
  }
}


# ---- an item, read with defaults ---------------------------------------------------

ITEM_DEFAULTS <- list(id = "", domain = "", intro = "", stem = "", options = list(), rows = list(), open_format = "",
                      parts = list(), programming = "", why = "", changes = "")

# One item with every field present, so a screen never meets a missing one.
full_item <- function(it) purrr::imap(ITEM_DEFAULTS, function(d, k) it[[k]] %||% d)


# ---- a pasted questionnaire, as questions and parts ----------------------------------

# A line that starts a question: Q1. 1. 1) A1 (with an optional letter after the number).
QUESTION_LABEL <- "^\\s*(Q[0-9]+[a-z]?[.):]?|[0-9]+[a-z]?[.)]|[A-Z][0-9]+[a-z]?[.):]?)(\\s|$)"

# The questions of a pasted text: split on blank lines; a text with no blank line between
#   questions is split on the lines that start with a question label. A text that gives one
#   question either way is one question.
split_questions <- function(text) {
  txt = trimws(gsub("\r\n?", "\n", text))
  blocks = trimws(strsplit(txt, "\n[ \t]*\n\\s*", perl = TRUE)[[1]])
  if (length(blocks) > 1L) return(blocks)
  lines = strsplit(txt, "\n", fixed = TRUE)[[1]]
  starts = grepl(QUESTION_LABEL, lines, perl = TRUE)
  if (sum(starts) < 2L || !starts[[1]]) return(txt)
  unname(purrr::map_chr(split(lines, cumsum(starts)), function(l) trimws(paste(l, collapse = "\n"))))
}

# A question's own label when it starts with one (Q3, 12, A1), or its position.
question_id <- function(text, position) {
  m = regmatches(text, regexpr(QUESTION_LABEL, text, perl = TRUE))
  if (length(m)) sub("[.):]$", "", trimws(m)) else as.character(position)
}

# The calls a review of this text takes: the questions packed, in order, into parts of at most
#   max_questions questions and max_chars characters, one "items" call each; then, when there is
#   more than one question, one "instrument" call on the whole text. Each is list(kind, k, n,
#   first, ids, questions, text). A question longer than max_chars stops, since it is never cut.
review_plan <- function(text, max_questions = APP_BATCH_QUESTIONS, max_chars = APP_BATCH_CHARS) {
  qs = split_questions(text)
  long = which(nchar(qs) > max_chars)
  if (length(long))
    stop("Question ", long[[1]], " is ", format(nchar(qs[[long[[1]]]]), big.mark = ","), " characters, over the ",
         format(max_chars, big.mark = ","), " one call takes, and a question is never cut. Leave a blank line ",
         "between questions. It starts: \"", substr(qs[[long[[1]]]], 1, 60), "\".", call. = FALSE)
  starts = purrr::reduce(seq_along(qs), function(acc, i) {
    open = acc$start[length(acc$start)]
    if (length(acc$start) && i - open < max_questions && acc$chars + nchar(qs[[i]]) + 2L <= max_chars)
      list(start = acc$start, chars = acc$chars + nchar(qs[[i]]) + 2L)
    else list(start = c(acc$start, i), chars = nchar(qs[[i]]))
  }, .init = list(start = integer(0), chars = 0L))$start
  ids = purrr::imap_chr(qs, question_id)
  ends = c(starts[-1] - 1L, length(qs))
  n = length(starts)
  parts = purrr::map(seq_len(n), function(k) {
    at = starts[[k]]:ends[[k]]
    list(kind = "items", k = k, n = n, first = starts[[k]], ids = ids[at], questions = qs[at],
         text = paste(qs[at], collapse = "\n\n"))
  })
  c(parts, if (length(qs) > 1L)
    list(list(kind = "instrument", k = n + 1L, n = n, first = 1L, ids = ids, questions = qs,
              text = paste(qs, collapse = "\n\n"))))
}


# ---- the quote check -------------------------------------------------------------

# Curly quotes and dashes made plain, and runs of space made one, so a quote copied faithfully
#   is found whatever the typography. Quote marks around the whole of a quote are dropped.
normalise_quote <- function(x) {
  x = paste(unlist(x %||% ""), collapse = " ")
  x = gsub("[\u2018\u2019\u201a\u2032]", "'", x)
  x = gsub("[\u201c\u201d\u201e\u2033]", "\"", x)
  x = gsub("[\u2013\u2014]", "-", x)
  tolower(trimws(gsub("\\s+", " ", x)))
}
evidence_quote <- function(x) trimws(gsub("^[\"']+|[\"']+$", "", normalise_quote(x)))

# Whether a flag's quote is in the text it is about. A flag whose quote is not found is shown with
#   a mark, never dropped.
quote_found <- function(quote, text) {
  q = evidence_quote(quote)
  nzchar(q) && grepl(q, normalise_quote(text), fixed = TRUE)
}

# A programming text as its instructions: each [bracketed] one, then what is left outside brackets.
programming_parts <- function(x) {
  rest = trimws(gsub("\\s+", " ", gsub("\\[[^]]*\\]", " ", x %||% "")))
  c(regmatches(x %||% "", gregexpr("\\[[^]]*\\]", x %||% ""))[[1]], if (nzchar(rest)) rest)
}

# Whether a line of a rewrite occurs word for word in the question as pasted, after the same
#   normalising, as whole words (an option "No" is not found in "Not").
occurs_in <- function(x, text) {
  q = evidence_quote(x)
  !nzchar(q) || grepl(paste0("(^|[^[:alnum:]])", gsub("([][{}()+*^$|\\\\?.])", "\\\\\\1", q), "($|[^[:alnum:]])"),
                      normalise_quote(text), perl = TRUE)
}


# ---- the review, as the analyst is shown it -------------------------------------------

# The plain-language name of a check: its Label in the reflex file, else its id in words.
check_label <- function(id, labels = check_labels()) {
  l = labels[id]
  ifelse(is.na(l), gsub("_", " ", id), l)
}

# The review, shaped from run_review()'s result: per question its id (its label, or its position),
#   pos (its position in the questionnaire), text as pasted, flags (check, label, stage, level,
#   quote, why, found), summary, rewrite (a full item, or NULL when it has no fix flag), and whether
#   it was reviewed at all (a part that did not come back leaves its questions unreviewed, never
#   clear); and the flags about the instrument as a whole.
shape_review <- function(rv, labels = check_labels()) {
  flag = function(fl, text = NULL) {
    s = function(k) trimws(paste(unlist(fl[[k]] %||% ""), collapse = " "))
    c(list(check = s("check"), label = unname(check_label(s("check"), labels)), stage = tolower(s("stage")),
           level = tolower(s("level")), why = s("why")),
      if (is.null(text)) list(questions = as.character(unlist(fl$questions)))
      else list(quote = s("quote"), found = quote_found(s("quote"), text)))
  }
  items = purrr::keep(rv$batches %||% list(), function(b) identical(b$kind, "items"))
  questions = unlist(purrr::map(items, function(b) purrr::imap(b$questions, function(text, j) {
    it = if (identical(b$status, "ok")) b$reply$items[[j]]
    flags = purrr::map(it$flags %||% list(), function(fl) flag(fl, text))
    fix = any(purrr::map_chr(flags, "level") == "fix")
    list(id = b$ids[[j]], pos = b$first + j - 1L, text = text, reviewed = !is.null(it), flags = flags,
         summary = trimws(paste(unlist(it$summary %||% ""), collapse = " ")),
         rewrite = if (fix && is.list(it$rewrite)) full_item(it$rewrite))
  })), recursive = FALSE)
  inst = purrr::detect(rv$batches %||% list(), function(b) identical(b$kind, "instrument") && identical(b$status, "ok"))
  list(questions = questions %||% list(),
       instrument = purrr::map(inst$reply$instrument %||% list(), function(fl) flag(fl)))
}

n_level <- function(q, level) sum(purrr::map_chr(q$flags, "level") == level)

# A label inside a sentence: its first letter in lower case.
lc1 <- function(x) paste0(tolower(substr(x, 1, 1)), substring(x, 2))

# "1", "1 and 2", "1, 2 and 3".
and_list <- function(x)
  if (length(x) < 2L) paste(x) else paste(paste(utils::head(x, -1L), collapse = ", "), "and", utils::tail(x, 1L))

# "a (3), b (2), c (1)": the top three labels with their counts, most first, ties in order of first
#   appearance (the pasted order).
count_phrase <- function(x, top = 3L) {
  x = lc1(x)
  t = table(factor(x, levels = unique(x)))
  t = utils::head(t[order(-t, seq_along(t))], top)
  paste0(names(t), " (", as.integer(t), ")", collapse = ", ")
}

# The bottom line, built from the flags with no model call, two lines at most: how many questions need
#   a fix and how many more have points to consider, with the three most common faults; then, when
#   the call on the whole returned flags, one sentence each (at most 3), naming questions by position.
bottom_line <- function(sh) {
  qs = purrr::keep(sh$questions, function(q) q$reviewed)
  fix = purrr::keep(qs, function(q) n_level(q, "fix") > 0L)
  more = sum(purrr::map_lgl(qs, function(q) n_level(q, "fix") == 0L && length(q$flags) > 0L))
  labels = unlist(purrr::map(fix, function(q) purrr::map_chr(purrr::keep(q$flags, function(fl) fl$level == "fix"), "label")))
  ids = purrr::map_chr(sh$questions, "id")
  where = function(x) {
    at = match(x, ids)
    at = c(sort(unique(at[!is.na(at)])), x[is.na(at)])
    paste0(if (length(at) == 1L) "Question " else "Questions ", and_list(at), ": ")
  }
  n_of = if (length(fix)) paste0(length(fix), " of ", length(qs)) else paste("None of", length(qs))
  c(paste0(n_of, if (length(qs) == 1L) " question" else " questions", if (max(length(fix), (!length(fix)) * length(qs)) == 1L) " needs" else " need", " a fix",
           if (more) paste0("; ", more, if (length(fix)) " more", if (more == 1L) " has a point" else " have points", " to consider"),
           ".", if (length(labels)) paste0(" Most common: ", count_phrase(labels), ".")),
    if (length(sh$instrument)) paste(purrr::map_chr(utils::head(sh$instrument, 3L), function(fl)
      if (length(fl$questions)) paste0(where(fl$questions), lc1(fl$label), ".") else paste0(fl$label, ".")), collapse = " "))
}


# ==== flows: what happens in each task =============================================================

# A model is reached only through ask(user, m, system_prompt, max_tokens, validate), which returns
#   the parsed reply or qr_json()'s result, or ask_all(requests), a list of those with an error in
#   place of a failed one; tests hand in fakes. A key is never looked up here.


# ---- one call, as a record ------------------------------------------------------------

is_llm_result <- function(x) is.list(x) && all(c("obj", "raw") %in% names(x))
as_reply <- function(x) if (is_llm_result(x)) x$obj else x

# What one call came to: ok with its reply, or failed with the reason (a reply cut off at the
#   ceiling says what to do about it); and what the log keeps: seconds, finish, tokens, attempts,
#   why any attempt was refused, and the reply as the model sent it.
call_result <- function(out, seconds, step) {
  full = is_llm_result(out)
  failed = inherits(out, "error")
  list(status = if (failed) "failed" else "ok",
       error = if (!failed) NA_character_ else if (inherits(out, "llm_truncated"))
         paste(conditionMessage(out), LLM_CUTOFF_ADVICE[[step]]) else conditionMessage(out),
       reply = if (!failed) as_reply(out),
       seconds = if (full && is.numeric(out$seconds)) out$seconds else seconds,
       finish = if (full) out$finish %||% NA_character_ else NA_character_,
       tokens = if (full && !is.null(out$tokens)) tryCatch(as.list(out$tokens), error = function(e) NULL),
       attempts = if (full) out$attempts %||% NA_integer_ else NA_integer_,
       refused = if (full) out$refused,
       raw = if (full) out$raw else out$raw %||% NA_character_)
}

# The `ask_all` for a given `ask`: the real qr_json() sends requests together (qr_json_all);
#   any other ask answers them one after the other, each caught.
ask_all_for <- function(ask) {
  if (identical(ask, qr_json)) return(qr_json_all)
  function(requests) purrr::map(requests, function(r) tryCatch(do.call(ask, r), error = function(e) e))
}

# Several calls sent together, each caught, so one failure does not lose the rest.
call_all <- function(ask_all, requests, step) {
  started = Sys.time()
  outs = tryCatch(ask_all(requests), error = function(e) rep(list(e), length(requests)))
  batch = as.numeric(difftime(Sys.time(), started, units = "secs"))
  purrr::map(outs, call_result, seconds = batch, step = step)
}


# ---- a review -----------------------------------------------------------------------------

# How many calls of a review go out together.
REVIEW_AT_ONCE <- 4L

# The prompt of one call of a review. message is the analyst's text, the same for every call.
review_prompt <- function(f, part, message = NULL)
  tryCatch(build_step_prompt(f, part$kind, part = part, message = message), error = function(e) e)

# One call of a review as a record: its part, and how it came out.
review_record <- function(part, p, r = NULL) {
  bad = inherits(p, "error")
  c(part[c("kind", "k", "n", "first", "ids", "questions")],
    if (bad) list(status = "failed", error = conditionMessage(p), hash = NA_character_, user = NA_character_, reply = NULL)
    else c(list(hash = p$hash, user = p$user, checks = p$checks), r))
}

# The calls of a review, sent REVIEW_AT_ONCE at a time; a call whose prompt cannot be built is a
#   failed record and is not sent. progress(msg) is told before each group, so a screen can say so.
#   A part with its own `form` is asked with it (tests/gold_test.R sends 27 one-question reviews).
send_parts <- function(ask_all, m, f, parts, message, progress = function(msg) NULL) {
  prompts = purrr::map(parts, function(part) review_prompt(part$form %||% f, part, message))
  groups = split(seq_along(parts), ceiling(seq_along(parts) / REVIEW_AT_ONCE))
  results = unlist(purrr::map(unname(groups), function(at) {
    progress(paste0("Sending ", if (length(at) == 1L) "call " else "calls ", min(at),
                    if (length(at) > 1L) paste0(" to ", max(at)), " of ", length(parts)))
    ok = at[!purrr::map_lgl(prompts[at], function(p) inherits(p, "error"))]
    out = rep(list(NULL), length(at))
    out[at %in% ok] = call_all(ask_all, purrr::map(ok, function(i) {
      kind = parts[[i]]$kind
      list(user = prompts[[i]]$user, m = m, system_prompt = prompts[[i]]$system, max_tokens = LLM_MAX_TOKENS[[kind]],
           validate = reply_validator(kind, checks = prompts[[i]]$checks, n_questions = length(parts[[i]]$questions)))
    }), "evaluate")
    out
  }), recursive = FALSE)
  purrr::pmap(list(parts, prompts, results), review_record)
}

# What the page is told before the calls of these parts go out.
postdoc_says <- function(parts) {
  k = purrr::map_int(purrr::keep(parts, function(p) identical(p$kind, "items")), "k")
  if (!length(k)) return("The postdoc is reviewing the questionnaire as a whole")
  n = parts[[1]]$n
  if (n == 1L) return("The postdoc is reviewing the questions")
  paste0("The postdoc is reviewing ", if (length(k) == 1L) paste("part", k) else paste("parts", min(k), "to", max(k)), " of ", n)
}

part_label <- function(part)
  if (identical(part$kind, "instrument")) "whole questionnaire" else paste0("part ", part$k, " of ", part$n)

# The postdoc's job for one part of review_plan(), in a chat of its own, or the error that stopped
#   it (no key, a part with no checks).
review_job <- function(f, part, make_chat, message = NULL)
  tryCatch({
    skills = skills_for(f, "postdoc")
    checks = names(checklist_of(reflexes_in_force(f, part$kind), part$kind))
    list(chat = role_chat("postdoc", unlist(skills, use.names = FALSE), make_chat, LLM_MAX_TOKENS[[part$kind]]),
         role = "postdoc", say = build_role_task(f, "review", message = message, part = part),
         validate = reply_validator(part$kind, checks = checks, n_questions = length(part$questions)),
         needs = skills$required, step = "evaluate", checks = checks)
  }, error = function(e) e)

# One record per job, in order; a job that could not be built is a failed one and is not sent.
team_turns <- function(jobs, role) {
  built = !purrr::map_lgl(jobs, inherits, "error")
  out = purrr::map(jobs, function(j)
    if (inherits(j, "error")) c(call_result(j, 0, "evaluate"), list(role = role, requests = 0L)))
  replace(out, built, role_turns(jobs[built]))
}

# The parts reviewed, REVIEW_AT_ONCE side by side: chats (the postdoc's, kept for a revision),
#   batches (one per part: the part and how it came out) and calls (the records, with their labels).
review_parts <- function(f, parts, make_chat, message = NULL, progress = function(msg) NULL) {
  jobs = purrr::map(parts, function(part) review_job(f, part, make_chat, message))
  groups = unname(split(seq_along(parts), ceiling(seq_along(parts) / REVIEW_AT_ONCE)))
  records = unlist(purrr::map(groups, function(at) {
    progress(postdoc_says(parts[at]))
    team_turns(jobs[at], "postdoc")
  }), recursive = FALSE)
  list(chats = purrr::map(jobs, function(j) if (!inherits(j, "error")) j$chat),
       batches = purrr::pmap(list(parts, records, jobs), function(part, r, j)
         c(part[c("kind", "k", "n", "first", "ids", "questions")], r,
           list(checks = if (!inherits(j, "error")) j$checks))),
       calls = purrr::map2(records, parts, function(r, part) c(r, list(label = part_label(part)))))
}

# ---- the faculty reviewer's look at a review -----------------------------------------------

# A validator for the faculty reviewer's reply on a review. positions: the questions sent; checks:
#   the CHECKLIST ids; texts: each question's text, by position; whole: whether the points about the
#   whole were sent, so that 0 may be named.
faculty_review_validator <- function(positions, checks, texts, whole = FALSE) {
  function(obj) {
    no = function(...) stop(..., call. = FALSE)
    if (!is.list(obj)) no("The reply is not a JSON object.")
    decision = if (type_ok(obj[["decision"]], "text")) obj$decision else ""
    if (!decision %in% c("approve", "revise")) no("'decision' must be approve or revise.")
    checked = suppressWarnings(as.numeric(unlist(obj[["checked"]])))
    if (!"checked" %in% names(obj) || anyNA(checked) || !setequal(checked, positions) || anyDuplicated(checked))
      no("'checked' must list each position sent once: ", if (length(positions)) and_list(positions) else "none", ".")
    if (!"issues" %in% names(obj) || !(is.list(obj$issues) || !length(obj$issues))) no("'issues' must be a list.")
    if (decision == "approve" && length(obj$issues)) no("approve goes with an empty list of issues.")
    if (decision == "revise" && !length(obj$issues)) no("revise goes with at least one issue.")
    purrr::iwalk(obj$issues, function(x, i) {
      at = if (is.list(x) && type_ok(x$question, "id")) suppressWarnings(as.numeric(x$question)) else NA_real_
      if (is.na(at) || !at %in% c(positions, if (whole) 0))
        no("Issue ", i, " must name a question sent, by its position", if (whole) ", or 0 for the whole", ".")
      if (!type_ok(x$kind, "text") || !x$kind %in% ISSUE_KINDS) no("Issue ", i, " must have a kind: ", paste(ISSUE_KINDS, collapse = ", "), ".")
      if (!type_ok(x$check, "text") || !x$check %in% checks) no("Issue ", i, " cites a check that is not in the CHECKLIST.")
      if (x$kind == "missed_fault" && at > 0 && !quote_found(x$quote, texts[[as.character(at)]]))
        no("Issue ", i, " is a missed_fault whose quote is not in the question.")
      if (!type_ok(x$problem, "text")) no("Issue ", i, " has no problem.")
      if (n_words(x$problem) > MAX_PROBLEM_WORDS) no("Issue ", i, " has a problem of more than 30 words.")
    })
    invisible(obj)
  }
}

# The questions reviewed, as the faculty reviewer is shown them: position, text and the postdoc's item.
review_entries <- function(batches)
  unlist(purrr::map(purrr::keep(batches, function(b) identical(b$kind, "items") && identical(b$status, "ok")), function(b)
    purrr::map(seq_along(b$questions), function(j)
      list(pos = b$first + j - 1L, text = b$questions[[j]], item = b$reply$items[[j]]))), recursive = FALSE) %||% list()

# The place in the batches of the part that holds a position (0: the call on the whole).
part_of <- function(batches, position)
  purrr::detect_index(batches, function(b)
    if (position == 0L) identical(b$kind, "instrument")
    else identical(b$kind, "items") && position >= b$first && position < b$first + length(b$questions))

# The postdoc's job on the objections to one part, in its own chat, or in a new one when the chat
#   is not held. issues are those of this part.
revision_job <- function(f, batch, chat, issues, make_chat)
  tryCatch({
    fresh = is.null(chat)
    skills = skills_for(f, "postdoc")
    if (fresh) chat = role_chat("postdoc", unlist(skills, use.names = FALSE), make_chat, LLM_MAX_TOKENS[[batch$kind]])
    at = sort(unique(purrr::map_int(issues, "question")))
    named = if (batch$kind == "items") purrr::map(at, function(p) {
      j = p - batch$first + 1L
      list(pos = p, text = batch$questions[[j]], item = batch$reply$items[[j]],
           issues = purrr::keep(issues, function(x) x$question == p))
    }) else list()
    say = revision_task(f, batch$kind, named = named, points = batch$reply$instrument, whole = issues,
                        questionnaire = paste(batch$questions, collapse = "\n\n"), fresh = fresh)
    list(chat = chat, role = "postdoc", say = say,
         validate = reply_validator(batch$kind, checks = batch$checks, n_questions = length(named)),
         needs = skills$required, step = "evaluate", positions = at)
  }, error = function(e) e)

# A revised part: only the questions named change, by their positions; the whole is replaced.
merge_revision <- function(batch, reply, positions) {
  if (batch$kind == "instrument") batch$reply = reply
  else batch$reply$items[positions - batch$first + 1L] = reply$items
  batch
}

# The faculty reviewer's one look at the parts reviewed; on revise, the parts objected to go back to
#   the postdoc once, and the reviewer takes one last turn on what changed. Returns the batches as
#   they stand, the calls made, and verdict (outcome "agreed", "revised", "disagreed" or "none",
#   the objections and why), NULL when no part came back and the reviewer was not asked.
faculty_look <- function(f, batches, chats, make_chat, message = NULL, progress = function(msg) NULL) {
  entries = review_entries(batches)
  if (!length(entries)) return(list(batches = batches, calls = list(), verdict = NULL))
  done = function(batches, calls, outcome, issues = list(), why = NULL)
    list(batches = batches, calls = calls, verdict = list(job = "evaluate", outcome = outcome, issues = issues, why = why))
  points = function(batches) {
    b = purrr::detect(batches, function(b) identical(b$kind, "instrument") && identical(b$status, "ok"))
    if (!is.null(b)) list(instrument = b$reply$instrument)
  }
  texts = purrr::set_names(purrr::map_chr(entries, "text"), purrr::map_int(entries, "pos"))
  reviewer = write_chat(f, "faculty", make_chat, LLM_MAX_TOKENS[["check"]])
  turn = function(label, say, positions, whole) {
    record = team_turns(list(if (inherits(reviewer, "error")) reviewer else
      list(chat = reviewer, role = "faculty", say = say,
           validate = faculty_review_validator(positions, names(review_checklist(f)), texts, whole),
           needs = skills_for(f, "faculty")$required, step = "evaluate")), "faculty")[[1]]
    c(record, list(label = label))
  }
  issues_of = function(record) purrr::map(record$reply$issues, function(x)
    utils::modifyList(x, list(question = as.integer(x$question))))

  progress("The faculty reviewer is checking the review")
  first = turn("faculty check",
               build_role_task(f, "check", message = message, entries = entries, points = points(batches)),
               purrr::map_int(entries, "pos"), !is.null(points(batches)))
  if (!identical(first$status, "ok")) return(done(batches, list(first), "none", why = first$error))
  if (identical(first$reply$decision, "approve")) return(done(batches, list(first), "agreed"))

  issues = issues_of(first)
  where = purrr::map_int(issues, function(x) part_of(batches, x$question))
  affected = sort(unique(where))
  jobs = purrr::map(affected, function(i) revision_job(f, batches[[i]], chats[[i]], issues[where == i], make_chat))
  progress("The postdoc is revising")
  records = team_turns(jobs, "postdoc")
  records = purrr::map2(records, affected, function(r, i)
    c(r, list(label = paste(part_label(batches[[i]]), "revision", sep = ", "))))
  came = purrr::map_lgl(records, function(r) identical(r$status, "ok"))
  revised = purrr::reduce(which(came), function(all, k)
    replace(all, affected[[k]], list(merge_revision(all[[affected[[k]]]], records[[k]]$reply, jobs[[k]]$positions))),
    .init = batches)
  lost = issues[where %in% affected[!came]]
  why = if (length(lost))
    paste("The postdoc's revision did not come back:", records[[which(!came)[[1]]]]$error)
  calls = c(list(first), records)
  if (!any(came)) return(done(batches, calls, "disagreed", issues, why))

  changed = unlist(purrr::map(which(came), function(k) if (batches[[affected[[k]]]]$kind == "items") jobs[[k]]$positions)) %||% integer(0)
  whole = any(purrr::map_lgl(affected[came], function(i) batches[[i]]$kind == "instrument"))
  progress("The faculty reviewer is checking the revision")
  again = purrr::keep(review_entries(revised), function(e) e$pos %in% changed)
  second = turn("faculty second check",
                build_role_task(f, "check_again", entries = again, points = if (whole) points(revised)),
                purrr::map_int(again, "pos"), whole)
  calls = c(calls, list(second))
  if (!identical(second$status, "ok")) return(done(revised, calls, "none", issues, second$error))
  left = c(issues_of(second), lost)
  if (length(left)) return(done(revised, calls, "disagreed", left, why))
  done(revised, calls, "revised")
}


# A review: the postdoc takes each part of review_plan() and, with more than one question, the
#   whole, each in a chat of its own, then the faculty reviewer checks them (faculty_look()). Every
#   part is sent the analyst's message, then its own tail. Fields: status ("ok", "partial",
#   "failed"), error, batches (one per part, in order), calls and verdict.
run_review <- function(form, make_chat, message = NULL, progress = function(msg) NULL) {
  stopped = function(e) list(status = "failed", error = conditionMessage(e), batches = list(), calls = list())
  f = tryCatch(clean_form(form), error = function(e) e)
  if (inherits(f, "error")) return(stopped(f))
  plan = tryCatch(review_plan(f$questionnaire), error = function(e) e)
  if (inherits(plan, "error")) return(stopped(plan))
  done = review_parts(f, plan, make_chat, message, progress)
  look = faculty_look(f, done$batches, done$chats, make_chat, message, progress)
  review_result(look$batches, c(done$calls, look$calls), look$verdict)
}

# The same review with one part run again, for a part that failed: index is its place in
#   rv$batches. The other parts are kept as they were, the faculty reviewer looks at the whole
#   again, and every call made stays in calls.
rerun_review_part <- function(form, make_chat, rv, index, message = NULL, progress = function(msg) NULL) {
  f = clean_form(form)
  plan = review_plan(f$questionnaire)
  if (length(plan) != length(rv$batches) || index < 1L || index > length(plan))
    stop("There is no part ", index, " to run again.", call. = FALSE)
  again = review_parts(f, plan[index], make_chat, message, progress)
  chats = replace(vector("list", length(plan)), index, again$chats)
  look = faculty_look(f, replace(rv$batches, index, again$batches), chats, make_chat, message, progress)
  calls = purrr::map(c(again$calls, look$calls), function(x) utils::modifyList(x, list(label = paste0(x$label, ", run again"))))
  review_result(look$batches, c(rv$calls, calls), look$verdict)
}

review_result <- function(batches, calls = list(), verdict = NULL) {
  ok = purrr::map_lgl(batches, function(b) identical(b$status, "ok"))
  why = purrr::map_chr(batches[!ok], function(b)
    paste0(if (identical(b$kind, "instrument")) "The questionnaire as a whole" else paste0("Part ", b$k, " of ", b$n),
           " did not come back: ", b$error))
  list(status = if (all(ok)) "ok" else if (any(ok)) "partial" else "failed",
       error = if (all(ok)) NA_character_ else paste(why, collapse = " "), batches = batches, calls = calls,
       verdict = verdict)
}


# ---- Write questions: the postdoc drafts, the faculty reviewer checks and edits -----------------

MAX_PROBLEM_WORDS <- 30L

# A validator for the faculty reviewer's reply on a draft of n_items items: approve comes with no
#   objection and the edited set, held to the edit's own schema; revise comes with objections, each
#   naming an item by its position, and no edited set.
faculty_write_validator <- function(n_items) {
  edited_ok = reply_validator("refine", n_items = n_items)
  function(obj) {
    no = function(...) stop(..., call. = FALSE)
    if (!is.list(obj)) no("The reply is not a JSON object.")
    decision = if (type_ok(obj[["decision"]], "text")) obj$decision else ""
    if (!decision %in% c("approve", "revise")) no("'decision' must be approve or revise.")
    if (!"issues" %in% names(obj) || !(is.list(obj$issues) || !length(obj$issues))) no("'issues' must be a list.")
    if (decision == "approve") {
      if (length(obj$issues)) no("approve goes with an empty list of issues.")
      if (!is.list(obj[["edited"]])) no("approve goes with the edited set in 'edited'.")
      return(invisible(edited_ok(obj$edited)))
    }
    if (!length(obj$issues)) no("revise goes with at least one issue.")
    if (length(obj[["edited"]])) no("revise goes with 'edited' null.")
    purrr::iwalk(obj$issues, function(x, i) {
      item = if (is.list(x) && type_ok(x$item, "id")) suppressWarnings(as.numeric(x$item)) else NA_real_
      if (is.na(item) || item != round(item) || item < 1 || item > n_items)
        no("Issue ", i, " must name an item by its position, from 1 to ", n_items, ".")
      if (!type_ok(x$problem, "text")) no("Issue ", i, " has no problem.")
      if (n_words(x$problem) > MAX_PROBLEM_WORDS) no("Issue ", i, " has a problem of more than 30 words.")
    })
    invisible(obj)
  }
}

# A role's chat for a job, or the error that stopped it (no key).
write_chat <- function(f, role, make_chat, max_tokens)
  tryCatch(role_chat(role, unlist(skills_for(f, role), use.names = FALSE), make_chat, max_tokens),
           error = function(e) e)

# One message to one role, as a record with its label.
write_turn <- function(f, chat, role, label, say, validate) {
  record = if (inherits(chat, "error")) c(call_result(chat, 0, "draft"), list(role = role, requests = 0L))
  else role_turns(list(list(chat = chat, role = role, say = say, validate = validate,
                            needs = skills_for(f, role)$required, step = "draft")))[[1]]
  c(record, list(label = label))
}

# The postdoc drafts with the analyst's message; the faculty reviewer edits the draft, or sends it
#   back with objections for one revision. Returns draft (the last draft that came back), refine
#   (the edited set, only when the reviewer approved it), verdict (outcome "agreed", "revised",
#   "disagreed" or "none", with the objections and why) and calls (every turn, in order). progress()
#   is told before each step, so a screen can say which it is.
run_write <- function(form, make_chat, message = NULL, progress = function(msg) NULL) {
  f = tryCatch(clean_form(form), error = function(e) e)
  if (inherits(f, "error"))
    return(list(draft = list(status = "failed", error = conditionMessage(f)), refine = NULL, verdict = NULL, calls = list()))
  draft_ok = reply_validator("draft", n_items = f$n_items)
  faculty_ok = faculty_write_validator(f$n_items)
  result = function(draft, calls, outcome, check = NULL, issues = list(), why = NULL) {
    refine = if (!is.null(check))
      utils::modifyList(check, list(reply = check$reply$edited, checks = names(checklist_of(reflexes_in_force(f, "draft")))))
    list(draft = draft, refine = refine, verdict = list(outcome = outcome, issues = issues, why = why), calls = calls)
  }
  progress("The postdoc is drafting the items")
  postdoc = write_chat(f, "postdoc", make_chat, LLM_MAX_TOKENS[["draft"]])
  d = write_turn(f, postdoc, "postdoc", "postdoc draft", build_role_task(f, "draft", message = message), draft_ok)
  if (!identical(d$status, "ok")) return(list(draft = d, refine = NULL, verdict = NULL, calls = list(d)))
  progress("The faculty reviewer is checking the draft")
  faculty = write_chat(f, "faculty", make_chat, LLM_MAX_TOKENS[["refine"]])
  c1 = write_turn(f, faculty, "faculty", "faculty check",
                  build_role_task(f, "edit", message = message, draft = d$reply), faculty_ok)
  if (!identical(c1$status, "ok")) return(result(d, list(d, c1), "none", why = c1$error))
  if (identical(c1$reply$decision, "approve")) return(result(d, list(d, c1), "agreed", check = c1))
  progress("The postdoc is revising")
  r = write_turn(f, postdoc, "postdoc", "postdoc revision", build_role_task(f, "revise", issues = c1$reply$issues), draft_ok)
  if (!identical(r$status, "ok"))
    return(result(d, list(d, c1, r), "disagreed", issues = c1$reply$issues,
                  why = paste("The postdoc's revision did not come back:", r$error)))
  progress("The faculty reviewer is checking the revision")
  c2 = write_turn(f, faculty, "faculty", "faculty second check", build_role_task(f, "recheck", draft = r$reply), faculty_ok)
  calls = list(d, c1, r, c2)
  if (!identical(c2$status, "ok")) return(result(r, calls, "none", issues = c1$reply$issues, why = c2$error))
  if (identical(c2$reply$decision, "approve")) return(result(r, calls, "revised", check = c2))
  result(r, calls, "disagreed", issues = c2$reply$issues)
}

# What the page shows: the faculty reviewer's edited items, or the draft's when there are none.
final_reply <- function(w) if (identical(w$refine$status, "ok")) w$refine$reply else w$draft$reply


# ---- the run log --------------------------------------------------------------------------

# One row per model call: what ran, how it ended, how long, and what it cost in tokens.
call_rows <- function(m, calls)
  purrr::map(calls, function(x)
    list(call = x$label, model = x$model %||% m$id, status = x$status, seconds = x$seconds %||% NA_real_,
         finish = x$finish %||% NA_character_, attempts = x$attempts %||% NA_integer_,
         tokens_in = x$tokens$input %||% NA_real_, tokens_out = x$tokens$output %||% NA_real_,
         tokens_cached = x$tokens$cached_input %||% NA_real_, error = x$error %||% NA_character_))

# The calls of a run, each with a label, in order.
run_calls <- function(draft = NULL, review = NULL, refine = NULL)
  c(if (!is.null(draft)) list(c(draft, list(label = "draft"))),
    if (!is.null(refine)) list(c(refine, list(label = "refine"))),
    review$calls)

# A run, for the log: the time, the form, the message as assembled and as sent, the call summary,
#   then every call in full. The key is never in these lists: a call record holds no request.
flow_round <- function(form, m = APP_MODEL, draft = NULL, review = NULL, refine = NULL, prompt = NULL,
                       analyst = NULL, time = Sys.time())
  list(time = format(time, "%Y-%m-%dT%H:%M:%S%z"), model = m$id, form = form,
       message_assembled = prompt$assembled, message_sent = prompt$sent, edited = !identical(prompt$assembled, prompt$sent),
       summary = call_rows(m, run_calls(draft, review, refine)), draft = draft, refine = refine, review = review,
       analyst = analyst)

flow_log_json <- function(x)
  jsonlite::toJSON(x, auto_unbox = TRUE, pretty = TRUE, null = "null", na = "null", force = TRUE)
