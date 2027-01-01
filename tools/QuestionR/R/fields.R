# fields.R: the fields the interview fills. A shared file: the same bytes in
#   template/ and in every tool (tests/contract.R checks it).
#   A tool declares its fields in one list, APP_FIELDS, in R/fields_<tool>.R.
#   Everything that writes a field goes through field_set(): R runs the
#   field's check, a value that fails is not written, a gated field waits for
#   field_confirm(), and every step is logged. A tool reads a field only through
#   field_value(), which returns nothing until the value is applied. A proposal
#   over a confirmed value leaves the confirmed value applied until Confirm
#   replaces it (Kevin's ruling, phase T6). Since phase T8 the analyst's Confirm
#   is the Approve under R's summary in the chat (chat.R), which confirms every
#   proposal of its stage through field_confirm(); no card draws a Confirm
#   button. Function definitions and constants only.

FIELD_TYPES <- c("choice", "column", "columns", "text", "number", "map")
FIELD_PARTS <- c("id", "card", "label", "ask", "type", "check", "gated", "needs", "required")
# Optional parts. verbatim: the field holds the analyst's own words, so a value
#   the chat sets must be found word for word in what the analyst typed (TRUE by
#   default for type text). unknown: the words stored when the analyst does not
#   know (for a choice, one of its allowed values), or NULL when the work cannot
#   go on without an answer. example: function(state) giving a value that passes
#   the check, for the contract test to drive a field it cannot guess (a map).
#   prepare: function(state) that computes, from applied values only, what the
#   field's check needs (a search, say), for the contract test; the app never
#   calls it. chat_check: function(value, state), run after the check and only
#   on a value the chat sets: what the chat may not fill that the analyst may
#   (a part of the value the analyst has not stated, say). applies:
#   function(state), TRUE when the field is asked for now (one that belongs to
#   one choice of another field, say). A field that does not apply is not asked,
#   cannot be set and does not count on its card; a field should not need one
#   that may not apply. holds: on a gated field, whether a proposal over a
#   confirmed value keeps that value in use until Confirm (TRUE by default, the
#   T6 rule); FALSE for a field whose proposal takes the confirmed value out of
#   use at once, as before T6 (phase T6 Part B, Kevin's ruling). own_box: TRUE
#   for the analyst's own material, entered in a box that stays on the tool's tab
#   and is never behind the hand link; the chat points to it instead of asking
#   for it (phase T8). stage: which approval the field belongs to, "all" by
#   default; the stages come in the order they first appear in APP_FIELDS, and
#   each stage's summary waits until the stages before it are approved (T8).
#   composed: function(state) returning a sentence, which marks a field the tool
#   writes from the others: R's summary shows that sentence in place of the value,
#   the chat is not given the value, Change something does not offer the field, and
#   the change line and what is missing name it only when nothing else is listed.
VERBATIM_REASON <- "Use the analyst's own words for this field, exactly as they typed them."

# What is wrong with a tool's declaration, field by field; character(0) when
#   nothing is. app.R stops on any problem, and so does the contract test.
fields_problems <- function(fields) {
  ids = purrr::map_chr(fields, function(f) as.character(f$id %||% "")[1])
  one = function(f) {
    id = as.character(f$id %||% "?")[1]
    p = c(
      paste0("lacks ", setdiff(FIELD_PARTS, names(f)), recycle0 = TRUE),
      if (!is.null(f$ask) && !is.function(f$ask) && !(is.character(f$ask) && nzchar(f$ask[1]))) "has an empty ask",
      if (!is.null(f$check) && !is.function(f$check)) "has a check that is not a function",
      if (!is.null(f$gated) && !(is.logical(f$gated) && length(f$gated) == 1L && !is.na(f$gated))) "has a gated that is not TRUE or FALSE",
      if (!is.null(f$type) && !f$type %in% FIELD_TYPES) paste0("has an unknown type '", f$type, "'"),
      if (isTRUE(f$type %in% c("choice", "column", "columns")) && !is.function(f$choices)) "has no choices function",
      if (!is.null(f$verbatim) && !(is.logical(f$verbatim) && length(f$verbatim) == 1L && !is.na(f$verbatim))) "has a verbatim that is not TRUE or FALSE",
      if (!is.null(f$holds) && !(is.logical(f$holds) && length(f$holds) == 1L && !is.na(f$holds))) "has a holds that is not TRUE or FALSE",
      if (!is.null(f$example) && !is.function(f$example)) "has an example that is not a function",
      if (!is.null(f$prepare) && !is.function(f$prepare)) "has a prepare that is not a function",
      if (!is.null(f$chat_check) && !is.function(f$chat_check)) "has a chat_check that is not a function",
      if (!is.null(f$applies) && !is.function(f$applies)) "has an applies that is not a function",
      if (!is.null(f$composed) && !is.function(f$composed)) "has a composed that is not a function",
      if (!is.null(f$unknown) && !(is.character(f$unknown) && length(f$unknown) == 1L && nzchar(f$unknown))) "has an unknown that is not one piece of text or NULL",
      if (!is.null(f$own_box) && !(is.logical(f$own_box) && length(f$own_box) == 1L && !is.na(f$own_box))) "has an own_box that is not TRUE or FALSE",
      if (!is.null(f$stage) && !(is.character(f$stage) && length(f$stage) == 1L && !is.na(f$stage) && nzchar(f$stage))) "has a stage that is not one piece of text",
      paste0("needs '", setdiff(unlist(f$needs), ids), "', which is not a field", recycle0 = TRUE))
    if (length(p)) paste0("Field '", id, "' ", p)
  }
  c(unlist(purrr::map(fields, one)),
    if (anyDuplicated(ids)) paste0("Field ids are repeated: ", paste(unique(ids[duplicated(ids)]), collapse = ", ")))
}

field_by_id <- function(fields, id) purrr::detect(fields, function(f) identical(f$id, id))

# The slots in state$fields, one per field: its value, its status ("empty",
#   "proposed" or "confirmed"), who set it ("chat" or "analyst"), and the values
#   of its needs when it was set (basis), which is how a card goes stale. A
#   proposal on a gated field that had a confirmed value keeps that value beside
#   it (applied: its value, by, basis and why) until Confirm or a clear.
fields_init <- function(fields)
  rlang::set_names(purrr::map(fields, function(f) list(value = NULL, status = "empty", by = NA_character_, basis = NULL)),
                   purrr::map_chr(fields, "id"))

field_slot <- function(state, id) state$fields[[id]] %||% list(value = NULL, status = "empty")

# The applied value of a field, with who set it and its basis: the slot itself
#   when it is confirmed, the confirmed value kept beside a proposal, or NULL.
field_applied <- function(state, id) {
  s = field_slot(state, id)
  if (identical(s$status, "confirmed")) s else if (identical(s$status, "proposed")) s$applied
}

# The value a tool may use: only an applied one whose needs still hold the
#   applied values it was set from. A stale value is not used. While a proposal
#   waits over a confirmed value, the confirmed value is the one used.
field_value <- function(state, id) {
  a = field_applied(state, id)
  if (is.null(a)) return(NULL)
  now = rlang::set_names(purrr::map(names(a$basis), function(n) field_applied(state, n)$value), names(a$basis))
  if (identical(a$basis %||% now, now)) a$value
}

# Whether the tool writes the field from the others (composed).
field_composed <- function(f) is.function(f$composed)

# Of the ids to be named in a line, the fields the tool writes itself only when there is no other.
composed_if_alone <- function(fields, ids) {
  rest = purrr::discard(ids, function(id) field_composed(field_by_id(fields, id)))
  if (length(rest)) rest else ids
}

# A label inside a sentence: its first letter in lower case when the second one is.
label_in_line <- function(x)
  if (grepl("^.[[:lower:]]", x)) paste0(tolower(substr(x, 1L, 1L)), substr(x, 2L, nchar(x))) else x

# A field's question: its ask, or ask(state) when the question is built from what R
#   knows (the file's name, a variable's categories), so the interviewer can offer a guess.
#   A function that fails or returns nothing falls back to ask_plain, then to the label.
field_ask <- function(f, state) {
  if (!is.function(f$ask)) return(f$ask %||% f$label)
  a = tryCatch(as.character(unlist(f$ask(state)))[1], error = function(e) NA_character_)
  if (is.na(a %||% NA) || !nzchar(a)) f$ask_plain %||% f$label else a
}

field_choices <- function(f, state) if (is.function(f$choices)) as.character(unlist(f$choices(state))) else character(0)

field_needs_met <- function(f, state)
  all(purrr::map_lgl(unlist(f$needs), function(n) !is.null(field_value(state, n))))

# Whether a field is asked for now: always, unless its applies says not.
field_applies <- function(f, state) !is.function(f$applies) || isTRUE(f$applies(state))

field_verbatim <- function(f) if (is.null(f$verbatim)) identical(f$type, "text") else isTRUE(f$verbatim)

# Whether a proposal over the field's confirmed value keeps that value in use.
field_holds <- function(f) !isFALSE(f$holds)

# The field's not-known value, when the value given is it.
field_is_unknown <- function(f, value) !is.null(f$unknown) && identical(trimws(format_value(value)), f$unknown)

# Lower case, runs of white space as one space: how "word for word" is compared.
words_squash <- function(x) trimws(gsub("\\s+", " ", tolower(paste(x, collapse = " "))))

# What the analyst has typed in the chat this session, since the last start over
#   (state$chat_from, set by fields_restart(); from the first message when unset).
#   A plain yes (yes, correct, right, exactly) to the question just before it, the chat's or
#   R's, makes that question's words the analyst's too: the interviewer offers its best guess
#   and the analyst confirms it.
analyst_words <- function(state) {
  log = state$chat_log %||% list()
  since = log[seq_along(log) >= (state$chat_from %||% 1L)]
  unlist(purrr::imap(since, function(m, i) {
    if (!identical(m$who, "you")) return(NULL)
    c(m$text, if (i > 1L && since[[i - 1L]]$who %in% c("chat", "tool") && grepl(CONFIRM_WORDS, m$text, ignore.case = TRUE, perl = TRUE))
      c(since[[i - 1L]]$text, since[[i - 1L]]$note))
  })) %||% character(0)
}
CONFIRM_WORDS <- "^\\s*(yes|yeah|yep|ok|okay|correct|right|that's right|that is right|exactly|confirmed|sure|that is correct|that's correct)\\b"

# Whether a value is the analyst's words: every word of it, in order, in one thing the
#   analyst typed. Filler between them may be left out ("Ecuador like I already said,
#   adults" gives "Ecuador, adults"), but never a word that turns the meaning round.
VERBATIM_NEGATIONS <- "^(not|no|never|nor|neither|none|nobody|nothing|without|cannot|.*n't)$"
verbatim_words <- function(x) {
  w = strsplit(gsub("[^[:alnum:]']+", " ", tolower(paste(x, collapse = " "))), " ", fixed = TRUE)[[1]]
  w[nzchar(w)]
}
words_in_order <- function(v, m) {
  if (!length(v) || length(v) > length(m)) return(FALSE)
  pos = purrr::accumulate(v, function(at, w) {
    hit = which(m == w & seq_along(m) > at)[1]
    if (is.na(hit)) Inf else hit
  }, .init = 0L)[-1L]
  if (!all(is.finite(pos))) return(FALSE)
  skipped = setdiff(seq(pos[1], utils::tail(pos, 1L)), pos)
  !any(grepl(VERBATIM_NEGATIONS, m[skipped], perl = TRUE))
}
verbatim_found <- function(value, state) {
  v = words_squash(format_value(value))
  if (!nzchar(v)) return(FALSE)
  vw = verbatim_words(v)
  any(purrr::map_lgl(analyst_words(state), function(m)
    grepl(v, words_squash(m), fixed = TRUE) || words_in_order(vw, verbatim_words(m))))
}

# What R finds wrong with a value for a field: its type and allowed values
#   first, then the field's own check. character(0) when nothing is. by is who
#   sets it: a value the chat sets on a verbatim field must be the analyst's own
#   words; a field's not-known value passes its type and its own check.
field_check <- function(f, value, state, by = "analyst") {
  if (!field_applies(f, state)) return(paste0("'", f$label, "' does not apply now."))
  if (!field_needs_met(f, state))
    return(paste0("'", f$label, "' waits for: ", paste(unlist(f$needs), collapse = ", "), "."))
  if (is.null(value) || !length(value) || all(is.na(value))) return("No value was given.")
  unknown = field_is_unknown(f, value) && !f$type %in% c("choice", "column", "columns")
  if (identical(by, "chat") && field_verbatim(f) && !field_is_unknown(f, value) && !verbatim_found(value, state))
    return(VERBATIM_REASON)
  if (unknown) return(character(0))
  ch = field_choices(f, state)
  base = switch(f$type,
    choice = , column = if (length(value) != 1L || !as.character(value) %in% ch)
      paste0("'", paste(value, collapse = ", "), "' is not one of the allowed values: ", paste(ch, collapse = ", "), "."),
    columns = if (!all(as.character(unlist(value)) %in% ch))
      paste0("Not among the allowed values: ", paste(setdiff(as.character(unlist(value)), ch), collapse = ", "), "."),
    number = if (length(value) != 1L || !is.finite(suppressWarnings(as.numeric(value)))) "The value is not a number.",
    text = if (!nzchar(trimws(paste(value, collapse = " ")))) "The text is empty.",
    map = if (!is.list(value) || is.null(names(value))) "The value is not a map of named entries.")
  if (length(base)) return(base)
  own = as.character(unlist(f$check(value, state)))
  if (length(own) || !identical(by, "chat") || !is.function(f$chat_check)) return(own)
  as.character(unlist(f$chat_check(value, state)))
}

# Writes a value to a field, or does not. by is "chat", "analyst" or "R"; R
#   sets a field only as the consequence of another decision, and says why
#   (why, kept with the value and logged as "set by R: why"). Returns the
#   problems R found: none means the value was written. A gated field is
#   written as "proposed" and is not applied until field_confirm(); any other
#   is applied at once. A value identical to the one applied (confirmed and not
#   stale) changes nothing: nothing is written, withdrawn or logged, and the
#   result carries the note ALREADY_APPLIED (attribute "note"). While a
#   proposal waits over a confirmed value that is not stale (a field that holds), a value identical
#   to the confirmed one withdraws the proposal: the confirmed value stays, the
#   withdrawal is logged, and the result carries the note PROPOSAL_WITHDRAWN.
ALREADY_APPLIED <- "That is already applied."
PROPOSAL_WITHDRAWN <- "The proposal is withdrawn; the confirmed value stays in use."

field_set <- function(state, fields, id, value, by = "analyst", why = NULL) {
  f = field_by_id(fields, id)
  if (is.null(f)) return(paste0("There is no field '", id, "'."))
  if (identical(f$type, "number") && !field_is_unknown(f, value)) value = suppressWarnings(as.numeric(value))
  s = field_slot(state, id)
  same = function(x) identical(value, x) || identical(format_value(value), format_value(x))
  if (identical(s$status, "confirmed") && !field_stale(f, state) && same(s$value))
    return(structure(character(0), note = ALREADY_APPLIED))
  a = s$applied
  if (identical(s$status, "proposed") && !is.null(a) && identical(a$basis, field_basis(f, state)) && same(a$value)) {
    slots = state$fields
    slots[[id]] = list(value = a$value, status = "confirmed", by = a$by, basis = a$basis, why = a$why)
    state$fields <- slots
    field_log(state, f, s$value, by, paste0("withdrawn; the confirmed value stays: ", format_value(a$value)))
    return(structure(character(0), note = PROPOSAL_WITHDRAWN))
  }
  problems = field_check(f, value, state, by)
  if (length(problems)) {
    field_log(state, f, value, by, paste("refused:", paste(problems, collapse = " ")))
    return(problems)
  }
  held = if (isTRUE(f$gated) && field_holds(f)) {
    if (identical(s$status, "confirmed")) list(value = s$value, by = s$by, basis = s$basis, why = s$why) else a
  }
  slots = state$fields
  slots[[id]] = list(value = value, status = if (isTRUE(f$gated)) "proposed" else "confirmed", by = by,
                     basis = field_basis(f, state), why = why, applied = held)
  state$fields <- slots
  field_log(state, f, value, by, paste0(if (isTRUE(f$gated)) "proposed, awaiting confirm" else "applied (not gated)",
                                        if (!is.null(why)) paste0("; set by the tool: ", why)))
  character(0)
}

# The Confirm of a proposed gated field: the analyst's, through Approve
#   (field_approve()) or the analyst's own material (chaRt's upload), or R's,
#   with why, when R set it. The check runs again, since what it depends on may have changed since
#   the value was proposed. Confirm makes the proposal the applied value and
#   drops the one it replaces; a refused Confirm leaves that one applied. event,
#   when given, is what the log says in place of "confirmed" (Approve's
#   "confirmed by Approve").
field_confirm <- function(state, fields, id, by = "analyst", why = NULL, event = NULL) {
  f = field_by_id(fields, id)
  s = field_slot(state, id)
  if (is.null(f) || !identical(s$status, "proposed")) return("There is nothing to confirm.")
  problems = field_check(f, s$value, state)
  if (length(problems)) return(problems)
  slots = state$fields
  slots[[id]]$status = "confirmed"
  slots[[id]]$basis = field_basis(f, state)
  slots[[id]]$applied = NULL
  if (identical(by, "R")) slots[[id]]$by = "R"
  if (!is.null(why)) slots[[id]]$why = why
  state$fields <- slots
  field_log(state, f, s$value, by, event %||% (if (is.null(why)) "confirmed" else paste("confirmed; set by the tool:", why)))
  character(0)
}

# Who set a field, in the card's words.
field_setter <- function(s)
  if (identical(s$by, "chat")) "the chat" else if (identical(s$by, "R")) paste0("the tool: ", s$why %||% "") else "you"

# Empties a field, logged with the reason: a domain moved into the list, or an
#   earlier decision that the field's value no longer follows from. A proposal
#   and the confirmed value kept beside it both go. Nothing happens to a field
#   that is already empty.
field_clear <- function(state, fields, id, why) {
  f = field_by_id(fields, id)
  s = field_slot(state, id)
  if (is.null(f) || identical(s$status, "empty")) return(invisible(FALSE))
  slots = state$fields
  slots[[id]] = list(value = NULL, status = "empty", by = NA_character_, basis = NULL)
  state$fields <- slots
  field_log(state, f, s$value, "analyst", paste("cleared:", why))
  invisible(TRUE)
}

# The applied values of a field's needs: a proposal waiting on a need does not
#   change it; the proposal's Confirm does.
field_basis <- function(f, state)
  rlang::set_names(purrr::map(unlist(f$needs), function(n) field_applied(state, n)$value), unlist(f$needs))

# Set from earlier applied values that have since changed.
field_stale <- function(f, state)
  !identical(field_slot(state, f$id)$status, "empty") && !identical(field_slot(state, f$id)$basis, field_basis(f, state))

# The next field to ask about: the first required one not yet applied whose
#   needs are applied. A field with a confirmed value in use and a proposal
#   waiting counts as applied. A field whose proposal waits for Approve is not
#   asked about again: R's summary shows it. NULL when the interview has nothing
#   left to ask.
field_next <- function(fields, state)
  purrr::detect(fields, function(f) isTRUE(f$required) && field_applies(f, state) && field_needs_met(f, state) &&
                  is.null(field_value(state, f$id)) && !field_waiting(state, f$id))

# The next field the interview asks about now: field_next(), held back while an earlier
#   stage waits for its Approve, so a question of a later step is not asked before R's
#   summary of the step in hand is approved.
field_ask_next <- function(fields, state) {
  nx = field_next(fields, state)
  if (is.null(nx)) return(NULL)
  before = stages_before(fields, field_stage(nx))
  if (all(purrr::map_lgl(before, function(b) approval_holds(state, fields, b)))) nx
}

# A card's state from its fields: waiting, stale, proposed, confirmed or open.
card_state <- function(card, fields, state) {
  fs = purrr::keep(fields, function(f) identical(f$card, card) && field_applies(f, state))
  if (!length(fs)) return("waiting")
  st = purrr::map_chr(fs, function(f) field_slot(state, f$id)$status)
  if (!all(purrr::map_lgl(fs, field_needs_met, state = state))) return("waiting")
  if (any(purrr::map_lgl(fs, field_stale, state = state))) return("stale")
  if (any(st == "proposed")) return("proposed")
  req = purrr::map_lgl(fs, function(f) isTRUE(f$required))
  if (length(fs) && all(st[req] == "confirmed")) return("confirmed")
  "open"
}

# ---- the decision log ---------------------------------------------------------------

format_value <- function(v) {
  if (is.null(v)) return("")
  if (is.list(v) && !is.null(names(v)))
    return(paste(names(v), "=", purrr::map_chr(v, function(x) paste(as.character(unlist(x)), collapse = ", ")),
                 collapse = "; "))
  paste(as.character(unlist(v)), collapse = ", ")
}

# The tool calls this when it first draws a result, so that the log can say
#   which values were set after the analyst had seen one.
results_shown <- function(state) if (!isTRUE(isolate(state$results_shown))) state$results_shown <- TRUE

# Every value set, refused or confirmed: when, which field, what, by whom, and
#   whether a result had been shown by then.
field_log <- function(state, f, value, by, event)
  state$log <- c(state$log, list(list(time = format(Sys.time(), "%Y-%m-%d %H:%M:%S"), field = f$id,
                                      label = f$label, value = format_value(value), by = by,
                                      gated = isTRUE(f$gated), event = event,
                                      after_results = isTRUE(isolate(state$results_shown)))))

log_table <- function(log)
  tibble::tibble(Time = purrr::map_chr(log, "time"), Field = purrr::map_chr(log, "label"),
                 Value = purrr::map_chr(log, "value"), By = purrr::map_chr(log, "by"),
                 Gated = ifelse(purrr::map_lgl(log, "gated"), "yes", "no"), Event = purrr::map_chr(log, "event"),
                 `After results` = ifelse(purrr::map_lgl(log, function(e) isTRUE(e$after_results)), "yes", "no"))

# ---- a field on its card ---------------------------------------------------------------

# The input that fills a field by hand, what was set and by whom, and for a
#   proposed gated field R's check. evidence is what the tool shows beside the
#   proposal (R's own checks). control replaces the input and its button with
#   the tool's own selectors, which hand their value to field_set() (a map
#   field, say). A gated field only proposes: there is no Confirm on the card,
#   and the proposal waits for the analyst's Approve under R's summary in the
#   chat (T8). data-field marks the field's input for the contract test (rule 16).
FIELD_WAITS_APPROVE <- "Waiting for your Approve, in the chat."
field_ui <- function(ns, f, state, evidence = NULL, control = NULL) {
  s = field_slot(state, f$id)
  ch = field_choices(f, state)
  val = s$value
  input = switch(f$type,
    choice = , column = selectInput(ns(paste0("in_", f$id)), f$label, choices = c("", ch),
                                    selected = format_value(val), width = "100%"),
    columns = selectInput(ns(paste0("in_", f$id)), f$label, choices = ch, selected = unlist(val),
                          multiple = TRUE, width = "100%"),
    number = numericInput(ns(paste0("in_", f$id)), f$label, value = val %||% NA, width = "100%"),
    textAreaInput(ns(paste0("in_", f$id)), f$label, value = format_value(val), rows = 2, width = "100%"))
  used = if (identical(s$status, "proposed")) field_value(state, f$id)
  who = switch(s$status,
    empty = "Not filled yet.",
    proposed = if (is.null(used))
      paste0("Proposed by ", field_setter(s), ": ", ended(format_value(val)), " It is not applied until you press Approve, in the chat.")
    else paste0("In use (set by ", field_setter(s$applied), "): ", ended(format_value(used)), " Waiting for your Approve, proposed by ",
                field_setter(s), ": ", ended(format_value(val)), " The value in use stays until you approve the new one."),
    confirmed = paste0(if (isTRUE(f$gated)) "Confirmed" else "Applied", " (set by ", field_setter(s), "): ",
                       ended(format_value(val))))
  tags$div(class = paste("app-field", s$status), `data-field` = f$id,
    if (is.null(control)) input else control,
    tags$div(class = "d-flex align-items-center gap-2 flex-wrap",
             if (is.null(control))
               actionButton(ns(paste0("use_", f$id)), if (isTRUE(f$gated)) "Propose this value" else "Use this value",
                            class = "btn-sm"),
             tags$span(class = "small text-muted", who)),
    if (identical(s$status, "proposed"))
      tags$div(class = "app-proposal",
               tags$div(class = "small", tags$strong("Checked: "), "no problems found."),
               evidence,
               tags$div(class = "small app-proposal-waits", FIELD_WAITS_APPROVE)))
}

# The one wrapper around a tool's cards. Closed, it is
#   a "Fill in by hand" link, after a line saying the chat needs a key when it
#   has none; open, the cards, under "Back to the interview". ns is the fields
#   module's namespace (the one field_ui() is drawn with): mod_fields_server()
#   observes the two links and keeps state$hand_open. has_key is whether the
#   chat can be used (state$key_ok, or a server key).
#   no_key is that line: a tool with no key box gives its own (SurvAI's public
#   copy: the assistant is not available).
HAND_NO_KEY <- "The chat needs a key: paste one on Start here, or fill in by hand."
hand_route <- function(ns, state, cards, has_key, no_key = HAND_NO_KEY) {
  if (!isTRUE(state$hand_open))
    return(tags$div(class = "app-hand",
                    if (!isTRUE(has_key)) tags$p(class = "app-hand-nokey", no_key),
                    actionLink(ns("hand_open"), "Fill in by hand", class = "app-hand-link")))
  tags$div(class = "app-hand open",
           tags$p(class = "app-hand-back", actionLink(ns("hand_close"), "Back to the interview", class = "app-hand-link")),
           cards)
}

# The hand-filling buttons of every field and the hand route's two links. The
#   tool's tab draws field_ui() with this module's namespace (NS(id)); this
#   observes them. A gated field filled by hand is proposed, and waits for Approve.
mod_fields_server <- function(id, state, fields) {
  moduleServer(id, function(input, output, session) {
    # The hand route's two links (hand_route()).
    observeEvent(input$hand_open, state$hand_open <- TRUE)
    observeEvent(input$hand_close, state$hand_open <- FALSE)
    purrr::walk(fields, function(f) {
      observeEvent(input[[paste0("use_", f$id)]], {
        v = input[[paste0("in_", f$id)]]
        if (identical(f$type, "map"))
          v = local({
            ln = strsplit(trimws(strsplit(v %||% "", "\n")[[1]]), "\\s*=\\s*")
            ln = purrr::keep(ln, function(x) length(x) == 2L)
            rlang::set_names(as.list(purrr::map_chr(ln, 2)), purrr::map_chr(ln, 1))
          })
        p = field_set(state, fields, f$id, v, by = "analyst")
        if (length(p)) showNotification(paste(p, collapse = " "), type = "warning")
        else if (!is.null(attr(p, "note"))) showNotification(attr(p, "note"))
      })
      # A box on the page chosen from a list (an own_box field with choices) is used as soon as
      #   it is chosen: there is no second press to miss.
      if (field_own_box(f))
        observeEvent(input[[paste0("in_", f$id)]], ignoreInit = TRUE, {
          v = input[[paste0("in_", f$id)]]
          if (!length(field_choices(f, state)) || is.null(v) || !nzchar(paste(v, collapse = "")) ||
              identical(v, field_value(state, f$id))) return()
          p = field_set(state, fields, f$id, v, by = "analyst")
          if (length(p)) showNotification(paste(p, collapse = " "), type = "warning")
        })
    })
  })
}
# ---- the interview: stages, the approval, start over (T8) ------------------------------------
# A field is filled by the chat or by hand and nothing a stage needs is used until the analyst presses Approve under R's summary in
#   the chat. The approval is over the values in use: it holds while they are the ones approved,
#   whatever wrote a field since. Nothing is written when a field changes; the approval simply
#   stops holding. A tool reads it with approval_holds(); a start over raises state$restarts.

# Which approval a field belongs to, and the stages in the order they first appear in APP_FIELDS.
field_stage <- function(f) f$stage %||% "all"
fields_stages <- function(fields) unique(purrr::map_chr(fields, field_stage))
field_own_box <- function(f) isTRUE(f$own_box)

# The fields of a stage that apply now, in APP_FIELDS order.
stage_fields <- function(fields, state, stage)
  purrr::keep(fields, function(f) identical(field_stage(f), stage) && field_applies(f, state))

stages_before <- function(fields, stage) {
  st = fields_stages(fields)
  i = match(stage, st)
  if (is.na(i)) character(0) else st[seq_len(i - 1L)]
}

# A gated field whose proposal waits for Approve.
field_waiting <- function(state, id) identical(field_slot(state, id)$status, "proposed")

# A value as the summary shows it: an own box's text cut short (what R found in it is the tool's to add).
OWN_BOX_SHOWN <- 60L
# A value as the end of a sentence: a full stop, unless the value already ends one.
ended <- function(x) if (grepl("[.!?]$", x)) x else paste0(x, ".")

approval_show <- function(f, v) {
  x = format_value(v)
  if (!field_own_box(f)) return(x)
  x = trimws(gsub("\\s+", " ", x))
  if (nchar(x) > OWN_BOX_SHOWN) paste0(substr(x, 1L, OWN_BOX_SHOWN), "...") else x
}

approval_value <- function(f, state) {
  s = field_slot(state, f$id)
  used = field_value(state, f$id)
  if (identical(s$status, "proposed"))
    return(paste0(if (!is.null(used)) paste0(approval_show(f, used), " is in use; "), "waiting for your Approve: ", approval_show(f, s$value)))
  if (is.null(used)) "not given" else approval_show(f, used)
}

# The rows of a stage's summary: one per field that applies, in APP_FIELDS order with the
#   proposals waiting for Approve last, then R's evidence. summary_extra(state, stage), the tool's,
#   returns words: an element named with a field's id is shown as that field's value (what R found
#   in an own box, say); the others are added as R's evidence, after the fields.
approval_rows <- function(fields, state, stage, summary_extra = NULL) {
  x = if (is.function(summary_extra)) unlist(summary_extra(state, stage)) else NULL
  extra = as.character(x)
  nm = names(x) %||% rep("", length(extra))
  # An optional field nobody filled is left out: the summary shows what will be used.
  fs = purrr::keep(stage_fields(fields, state, stage), function(f)
    isTRUE(f$required) || !identical(field_slot(state, f$id)$status, "empty") || f$id %in% nm)
  wait = purrr::map_lgl(fs, function(f) field_waiting(state, f$id))
  fs = c(fs[!wait], fs[wait])
  ids = purrr::map_chr(fs, "id")
  ev = extra[!nm %in% ids]
  tibble::tibble(
    id = c(ids, rep(NA_character_, length(ev))),
    label = c(purrr::map_chr(fs, "label"), rep("Found", length(ev))),
    value = c(purrr::map_chr(fs, function(f)
      if (f$id %in% nm) paste(extra[nm == f$id], collapse = " ") else approval_value(f, state)), ev),
    by = c(purrr::map_chr(fs, function(f) { s = field_slot(state, f$id); if (identical(s$status, "empty")) "" else field_setter(s) }),
           rep("the tool", length(ev))),
    waiting = c(sort(wait), rep(FALSE, length(ev))))
}

# TRUE when the stage can be shown for approval: the stages before it are approved and their
#   approvals hold, nothing in it is stale, and every required field that applies is applied or
#   a gated proposal waiting for Approve.
approval_ready <- function(fields, state, stage) {
  fs = stage_fields(fields, state, stage)
  length(fs) > 0L &&
    all(purrr::map_lgl(stages_before(fields, stage), function(b) approval_holds(state, fields, b))) &&
    !any(purrr::map_lgl(fs, field_stale, state = state)) &&
    all(purrr::map_lgl(purrr::keep(fs, function(f) isTRUE(f$required)), function(f)
      !is.null(field_value(state, f$id)) || field_waiting(state, f$id)))
}

# The values of the stage in use, through field_value(), by field id.
approval_snapshot <- function(fields, state, stage) {
  fs = stage_fields(fields, state, stage)
  rlang::set_names(purrr::map(fs, function(f) field_value(state, f$id)), purrr::map_chr(fs, "id"))
}

# TRUE when the stage was approved, the values in use are still the ones approved, and every
#   earlier stage's approval holds. A proposal waiting on a field that holds leaves the value in
#   use, so it does not end the approval; one with holds = FALSE, or any applied change, does.
approval_holds <- function(state, fields, stage) {
  a = (state$approvals %||% list())[[stage]]
  !is.null(a) && identical(a$snapshot, approval_snapshot(fields, state, stage)) &&
    all(purrr::map_lgl(stages_before(fields, stage), function(b) approval_holds(state, fields, b)))
}

# Ready, and either not approved or with a proposal waiting: what R's summary is shown for.
approval_pending <- function(fields, state, stage)
  approval_ready(fields, state, stage) &&
    (!approval_holds(state, fields, stage) || any(purrr::map_lgl(stage_fields(fields, state, stage), function(f) field_waiting(state, f$id))))

# Why a stage is not ready for Approve, in words: an earlier stage not approved, a value
#   out of date, a required value not given (and what it waits for). character(0) when ready.
approval_missing <- function(fields, state, stage, stage_names = NULL) {
  lab = function(st) unname(stage_names[st] %||% st)
  before = purrr::keep(stages_before(fields, stage), function(b) !approval_holds(state, fields, b))
  fs = stage_fields(fields, state, stage)
  stale = purrr::keep(fs, field_stale, state = state)
  empty = purrr::keep(fs, function(f) isTRUE(f$required) && !field_stale(f, state) &&
                        is.null(field_value(state, f$id)) && !field_waiting(state, f$id))
  # A field the tool writes from the others is named only when nothing else is missing.
  if (length(before) || !all(purrr::map_lgl(c(stale, empty), field_composed))) {
    stale = purrr::discard(stale, field_composed)
    empty = purrr::discard(empty, field_composed)
  }
  c(purrr::map_chr(before, function(b) paste0("the earlier stage '", lab(b), "' is not approved")),
    purrr::map_chr(stale, function(f) paste0(f$label, " (out of date: set it again)")),
    purrr::map_chr(empty, function(f) paste0(f$label, if (!field_needs_met(f, state))
      paste0(" (waits for: ", paste(purrr::map_chr(unlist(f$needs), function(n) field_by_id(fields, n)$label %||% n), collapse = ", "), ")"))))
}

# What differs from the stage's last approval, by label only: up to three strings, "Added: ...",
#   "Changed: ..." and "Removed: ...". A field with a proposal waiting is changed, not removed.
approval_changes <- function(fields, state, stage) {
  a = (state$approvals %||% list())[[stage]]
  if (is.null(a)) return(character(0))
  now = approval_snapshot(fields, state, stage)
  ids = union(names(a$snapshot), names(now))
  changed = composed_if_alone(fields, purrr::keep(ids, function(id) !identical(a$snapshot[[id]], now[[id]])))
  how = purrr::map_chr(changed, function(id)
    if (field_waiting(state, id)) "Changed" else if (is.null(a$snapshot[[id]])) "Added"
    else if (is.null(now[[id]])) "Removed" else "Changed")
  labels = purrr::map_chr(changed, function(id) label_in_line(field_by_id(fields, id)$label %||% id))
  purrr::map_chr(intersect(c("Added", "Changed", "Removed"), how), function(k)
    paste0(k, ": ", paste(labels[how == k], collapse = ", "), "."))
}

# What the chat module records when it shows a stage's summary: the rows the analyst saw.
approval_shown <- function(state, stage, rows) {
  sm = shiny::isolate(state$summaries) %||% list()
  sm[[stage]] = list(rows = rows)
  state$summaries <- sm
}

APPROVE_NOT_READY <- "There is nothing to approve here yet: a value is still to be filled, a value is out of date, or an earlier step waits for its Approve."
APPROVE_CHANGED <- "The values changed after the summary you saw, so nothing was approved. The tool shows them again."

# The analyst's Approve of a stage, pressed on the strip under the chat (chat.R). Refused unless
#   the stage is ready and its rows are those of the last summary shown, so an old Approve never
#   approves new values. It confirms every proposal of the stage through field_confirm(), logged
#   "confirmed by Approve"; if R refuses one, it confirms none and says which. It then keeps the
#   values in use and logs "(approval) approved". Returns the problems; none means approved.
field_approve <- function(state, fields, stage, summary_extra = NULL) {
  if (!approval_ready(fields, state, stage)) return(APPROVE_NOT_READY)
  shown = ((state$summaries %||% list())[[stage]])$rows
  if (is.null(shown) || !identical(shown, approval_rows(fields, state, stage, summary_extra))) return(APPROVE_CHANGED)
  waiting = purrr::keep(stage_fields(fields, state, stage), function(f) field_waiting(state, f$id))
  refused = function(f, p) if (length(p)) paste0("The tool refused ", f$label, ": ", paste(p, collapse = " "))
  bad = unlist(purrr::map(waiting, function(f) refused(f, field_check(f, field_slot(state, f$id)$value, state))))
  if (length(bad)) return(paste("Nothing was approved.", bad))
  bad = unlist(purrr::map(waiting, function(f) refused(f, field_confirm(state, fields, f$id, event = "confirmed by Approve"))))
  if (length(bad)) return(paste("Not every value was confirmed.", bad))
  ap = state$approvals %||% list()
  ap[[stage]] = list(snapshot = approval_snapshot(fields, state, stage), time = format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
  state$approvals <- ap
  field_log(state, list(id = "(approval)", label = "(approval)", gated = FALSE), stage, "analyst", "approved")
  character(0)
}

# After an Approve, the stage's own step has run (mod_chat_server(approved =)): what it did to the
#   values in use is part of the analyst's approval, so they are kept as the approval's values again.
#   Called by chat.R only, right after that step. It confirms nothing and writes no field; nothing
#   happens to a stage that is not approved.
approval_keep <- function(state, fields, stage) {
  ap = shiny::isolate(state$approvals) %||% list()
  if (is.null(ap[[stage]])) return(invisible(FALSE))
  ap[[stage]]$snapshot = approval_snapshot(fields, state, stage)
  state$approvals <- ap
  invisible(TRUE)
}

# Start over, after the analyst confirms it on the strip: every field cleared with field_clear()
#   ("cleared: start over"), every approval and summary gone, the chat's memory starting after
#   this point (chat_from: LAST and the verbatim check read from it), restarts raised by one, and
#   "(start over)" logged. Results a tool has shown are its own: it marks them stale.
fields_restart <- function(state, fields) {
  purrr::walk(fields, function(f) field_clear(state, fields, f$id, "start over"))
  state$approvals <- NULL
  state$summaries <- NULL
  state$chat_from <- length(state$chat_log %||% list()) + 1L
  state$restarts <- (state$restarts %||% 0L) + 1L
  field_log(state, list(id = "(start over)", label = "(start over)", gated = FALSE), "", "analyst",
            "started over: every field and approval cleared")
  invisible(TRUE)
}
