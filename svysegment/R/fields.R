# fields.R: the fields the interview fills. A shared file: the same bytes in
#   template/ and in every tool (tests/contract.R checks it).
#   A tool declares its fields in one list, APP_FIELDS, in R/fields_<tool>.R.
#   Everything that writes a field goes through field_set(): R runs the
#   field's check, a value that fails is not written, a gated field waits for
#   field_confirm(), and every step is logged. A tool reads a field only through
#   field_value(), which returns nothing until the value is applied. A proposal
#   over a confirmed value leaves the confirmed value applied until Confirm
#   replaces it (Kevin's ruling, phase T6). The Confirm
#   button is drawn here and nowhere else. Function definitions and constants only.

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
#   use at once, as before T6 (phase T6 Part B, Kevin's ruling).
VERBATIM_REASON <- "Use the analyst's own words for this field, exactly as they typed them."

# What is wrong with a tool's declaration, field by field; character(0) when
#   nothing is. app.R stops on any problem, and so does the contract test.
fields_problems <- function(fields) {
  ids = purrr::map_chr(fields, function(f) as.character(f$id %||% "")[1])
  one = function(f) {
    id = as.character(f$id %||% "?")[1]
    p = c(
      paste0("lacks ", setdiff(FIELD_PARTS, names(f)), recycle0 = TRUE),
      if (!is.null(f$ask) && !(is.character(f$ask) && nzchar(f$ask[1]))) "has an empty ask",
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
      if (!is.null(f$unknown) && !(is.character(f$unknown) && length(f$unknown) == 1L && nzchar(f$unknown))) "has an unknown that is not one piece of text or NULL",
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

# What the analyst has typed in the chat this session.
analyst_words <- function(state)
  purrr::map_chr(purrr::keep(state$chat_log %||% list(), function(m) identical(m$who, "you")), function(m) m$text)

# Whether a value is found word for word in something the analyst typed.
verbatim_found <- function(value, state) {
  v = words_squash(format_value(value))
  nzchar(v) && any(purrr::map_lgl(analyst_words(state), function(m) grepl(v, words_squash(m), fixed = TRUE)))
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
                                        if (!is.null(why)) paste0("; set by R: ", why)))
  character(0)
}

# The analyst's Confirm on a proposed gated field, or R's, with why, when R set
#   it. The check runs again, since what it depends on may have changed since
#   the value was proposed. Confirm makes the proposal the applied value and
#   drops the one it replaces; a refused Confirm leaves that one applied.
field_confirm <- function(state, fields, id, by = "analyst", why = NULL) {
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
  field_log(state, f, s$value, by, if (is.null(why)) "confirmed" else paste("confirmed; set by R:", why))
  character(0)
}

# Who set a field, in the card's words.
field_setter <- function(s)
  if (identical(s$by, "chat")) "the chat" else if (identical(s$by, "R")) paste0("R: ", s$why %||% "") else "you"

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
#   waiting counts as applied. NULL when the interview has nothing left to ask.
field_next <- function(fields, state)
  purrr::detect(fields, function(f) isTRUE(f$required) && field_applies(f, state) && field_needs_met(f, state) &&
                  is.null(field_value(state, f$id)))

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

# The Confirm button. Drawn here only: no tool and no chat reply can draw one.
confirm_button <- function(input_id) actionButton(input_id, "Confirm", class = "btn-sm btn-success app-confirm")

# The input that fills a field by hand, what was set and by whom, and for a
#   proposed gated field R's check beside the Confirm button. evidence is what
#   the tool shows beside the proposal (R's own checks), drawn above Confirm.
#   control replaces the input and its button with the tool's own selectors,
#   which hand their value to field_set() (a map field, say).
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
      paste0("Proposed by ", field_setter(s), ": ", format_value(val), ". It is not applied until you confirm it.")
    else paste0("In use (set by ", field_setter(s$applied), "): ", format_value(used), ". Waiting for your Confirm, proposed by ",
                field_setter(s), ": ", format_value(val), ". The value in use stays until you confirm the new one."),
    confirmed = paste0(if (isTRUE(f$gated)) "Confirmed" else "Applied", " (set by ", field_setter(s), "): ",
                       format_value(val), "."))
  tags$div(class = paste("app-field", s$status),
    if (is.null(control)) input else control,
    tags$div(class = "d-flex align-items-center gap-2 flex-wrap",
             if (is.null(control))
               actionButton(ns(paste0("use_", f$id)), if (isTRUE(f$gated)) "Propose this value" else "Use this value",
                            class = "btn-sm"),
             tags$span(class = "small text-muted", who)),
    if (identical(s$status, "proposed"))
      tags$div(class = "app-proposal",
               tags$div(class = "small", tags$strong("R checked it: "), "no problems found."),
               evidence,
               confirm_button(ns(paste0("confirm_", f$id)))))
}

# The hand-filling and Confirm buttons of every field. The tool's tab draws
#   field_ui() with this module's namespace (NS(id)); this observes them.
mod_fields_server <- function(id, state, fields) {
  moduleServer(id, function(input, output, session) {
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
      if (isTRUE(f$gated))
        observeEvent(input[[paste0("confirm_", f$id)]], {
          p = field_confirm(state, fields, f$id)
          if (length(p)) showNotification(paste(p, collapse = " "), type = "warning")
        })
    })
  })
}
