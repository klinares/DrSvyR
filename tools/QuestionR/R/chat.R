# chat.R: the chat, docked on the right of every page. A shared file: the same
#   bytes in template/ and in every tool (tests/contract.R checks it).
#   The chat interviews the analyst and fills the fields of APP_FIELDS. One
#   model call per message. A reply is one JSON object of one of six types; R
#   checks it before anything is shown. A "set" goes through field_set(), so R
#   runs the field's check, and a gated field waits for the analyst's Approve
#   under R's summary, which no reply can press. The model is given the fields and
#   their state, the open card's facts as R wrote them, and the last few
#   exchanges; never a respondent row or a standard error. shinychat draws it;
#   each message is sent whole, after R has checked it, through md_text().
#   Function definitions and constants only.

# ---- the reflexes ------------------------------------------------------------------
# www/reflexes/interviewer.md is the interviewer's manner, the same in every
#   tool; a tool adds its own files beside it for its subject. Each file has
#   "## Reflexes" (one "### id" each, with When / Say / Never / Source lines) and
#   may have "## Prohibitions"; interviewer.md also has "## Persona". Sources
#   and HTML comments are for people and are never sent.
REFLEX_DIR <- file.path("www", "reflexes")

read_reflexes <- function(dir = REFLEX_DIR) {
  files = list.files(dir, pattern = "[.]md$", full.names = TRUE)
  files = c(files[basename(files) == "interviewer.md"], sort(files[basename(files) != "interviewer.md"]))
  if (!length(files) || basename(files[1]) != "interviewer.md")
    stop("The interviewer's reflexes are missing: ", file.path(dir, "interviewer.md"), call. = FALSE)
  parsed = purrr::map(files, function(path) {
    txt = paste(readLines(path, encoding = "UTF-8", warn = FALSE), collapse = "\n")
    lines = strsplit(gsub("(?s)<!--.*?-->", "", txt, perl = TRUE), "\n")[[1]]
    parts = split(lines, cumsum(grepl("^## ", lines)))
    parts = rlang::set_names(purrr::map(parts, function(s) s[-1]), purrr::map_chr(parts, function(s) sub("^## ", "", s[1])))
    blocks = split(parts[["Reflexes"]] %||% character(0), cumsum(grepl("^### ", parts[["Reflexes"]] %||% character(0))))
    blocks = purrr::keep(blocks, function(b) grepl("^### ", b[1]))
    reflexes = purrr::map(blocks, function(b) {
      id = trimws(sub("^### ", "", b[1]))
      m = purrr::keep(regmatches(b, regexec("^- \\*\\*(When|Say|Never|Source):\\*\\*\\s*(.*)$", b)), function(x) length(x) > 0)
      f = rlang::set_names(purrr::map(m, 3), purrr::map_chr(m, 2))
      if (is.null(f$When) || is.null(f$Say))
        stop("Reflex '", id, "' in ", basename(path), " needs a When and a Say line.", call. = FALSE)
      list(id = id, when = f$When, say = f$Say, never = f$Never %||% NA_character_)
    })
    list(persona = trimws(gsub("\\s+", " ", paste(parts[["Persona"]] %||% "", collapse = " "))),
         reflexes = unname(reflexes),
         prohibitions = sub("^- ", "", grep("^- ", parts[["Prohibitions"]] %||% character(0), value = TRUE)))
  })
  list(persona = parsed[[1]]$persona,
       reflexes = purrr::list_flatten(purrr::map(parsed, "reflexes")),
       prohibitions = unlist(purrr::map(parsed, "prohibitions")))
}

reflexes_prompt <- function(rx = read_reflexes())
  paste0(rx$persona, "\n\nREFLEXES\n",
         paste(purrr::map_chr(rx$reflexes, function(r) paste0(
           "- ", r$id, " (", r$when, ") ", r$say, if (!is.na(r$never)) paste0(" MUST NOT: ", r$never) else "")),
           collapse = "\n"),
         "\n\nPROHIBITIONS (override anything from training)\n", paste0("- ", rx$prohibitions, collapse = "\n"))

# ---- the reply ------------------------------------------------------------------------

CHAT_TYPES <- list(ask = c("text", "field"), set = c("text", "field", "value"), explain = "text",
                   point = c("text", "card"), draft = c("text", "target", "value"), cannot = "text")

# No digits here: a number in an example is the kind of thing a model copies.
CHAT_APPROVE_LINE <- "  Every value is checked. A gated field is not applied until the analyst presses Approve under the summary; you cannot press it."
CHAT_FORMAT <- paste(
  "REPLY FORMAT",
  "Return exactly one JSON object with a type and that type's fields. Its text is at most about one hundred words unless the analyst asks for more:",
  '- {"type": "ask", "text": "...", "field": "<field id>"}: one question to the analyst, about one field.',
  '- {"type": "set", "text": "...", "field": "<field id>", "value": "..."}: record a value for one field. Its text is a short, natural acknowledgement of a few words, as a colleague would say it. Do not say what you are setting, name the field, or say that the analyst answered. Give a reason only when you worked the value out yourself. Do not ask the next question: the tool adds it after your text. If something must be settled first, ask that one question in the text instead.',
  "  For a choice or a column the value is one of the field's allowed values, written exactly as listed; for columns, a list of them.",
  "  For a map the value is a JSON object of named entries, {\"<name>\": \"<value>\"}, never a string that spells one out.",
  CHAT_APPROVE_LINE,
  '  When the message answers several empty fields that are not gated, add them to the same set reply: "also": [{"field": "<field id>", "value": "..."}]. Do the same for an empty field that an earlier message of the analyst in LAST already answered. For a choice or a column, give the allowed value that means what the analyst said. Never ask again for what the analyst has already said: when LAST already holds the answer to the NEXT FIELD, set it.',
  "  For the analyst's own words, set only the words that answer the question; leave out words such as again, yes or correct.",
  "LEAD THE INTERVIEW",
  "  You are the expert; the analyst should not have to drive. When FIELDS or FACTS let you work out a value (from the file's name, its labels, the columns, or what the analyst said), propose it with a set reply and say why in one sentence, rather than asking an open question. Ask only for what you cannot work out, one short question at a time, offering your best guess for the analyst to confirm.",
  "  Conduct it as a trained survey interviewer does: one question per turn, worded so a plain yes or no answers it; a short acknowledgement, never a restatement of what was just said; read back only a value the analyst should check.",
  "  A yes, ok, sure or go ahead answers your last question or the tool's: act on it at once. An answer that answers it in other words (keep going, these work for me) is a yes too.",
  "  When an answer in the analyst's own words is too vague to use (it does not say which group, which direction or compared with what), probe once with a neutral question that suggests no answer, then take what they say.",
  "  Do not say how, where or when to approve: the note under your reply says it. Do not repeat what the note says.",
  "  Where a reflex sends the analyst to a button on a card (to confirm a value, or to fit or run a step), it means the one Approve under the summary in this chat: never name any other button or say on its card; leave that sentence out, since the note says where Approve is, and keep the rest of the reflex (the alternative to rule out).",
  "  The question that ends your last reply, or is in the tool's note, is yours: a yes there is a yes to it.",
  '- {"type": "explain", "text": "..."}: a few sentences about the open card, from FACTS only.',
  '- {"type": "point", "text": "...", "card": "<card id>"}: send the analyst to a card.',
  '- {"type": "draft", "text": "...", "target": "<what it is for>", "value": "..."}: prose for the analyst to accept or edit.',
  '- {"type": "cannot", "text": "..."}: what you cannot do here, and why.', sep = "\n")

# A set reply's "also": other fields the same answer gave, [{"field": "...", "value": "..."}].
#   Only fields that are not gated and have no box of their own; each goes through
#   field_set() and R's checks. Returns the labels applied.
#   A value R refuses is left for its own question; field_set() writes the refusal to the decision log.
also_values <- function(also, fields, state) {
  if (!is.list(also) || !length(also)) return(list())
  if (!is.null(also$field)) also = list(also)
  purrr::compact(purrr::map(utils::head(also, 6L), function(a) {
    f = if (is.list(a)) field_by_id(fields, as.character(a$field %||% "")[1])
    if (is.null(f) || isTRUE(f$gated) || field_own_box(f) || !field_applies(f, state) ||
        !identical(field_slot(state, f$id)$status, "empty")) return(NULL)
    v = if (identical(f$type, "columns")) unlist(a$value) else if (identical(f$type, "map")) a$value else unlist(a$value)[1]
    if (length(v)) list(f = f, v = v)
  }))
}

chat_also <- function(also, fields, state)
  as.character(unlist(purrr::map(also_values(also, fields, state), function(a) {
    p = field_set(state, fields, a$f$id, a$v, by = "chat")
    if (!length(p) && is.null(attr(p, "note"))) paste0(a$f$label, ": ", format_value(a$v))
  })))

chat_system_prompt <- function(rx = read_reflexes()) paste0(reflexes_prompt(rx), "\n\n", CHAT_FORMAT)

# The fields and their state: the chat's memory. The next field to ask about
#   comes last. The gate is Approve; an APPROVAL line per stage and, after
#   Change something, a CHANGE line come before it. An own_box field says so:
#   the chat points to its box.
fields_block <- function(fields, state) {
  gate = "Approve"
  one = function(f) {
    s = field_slot(state, f$id)
    ch = field_choices(f, state)
    paste0("- ", f$id, ": ", f$label, " | card ", f$card, " | ", f$type,
           if (isTRUE(f$gated)) " | gated (needs the analyst's Approve)" else " | not gated",
           if (isTRUE(f$required)) " | required" else " | optional",
           " | ", if (field_composed(f) && !identical(s$status, "empty"))
                     paste0("written by the tool from the other fields",
                            if (identical(s$status, "proposed")) paste0(", awaiting ", gate))
                   else switch(s$status, empty = "empty",
                         proposed = if (is.null(field_value(state, f$id)))
                           paste0("proposed by ", s$by, ", awaiting ", gate, ": ", format_value(s$value))
                         else paste0("applied: ", format_value(field_value(state, f$id)), "; a proposal by ", s$by,
                                     " waits for ", gate, ": ", format_value(s$value)),
                         confirmed = paste0(if (field_stale(f, state)) "stale, was " else "applied: ", format_value(s$value))),
           if (length(ch)) paste0(" | allowed values: ", paste(ch, collapse = ", ")),
           if (field_verbatim(f)) " | the analyst's own words: set what they typed, leaving out filler, or your question's words when they answered it with a plain yes",
           if (!is.null(f$unknown)) paste0(" | accepts not known as: ", f$unknown)
           else " | cannot go on without an answer",
           if (field_own_box(f)) " | pasted in its box on the page: point to it",
           if (!field_needs_met(f, state)) paste0(" | waits for: ", paste(unlist(f$needs), collapse = ", ")),
           if (!field_applies(f, state)) " | does not apply now: do not ask about it or set it")
  }
  stages = fields_stages(fields)
  approval = function(st) paste0("APPROVAL", if (length(stages) > 1L) paste0(" (", st, ")"), ": ",
    if (approval_pending(fields, state, st) && !is.null((state$summaries %||% list())[[st]]))
      "The summary of these values has been shown; it waits for the analyst's Approve, which you cannot press."
    else if (approval_holds(state, fields, st)) "approved by the analyst."
    else {
      m = approval_missing(fields, state, st)
      if (length(m)) paste0("not yet; before the summary can be shown the tool needs: ", paste(m, collapse = "; "),
                            ". Ask for these, one at a time; do not tell the analyst to approve yet.")
      else "not yet: the summary comes next."
    })
  nx = field_ask_next(fields, state)
  paste(c(purrr::map_chr(fields, one), "",
          purrr::map_chr(stages, approval),
          if (!is.null(state$change_pending))
            "CHANGE: the analyst pressed Change something; this message says which value to change. Ask for its new value, or set it from what they said, and leave every other field as it is.",
          if (is.null(nx)) (if (is.null(field_next(fields, state))) "NEXT FIELD: none; every required field is applied." else "NEXT FIELD: none until the analyst approves the summary of the step in hand; do not ask about a later step.")
          else paste0("NEXT FIELD: ", nx$id, " (ask: ", field_ask(nx, state), ")")), collapse = "\n")
}

# Four delimited blocks. Labels, typed context and the message are untrusted
#   text, so the delimiters are taken out of them first.
chat_prompt <- function(fields_txt, facts, last, message) {
  block = function(name, x) paste0(name, "\n<<<\n", gsub("<<<|>>>", "", x), "\n>>>")
  paste(block("FIELDS", fields_txt), block("FACTS", facts), block("LAST", last %||% "None."),
        block("MESSAGE", message), sep = "\n\n")
}

# What is wrong with a reply: an unknown type, a missing part, a field that does
#   not exist, a set whose value fails R's check (field = its id, so the caller
#   can say which field could not be filled), or a number not in the evidence.
#   unknown begins the fault a number not in the evidence is sent back with.
chat_problems <- function(obj, evidence, fields, state, unknown = CHAT_UNKNOWN_NUMBERS) {
  type = as.character(obj$type %||% "")[1]
  need = CHAT_TYPES[[type]]
  if (is.null(need) || !nzchar(type))
    return(list(problem = paste0("'", type, "' is not one of the reply types: ", paste(names(CHAT_TYPES), collapse = ", "), ".")))
  miss = purrr::keep(need, function(p) !length(unlist(obj[[p]])) || !nzchar(paste(unlist(obj[[p]]), collapse = "")))
  if (length(miss)) return(list(problem = paste0("A '", type, "' reply needs: ", paste(miss, collapse = ", "), ".")))
  if (type %in% c("ask", "set")) {
    f = field_by_id(fields, as.character(obj$field)[1])
    if (is.null(f)) return(list(problem = paste0("There is no field '", obj$field, "'.")))
    if (type == "set") {
      v = if (identical(f$type, "columns")) unlist(obj$value) else if (identical(f$type, "map")) obj$value else unlist(obj$value)[1]
      p = field_check(f, v, state, by = "chat")
      if (length(p)) return(list(problem = paste0("The tool refused the value for '", f$id, "': ", paste(p, collapse = " ")), field = f$id))
    }
  }
  bad = unknown_numbers(paste(c(obj$text, if (type == "draft") obj$value), collapse = " "), evidence)
  if (length(bad)) return(list(problem = paste0(unknown, paste(bad, collapse = ", "), ".")))
  # Last, so that extra = TRUE means nothing else is wrong: an "also" value R would refuse.
  if (type == "set") {
    refused = purrr::compact(purrr::map(also_values(obj$also, fields, state), function(a) {
      p = field_check(a$f, a$v, state, by = "chat")
      if (length(p)) paste0("'", a$f$id, "': ", paste(p, collapse = " "))
    }))
    if (length(refused))
      return(list(problem = paste0("The tool refused a value in also, for ", paste(unlist(refused), collapse = "; "),
                                   " Give a value the field takes, or leave that field out of also."), extra = TRUE))
  }
  list()
}

# The fault a number not in the evidence is sent back with: by default the
#   evidence is the prompt, FIELDS, FACTS and the messages; a tool that passes
#   mod_chat_server(evidence =) has its own, and CHAT_UNKNOWN_OWN says so.
CHAT_UNKNOWN_NUMBERS <- "These numbers are not in FIELDS or FACTS: "
CHAT_UNKNOWN_OWN <- "These numbers are not values the analyst typed, confirmed or has waiting for Confirm: "

# One message: a call, and one retry naming what was wrong (a refused "also" value too). A set refused twice
#   becomes "could not fill this", for the analyst to fill by hand; any other
#   second failure becomes cannot. ask(prompt, system_prompt) makes the call.
chat_reply <- function(prompt, evidence, fields, state, ask, system_prompt = chat_system_prompt(), unknown = CHAT_UNKNOWN_NUMBERS) {
  one = function(p) {
    obj = tryCatch(ask(p, system_prompt), error = function(e) e)
    if (inherits(obj, "error")) return(list(problem = conditionMessage(obj), retry = FALSE))
    c(list(obj = obj, retry = TRUE), chat_problems(obj, evidence, fields, state, unknown))
  }
  r = one(prompt)
  if (is.null(r$problem)) return(r$obj)
  first = r
  if (r$retry)
    r = one(paste0(prompt, "\n\nYOUR LAST REPLY COULD NOT BE USED\n", r$problem, "\nReply again, without that fault."))
  #   A second reply whose only fault is an "also" value is used: that value is left out and logged.
  if (is.null(r$problem) || isTRUE(r$extra)) return(c(r$obj, list(sent_back = first$problem)))
  f = field_by_id(fields, r$field %||% first$field %||% "")
  if (!is.null(f))
    return(list(type = "cannot", could_not = f$id, sent_back = first$problem,
                text = paste0("I could not fill ", f$label, ": ", sub("^The tool refused the value for '[^']*': ", "", r$problem),
                              " Please fill it by hand on its card.")))
  list(type = "cannot", text = paste("No usable reply:", substr(r$problem, 1, 300)))
}

# ---- showing a message -------------------------------------------------------------------
# shinychat draws a message as markdown with raw HTML on and no sanitiser. So
#   every text it is sent (a reply, a label, a value from the analyst's file,
#   R's own note) passes through md_text() first, and the one call that appends
#   is in chat_show(). md_text() is chaRt's (chaRt/R/ui.R), unchanged:
#   every ASCII punctuation mark gets a backslash, the one CommonMark escape
#   that stops every emphasis, link, image, code, list, heading and table; "&",
#   "<" and ">" become entities, so no tag can start. shinychat's browser code
#   still turns http://, https://, www. and e-mail addresses into links after
#   undoing the escapes, so the one mark that completes an address (the ":"
#   after http or https, the "." after www, the "@") is written inside a <span>.
#   The reader sees the text as it was.
md_text <- function(x) {
  escaped = htmltools::htmlEscape(gsub("([!\"#$%'()*+,./:;=?\\[\\\\\\]^_`{|}~-])", "\\\\\\1", as.character(x), perl = TRUE))
  gsub("@", "<span>@</span>", gsub("(?i)(https?|www)(\\\\[:.])", "\\1<span>\\2</span>", escaped, perl = TRUE), fixed = TRUE)
}

# A chat message as shinychat is sent it: the text, then R's note under it in
#   italics. Both escaped; the asterisks are the only markdown added.
chat_markdown <- function(text, note = NULL)
  paste(c(md_text(paste(text, collapse = " ")), if (!is.null(note)) paste0("*", md_text(note), "*")), collapse = "\n\n")

# Clickable suggestions: shinychat draws a markdown list whose every item is a
#   span of class "suggestion" as a card; class "submit" sends the text as the
#   analyst's message on a click, and data-suggestion is the text sent. The text
#   is escaped for both places it lands: as an attribute value and as markdown.
#   (chaRt's suggestion_list(), unchanged.)
suggestion_list <- function(texts)
  paste0("- <span class=\"suggestion submit\" data-suggestion=\"", htmltools::htmlEscape(texts, attribute = TRUE), "\">", md_text(texts), "</span>",
         collapse = "\n")

# What a tool's R says in the chat, as shinychat is sent it. text is a list of
#   paragraphs; a paragraph of more than one piece is a list, a piece to a line.
#   Every piece is escaped; the list marks, the asterisks of the note and the
#   suggestions' markup are the only markdown added.
chat_tell_markdown <- function(text, note = NULL, suggestions = character(0)) {
  para = function(p) if (length(p) > 1L) paste0("- ", md_text(p), collapse = "\n") else md_text(p)
  paste(c(purrr::map_chr(as.list(text), para), if (!is.null(note)) paste0("*", md_text(note), "*"),
          if (length(suggestions)) suggestion_list(suggestions)), collapse = "\n\n")
}

# How a tool's R says something in the chat: R's own words (what was read, the
#   problems, a ready line) or a reply of its own, with suggestions. It is put on
#   state$chat_tells, and the chat module shows it, escaped, through the one
#   append. A tool file never appends to the chat itself.
chat_tell <- function(state, text, note = NULL, suggestions = character(0))
  state$chat_tells <- c(shiny::isolate(state$chat_tells),
                        list(list(text = text, note = note, suggestions = as.character(suggestions))))

# A text sent as a message, as if the analyst had pressed a suggestion that
#   holds it (a question a tool offers, say). It is recorded as offered first,
#   so it is logged "suggestion", never "you". The chat module sends it.
chat_send <- function(state, text)
  state$chat_sends <- c(shiny::isolate(state$chat_sends), trimws(as.character(text)))

# The words shown in the chat's empty box. Setting them sends nothing.
chat_placeholder <- function(state, text) state$chat_placeholder <- as.character(text)

# What a tool's own turn says when it has no key and a message needs the model
#   (chaRt's); the shared chat itself says CHAT_NEEDS_KEY_HAND, below.
CHAT_NEEDS_KEY <- "The chat needs a key: paste one on Start here. Every field can also be filled by hand on its card."

# The one append. The analyst's own messages are drawn by shinychat as they
#   are typed, so only the chat's are sent.
chat_show <- function(content, session = getDefaultReactiveDomain())
  shinychat::chat_append_message("chat", list(role = "assistant", content = content), chunk = FALSE, session = session)

# The message when R fails inside the chat's handler; the error's first line follows.
CHAT_R_ERROR <- "Something went wrong, so nothing was changed: "

# ---- the interview: R's summary, Approve, Change something, start over (T8) -----------------
# R's words in the interview, the same in every tool. No digits, so a model copies none.
SUMMARY_HEAD <- "Summary"
SUMMARY_NOTE <- "Nothing waiting here is used until you press Approve, under the conversation. To change a value, press Change something."
APPROVE_NOTHING <- "There is nothing waiting for your Approve now."
APPROVED_LINE <- "Approved."
CHANGE_ASK <- "Which value do you want to change?"
RESTART_ASK <- "Start over? Every field and every approval is cleared, and the chat forgets the conversation. Results already shown stay on the page, marked stale, and stay in the report. Press Start over below to go ahead, or Keep going."
RESTARTED <- "Started over."
KEPT_GOING <- "Nothing was changed. Carry on where you were."
CHAT_NEEDS_KEY_HAND <- "The chat needs a key: paste one on Start here, or choose Fill in by hand on the tool's tab."
# The words that bring R's start-over question, whole words, any case.
RESTART_WORDS <- "(?i)\\b(start\\s+over|start\\s+again|restart|go\\s+back\\s+to\\s+the\\s+beginning|begin\\s+again)\\b"

restart_said <- function(msg) grepl(RESTART_WORDS, msg, perl = TRUE)

# A message that only says approve: R answers it, with no model call. A message can never approve.
APPROVE_WORDS <- "(?i)^\\s*(yes,?\\s+)?(i\\s+)?(approve|approved|confirm|confirmed)(\\s+(it|this|that|all|them|these|the\\s+\\w+))?\\s*[.!]*\\s*$"
approve_said <- function(msg) grepl(APPROVE_WORDS, msg, perl = TRUE)

# The gate every typed message passes unless the tool gives its own: a run of seven or
#   more digits could identify a respondent. A total written with commas passes.
chat_gate <- function(text) gsub("[0-9]{7,}", "[removed]", text)
CHAT_GATED_NOTE <- "Something in your message was taken out before it was sent, in case it identified a respondent. If it was a total, write it with commas, for example 12,500,000."
APPROVE_IS_BUTTON <- "To approve, press the green Approve button under this conversation. Typing cannot approve."
APPROVE_NOT_YET <- "There is nothing to approve yet. The summary appears, with the Approve button, once the tool has"

# ---- the module ------------------------------------------------------------------------

# A Start over button in the header, and under the conversation the strip,
#   where R draws Approve and Change something, or Start over and Keep going,
#   only while they apply. These are the only Approve and Start over buttons; no
#   reply and no tool file can draw or press one. A tool may also have the strip
#   draw a button to one of its tabs (mod_chat_server(go_to =)). title, intro and placeholder,
#   when given, replace the chat's own.
mod_chat_ui <- function(id, title = NULL, intro = NULL, placeholder = NULL) {
  ns <- NS(id)
  div(class = "ws-chat app-interview",
      div(class = "app-chat-head d-flex align-items-center gap-2",
          tags$strong(class = "ws-chat-title", title %||% "The interviewer"),
          actionButton(ns("restart"), "Start over", class = "btn-sm app-restart ms-auto")),
      tags$p(class = "small text-muted mt-1", intro %||% paste0(
             "It asks for what the work needs and fills the fields. Every value is checked and shown to you. ",
             "Nothing that can change a result is used until you press Approve, under the conversation.")),
      shinychat::chat_ui(ns("chat"), width = "100%", height = "auto", fill = TRUE,
                         placeholder = placeholder %||% "Answer, or ask a question"),
      uiOutput(ns("strip"), class = "app-strip"))
}

# facts(state) is the open card's facts, as the tool's R writes them. ask is the
#   call; the default sends it to the model with the session's key, and a test
#   passes a stub. state$chat_calls counts the messages that reached it.
#   state$chat_log is the record: who, text, note, kind, and for the chat's
#   messages `shown`, the markdown sent to shinychat. The verbatim check reads
#   the analyst's messages from it.
# own, optional, is the tool's own turn: own(message, state, who) returns NULL
#   when the message is not the tool's, and the interviewer answers it; else the
#   tool has answered it (with its own call, if any) and the interviewer is not
#   called, so it is still one model call per message. What the tool returns,
#   list(text, note, suggestions), and what it put through chat_tell(), is shown;
#   a turn of the tool's must say something, or shinychat's box stays locked.
#   A message sent by pressing a suggestion (any text the chat has offered as
#   one) is logged with who "suggestion", not "you": it is not the analyst's own
#   words, and the verbatim check reads only "you".
# evidence, optional, is what a number in the interviewer's reply may be:
#   NULL, the system prompt, FIELDS, FACTS, the last messages and this message,
#   as before; a function, evidence(state) returns the values a reply's numbers
#   must be found in, in place of all of those. The retry and "No usable reply"
#   are the same either way.
# gate, optional, is what of a text may be used: gate(text, state) returns the text a model
#   may see, one for each string of a character vector; NULL is chat_gate(). Three things
#   pass it. The typed message passes first, so the log and the tool's own turn hold only
#   what it returned; when it changed the message, R says CHAT_GATED_NOTE, with no model
#   call: the note is kept on the analyst's own entry in state$chat_log, so it comes between
#   no question and its answer. FIELDS (which holds the fields' values, typed on the cards
#   or set by the chat) and LAST (the recent messages) pass it when this module builds the
#   interviewer's prompt. FACTS does not pass it, and nor does anything a tool's own turn
#   or an evidence function reads for itself.
# The interview (T8), the only flow:
#   - R posts its summary of a stage (approval_rows()) once for each new set of rows
#     of a stage that is ready and not approved (approval_pending()), through
#     chat_tell(), with no model call and with or without a key;
#   - the strip's Approve calls field_approve(); then approved(stage, state), the
#     tool's step after an Approve, runs and returns R's line ("Approved. Run is
#     ready on the Questions tab."); NULL or "" says "Approved.";
#   - Change something asks which value, with the labels as suggestions, and the
#     next message goes to the interviewer with a CHANGE line in FIELDS;
#   - the header's Start over, or a message that says start over (RESTART_WORDS),
#     brings R's question, before the tool's own turn and the key check, with no
#     model call; only the strip's Start over then resets (fields_restart()), and
#     R says "Started over." and asks the first question.
# stages, optional: the labels of the stages for the summary's heading, a
#   character vector named by stage id, the stages of fields in their order.
# summary_extra, optional: summary_extra(state, stage) returns words for the
#   summary (approval_rows()).
# box_asks, optional: box_asks(state) says whether R asks the next question after a box on
#   the page is filled. NULL: always. A tool whose own turn fills the remaining fields
#   returns FALSE once it has what it needs, so R does not ask what the tool will find.
# go_to, optional: go_to(state) returns NULL, or list(label, tab) for a button the strip draws when
#   nothing waits for Approve and nothing is missing; pressing it shows that tab of the page
#   (app_shell()'s "stage"), and does nothing else.
mod_chat_server <- function(id, state, fields, facts, ask = NULL, max_exchanges = 3L, own = NULL, evidence = NULL,
                            stages = NULL, approved = NULL, summary_extra = NULL, gate = NULL, box_asks = NULL,
                            go_to = NULL) {
  if (!is.null(stages) && !identical(names(stages), fields_stages(fields)))
    stop("mod_chat_server(stages =) must be named by the stages of APP_FIELDS, in their order: ",
         paste(fields_stages(fields), collapse = ", "), call. = FALSE)
  moduleServer(id, function(input, output, session) {
    needs_key = is.null(ask)
    ask = ask %||% function(prompt, system_prompt) llm_json(prompt, system_prompt, key_in_force(session$token))
    log_show = function(entry, shown) {
      state$chat_log <- c(shiny::isolate(state$chat_log), list(c(entry, list(shown = shown))))
      if (length(entry$suggestions)) offer(entry$suggestions)
      if (!is.null(shown)) chat_show(shown, session)
      invisible()
    }
    say = function(who, text, note = NULL, kind = NULL)
      log_show(list(who = who, text = text, note = note, kind = kind), if (identical(who, "chat")) chat_markdown(text, note))
    tell = function(x) log_show(list(who = "tool", text = paste(unlist(x$text), collapse = " "), note = x$note, kind = "tool", suggestions = x$suggestions),
                                chat_tell_markdown(x$text, x$note, x$suggestions))
    flush_tells = function() {
      pending = shiny::isolate(state$chat_tells)
      state$chat_tells <- NULL
      purrr::walk(pending, tell)
    }
    observeEvent(state$chat_tells, flush_tells(), ignoreNULL = TRUE)
    # Offered texts are kept trimmed, and a message is trimmed before it is compared.
    offer = function(texts) state$chat_offered <- union(shiny::isolate(state$chat_offered), trimws(texts))
    observeEvent(state$chat_sends, {
      pending = shiny::isolate(state$chat_sends)
      state$chat_sends <- NULL
      offer(pending)
      purrr::walk(pending, function(x) shinychat::update_chat_user_input("chat", value = x, submit = TRUE, session = session))
    }, ignoreNULL = TRUE)
    observeEvent(state$chat_placeholder, shinychat::update_chat_user_input("chat", placeholder = state$chat_placeholder, session = session))
    # The chat opens the conversation itself, with the first field's question.
    observeEvent(TRUE, once = TRUE, {
      nx = field_ask_next(fields, state)
      if (!is.null(nx)) say("chat", field_ask(nx, state))
    })
    # When the analyst fills a box on the page (an own_box field), R says what it read and
    #   asks the next question at once, with no model call, so the interview goes on.
    own_ids = purrr::map_chr(purrr::keep(fields, field_own_box), "id")
    own_values = reactive(purrr::map(rlang::set_names(own_ids), function(id) field_value(state, id)))
    own_said = reactiveVal(list())
    observeEvent(own_values(), ignoreInit = TRUE, {
      v = own_values()
      before = own_said()
      own_said(v)
      given = purrr::keep(own_ids, function(id) !is.null(v[[id]]) && !identical(v[[id]], before[[id]]) &&
                            !identical(field_slot(state, id)$by, "chat"))
      if (!length(given)) return()
      f = field_by_id(fields, utils::tail(given, 1L))
      nx = if (is.null(box_asks) || isTRUE(box_asks(state))) field_ask_next(fields, state)
      r_tell(c(paste0("The tool has ", f$label, ": ", ended(approval_show(f, v[[f$id]]))),
               if (!is.null(nx)) field_ask(nx, state)))
    })
    clean = function(x) tryCatch(if (is.null(gate)) chat_gate(x) else gate(x, state), error = function(e) NULL)
    observeEvent(input$chat_user_input, {
      typed = trimws(input$chat_user_input %||% "")
      if (!nzchar(typed)) return(say("chat", "Type an answer or a question."))
      # The gate comes first. If it fails, nothing of the message is used, and R's error,
      #   which could quote it, is not shown.
      msg = clean(typed)
      if (is.null(msg)) return(say("chat", paste0(CHAT_R_ERROR, "the message could not be checked.")))
      changed = !identical(msg, typed)
      # A pressed suggestion stays one even when the gate changed it: it is not the analyst's words.
      who = if (any(c(typed, msg) %in% shiny::isolate(state$chat_offered))) "suggestion" else "you"
      log_show(list(who = who, text = msg, note = if (changed) CHAT_GATED_NOTE, kind = NULL),
               if (changed) chat_markdown(CHAT_GATED_NOTE))
      # Whatever goes wrong in R ends in a message, so shinychat's box, which
      #   stays locked until the chat answers, is never left locked.
      tryCatch(answer(msg), error = function(e)
        say("chat", paste0(CHAT_R_ERROR, strsplit(conditionMessage(e), "\n")[[1]][1] %||% "")))
    })
    answer = function(msg) {
      if (restart_said(msg)) return(ask_restart())
      if (approve_said(msg)) return(answer_approve())
      if (is.function(own) && is.null(state$change_pending)) {
        who = utils::tail(shiny::isolate(state$chat_log), 1L)[[1]]$who
        mine = withProgress(message = "Working", value = 0.5, own(msg, state, who))
        flush_tells()
        if (!is.null(mine)) return(if (length(unlist(mine$text)) || length(mine$suggestions)) tell(mine) else invisible())
      }
      if (needs_key && !isTRUE(state$key_ok)) {
        nx = field_ask_next(fields, state)
        return(say("chat", paste(CHAT_NEEDS_KEY_HAND,
                                 if (!is.null(nx)) paste("Next:", field_ask(nx, state)) else "")))
      }
      # LAST: the messages since the last start over (state$chat_from).
      log_all = state$chat_log
      log = utils::tail(log_all[seq_along(log_all) >= (state$chat_from %||% 1L)], 2L * max_exchanges + 1L)
      #   R's note under a chat reply is part of what the analyst answers, so it goes with that reply.
      last = paste(purrr::map_chr(log[-length(log)], function(m)
        paste0(m$who, ": ", m$text, if (identical(m$who, "chat") && length(m$note) && nzchar(m$note[1])) paste0(" [the tool's note: ", m$note[1], "]"))),
        collapse = "\n")
      said = clean(c(fields_block(fields, state), last))
      if (is.null(said)) stop("the conversation could not be checked.", call. = FALSE)
      ftxt = said[1]
      last = said[2]
      state$change_pending <- NULL
      ftext = facts(state)
      system = chat_system_prompt()
      prompt = chat_prompt(ftxt, ftext, last, msg)
      state$chat_calls <- (state$chat_calls %||% 0L) + 1L
      ev = if (is.function(evidence)) paste(as.character(unlist(evidence(state))), collapse = " ")
           else paste(system, ftxt, ftext, last, msg)
      unknown = if (is.function(evidence)) CHAT_UNKNOWN_OWN else CHAT_UNKNOWN_NUMBERS
      rep = withProgress(message = "The chat is answering", value = 0.5,
                         chat_reply(prompt, ev, fields, state, ask, system, unknown))
      state$chat_last <- rep
      if (identical(rep$type, "set")) {
        f = field_by_id(fields, rep$field)
        v = if (identical(f$type, "columns")) unlist(rep$value) else if (identical(f$type, "map")) rep$value else unlist(rep$value)[1]
        p = field_set(state, fields, f$id, v, by = "chat")
        # A value set without trouble needs no note: the reply's own words acknowledge it.
        note = if (length(p)) paste("It was refused:", paste(p, collapse = " "))
               else if (!is.null(attr(p, "note"))) paste(attr(p, "note"), "Nothing was changed.")
               else if (isTRUE(f$gated)) paste0("Proposed for ", f$label, ". It waits for your Approve, under the summary in the chat.")
        # One answer can hold several values: the reply's "also" sets other fields that are
        #   not gated, each through field_set() and R's checks; a refused one is left for its question.
        chat_also(rep$also, fields, state)
        # The interview goes on: when the reply asks nothing, R ends it with the next question.
        nx = if (!length(p) && is.null(attr(p, "note"))) field_ask_next(fields, state)
        text = if (!is.null(nx) && !grepl("?", rep$text, fixed = TRUE)) paste(rep$text, field_ask(nx, state)) else rep$text
        return(say("chat", text, note, "set"))
      }
      if (identical(rep$type, "point")) state$open_card <- as.character(rep$card)[1]
      if (identical(rep$type, "draft")) return(say("chat", rep$text, paste0("Draft (", rep$target, "): ", rep$value), "draft"))
      say("chat", rep$text, NULL, rep$type)
    }

    # ---- the interview (T8) ----
    # R's own words in the chat: through chat_tell(), escaped, shown at once.
    r_tell = function(text, note = NULL, suggestions = character(0)) {
      chat_tell(state, purrr::compact(as.list(text)), note, suggestions)
      flush_tells()
    }
    stage_label = function(st) if (!is.null(stages)) unname(stages[[st]]) else if (length(fields_stages(fields)) > 1L) st else ""
    summary_text = function(st, rows) {
      lab = stage_label(st)
      ch = approval_changes(fields, state, st)
      fr = rows[!is.na(rows$id), ]
      ex = rows[is.na(rows$id), ]
      # A field's line: "label: value", with who set it only when the tool did; a field the tool
      #   writes from the others is its own sentence.
      line = function(id, label, value, by) {
        f = field_by_id(fields, id)
        if (field_composed(f)) return(paste(f$composed(state), collapse = " "))
        paste0(label, ": ", value, if (startsWith(by, "the tool")) paste0(" (set by ", by, ")"))
      }
      list(paste0(SUMMARY_HEAD, if (nzchar(lab)) paste0(", ", lab), ": check each value, then press Approve under the conversation, or Change something."),
           if (length(ch)) paste("Since your last Approve:", paste(ch, collapse = " ")),
           if (nrow(fr)) purrr::pmap_chr(fr[c("id", "label", "value", "by")], line),
           if (nrow(ex)) paste0(ex$label, ": ", ex$value))
    }
    post_summaries = function() purrr::walk(fields_stages(fields), function(st) {
      if (!approval_pending(fields, state, st)) return(invisible())
      rows = approval_rows(fields, state, st, summary_extra)
      if (identical(rows, (shiny::isolate(state$summaries) %||% list())[[st]]$rows)) return(invisible())
      approval_shown(state, st, rows)
      r_tell(summary_text(st, rows), SUMMARY_NOTE)
    })
    # The stage the strip's Approve is for: the first one waiting whose summary is the one shown.
    strip_stage = function() purrr::detect(fields_stages(fields), function(st)
      approval_pending(fields, state, st) &&
        identical((state$summaries %||% list())[[st]]$rows, approval_rows(fields, state, st, summary_extra)))
    ask_restart = function() {
      state$restart_asked <- TRUE
      r_tell(RESTART_ASK)
    }
    # The first stage whose approval does not hold, and what it still needs.
    blocked = function() {
      st = purrr::detect(fields_stages(fields), function(s) !approval_holds(state, fields, s))
      if (is.null(st) || approval_ready(fields, state, st)) return(NULL)
      list(stage = st, missing = approval_missing(fields, state, st, stages))
    }
    answer_approve = function() {
      if (!is.null(strip_stage())) return(r_tell(APPROVE_IS_BUTTON))
      b = blocked()
      if (is.null(b)) return(r_tell(APPROVE_NOTHING))
      nx = field_ask_next(fields, state)
      r_tell(c(paste0(APPROVE_NOT_YET, ": ", paste(b$missing, collapse = "; "), "."),
               if (!is.null(nx)) paste("Next:", field_ask(nx, state))))
    }
    observe(tryCatch(post_summaries(), error = function(e)
      r_tell(paste0(CHAT_R_ERROR, strsplit(conditionMessage(e), "\n")[[1]][1] %||% ""))))
    output$strip <- renderUI({
      if (isTRUE(state$restart_asked))
        return(tags$div(class = "app-strip-row",
                        tags$span(class = "small", "Start over? Every field and approval is cleared."),
                        actionButton(session$ns("restart_yes"), "Start over", class = "btn-sm btn-danger"),
                        actionButton(session$ns("restart_no"), "Keep going", class = "btn-sm")))
      if (is.null(strip_stage())) {
        b = blocked()
        started = !is.null(b) && any(purrr::map_lgl(stage_fields(fields, state, b$stage), function(f)
          !identical(field_slot(state, f$id)$status, "empty")))
        if (is.null(b) && is.function(go_to)) {
          go = go_to(state)
          if (!is.null(go))
            return(tags$div(class = "app-strip-row", actionButton(session$ns("go_to"), go$label, class = "btn-sm btn-primary app-go-to")))
        }
        if (!started || !length(b$missing)) return(NULL)
        return(tags$div(class = "app-strip-row app-strip-waiting small text-muted",
                        paste0("Approve appears here once the tool has: ", paste(b$missing, collapse = "; "), ".")))
      }
      tags$div(class = "app-strip-row",
               actionButton(session$ns("approve"), "Approve", class = "btn-sm btn-success app-approve"),
               actionButton(session$ns("change"), "Change something", class = "btn-sm"))
    })
    observeEvent(input$go_to, {
      go = if (is.function(go_to)) go_to(state)
      if (!is.null(go)) bslib::nav_select("stage", go$tab, session = session$rootScope())
    })
    observeEvent(input$approve, {
      st = strip_stage()
      if (is.null(st)) return(r_tell(APPROVE_NOTHING))
      p = field_approve(state, fields, st, summary_extra)
      if (length(p)) {
        sm = state$summaries %||% list()
        sm[[st]] = NULL
        state$summaries <- sm
        r_tell(p)
        return(post_summaries())
      }
      failed = FALSE
      line = if (is.function(approved)) tryCatch(approved(st, state), error = function(e) {
        failed <<- TRUE
        paste0(CHAT_R_ERROR, strsplit(conditionMessage(e), "\n")[[1]][1] %||% "")
      })
      # What the stage's own step, run by the analyst's Approve, did to the values in use (svysegment's
      #   recode empties the next comparison's fields) is part of that approval: the values in use are
      #   kept again. No proposal is confirmed and no summary posted by this; any later change still
      #   ends the approval. A step that failed keeps nothing.
      if (!failed) approval_keep(state, fields, st)
      line = paste(as.character(unlist(line)), collapse = " ")
      nx = field_ask_next(fields, state)
      r_tell(list(if (nzchar(line)) line else APPROVED_LINE, if (!is.null(nx)) field_ask(nx, state)))
    })
    observeEvent(input$change, {
      st = strip_stage() %||% fields_stages(fields)[1]
      state$change_pending <- st
      r_tell(CHANGE_ASK, suggestions = purrr::map_chr(purrr::discard(stage_fields(fields, state, st), field_composed), "label"))
    })
    observeEvent(input$restart, ask_restart())
    observeEvent(input$restart_no, {
      if (!isTRUE(state$restart_asked)) return()
      state$restart_asked <- FALSE
      r_tell(KEPT_GOING)
    })
    observeEvent(input$restart_yes, {
      if (!isTRUE(state$restart_asked)) return()
      state$restart_asked <- FALSE
      state$change_pending <- NULL
      fields_restart(state, fields)
      nx = field_ask_next(fields, state)
      r_tell(list(RESTARTED, if (!is.null(nx)) field_ask(nx, state)))
    })
  })
}
