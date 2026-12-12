# chat.R: the chat, docked on the right of every page. A shared file: the same
#   bytes in template/ and in every tool (tests/contract.R checks it).
#   The chat interviews the analyst and fills the fields of APP_FIELDS. One
#   model call per message. A reply is one JSON object of one of six types; R
#   checks it before anything is shown. A "set" goes through field_set(), so R
#   runs the field's check, and a gated field waits for the analyst's Confirm
#   on its card, which no reply can press. The model is given the fields and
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
CHAT_FORMAT <- paste(
  "REPLY FORMAT",
  "Return exactly one JSON object with a type and that type's fields. Its text is at most about one hundred words unless the analyst asks for more:",
  '- {"type": "ask", "text": "...", "field": "<field id>"}: one question to the analyst, about one field.',
  '- {"type": "set", "text": "...", "field": "<field id>", "value": "..."}: propose a value for one field, with one sentence of why.',
  "  For a choice or a column the value is one of the field's allowed values, written exactly as listed; for columns, a list of them.",
  "  For a map the value is a JSON object of named entries, {\"<name>\": \"<value>\"}, never a string that spells one out.",
  "  R checks every value. A gated field is not applied until the analyst presses Confirm on its card; you cannot press it.",
  '- {"type": "explain", "text": "..."}: a few sentences about the open card, from FACTS only.',
  '- {"type": "point", "text": "...", "card": "<card id>"}: send the analyst to a card.',
  '- {"type": "draft", "text": "...", "target": "<what it is for>", "value": "..."}: prose for the analyst to accept or edit.',
  '- {"type": "cannot", "text": "..."}: what you cannot do here, and why.', sep = "\n")

chat_system_prompt <- function(rx = read_reflexes()) paste0(reflexes_prompt(rx), "\n\n", CHAT_FORMAT)

# The fields and their state: the chat's memory. The next field to ask about
#   comes last.
fields_block <- function(fields, state) {
  one = function(f) {
    s = field_slot(state, f$id)
    ch = field_choices(f, state)
    paste0("- ", f$id, ": ", f$label, " | card ", f$card, " | ", f$type,
           if (isTRUE(f$gated)) " | gated (needs Confirm)" else " | not gated",
           if (isTRUE(f$required)) " | required" else " | optional",
           " | ", switch(s$status, empty = "empty",
                         proposed = if (is.null(field_value(state, f$id)))
                           paste0("proposed by ", s$by, ", awaiting Confirm: ", format_value(s$value))
                         else paste0("applied: ", format_value(field_value(state, f$id)), "; a proposal by ", s$by,
                                     " waits for Confirm: ", format_value(s$value)),
                         confirmed = paste0(if (field_stale(f, state)) "stale, was " else "applied: ", format_value(s$value))),
           if (length(ch)) paste0(" | allowed values: ", paste(ch, collapse = ", ")),
           if (field_verbatim(f)) " | the analyst's own words: set exactly what they typed",
           if (!is.null(f$unknown)) paste0(" | accepts not known as: ", f$unknown)
           else " | cannot go on without an answer",
           if (!field_needs_met(f, state)) paste0(" | waits for: ", paste(unlist(f$needs), collapse = ", ")),
           if (!field_applies(f, state)) " | does not apply now: do not ask about it or set it")
  }
  nx = field_next(fields, state)
  paste(c(purrr::map_chr(fields, one), "",
          if (is.null(nx)) "NEXT FIELD: none; every required field is applied."
          else paste0("NEXT FIELD: ", nx$id, " (ask: ", nx$ask, ")")), collapse = "\n")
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
      if (length(p)) return(list(problem = paste0("R refused the value for '", f$id, "': ", paste(p, collapse = " ")), field = f$id))
    }
  }
  bad = unknown_numbers(paste(c(obj$text, if (type == "draft") obj$value), collapse = " "), evidence)
  if (length(bad)) return(list(problem = paste0(unknown, paste(bad, collapse = ", "), ".")))
  list()
}

# The fault a number not in the evidence is sent back with: by default the
#   evidence is the prompt, FIELDS, FACTS and the messages; a tool that passes
#   mod_chat_server(evidence =) has its own, and CHAT_UNKNOWN_OWN says so.
CHAT_UNKNOWN_NUMBERS <- "These numbers are not in FIELDS or FACTS: "
CHAT_UNKNOWN_OWN <- "These numbers are not values the analyst typed, confirmed or has waiting for Confirm: "

# One message: a call, and one retry naming what was wrong. A set refused twice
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
  if (is.null(r$problem)) return(c(r$obj, list(sent_back = first$problem)))
  f = field_by_id(fields, r$field %||% first$field %||% "")
  if (!is.null(f))
    return(list(type = "cannot", could_not = f$id, sent_back = first$problem,
                text = paste0("I could not fill ", f$label, ": ", sub("^R refused the value for '[^']*': ", "", r$problem),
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

# What the chat says when it has no key and a message needs the model; a tool's
#   own turn says the same.
CHAT_NEEDS_KEY <- "The chat needs a key: paste one on Start here. Every field can also be filled by hand on its card."

# The one append. The analyst's own messages are drawn by shinychat as they
#   are typed, so only the chat's are sent.
chat_show <- function(content, session = getDefaultReactiveDomain())
  shinychat::chat_append_message("chat", list(role = "assistant", content = content), chunk = FALSE, session = session)

# The message when R fails inside the chat's handler; the error's first line follows.
CHAT_R_ERROR <- "Something went wrong in R, so nothing was changed: "

# ---- the module ------------------------------------------------------------------------

mod_chat_ui <- function(id) {
  ns <- NS(id)
  div(class = "ws-chat",
      tags$strong(class = "ws-chat-title", "The interviewer"),
      tags$p(class = "small text-muted mt-1",
             "It asks for what the work needs and fills the fields. R checks every value. ",
             "It cannot press Confirm: decisions that can change a result are yours, on the card."),
      shinychat::chat_ui(ns("chat"), width = "100%", height = "auto", fill = TRUE,
                         placeholder = "Answer, or ask a question"))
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
mod_chat_server <- function(id, state, fields, facts, ask = NULL, max_exchanges = 3L, own = NULL, evidence = NULL) {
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
      nx = field_next(fields, state)
      if (!is.null(nx)) say("chat", nx$ask)
    })
    observeEvent(input$chat_user_input, {
      msg = trimws(input$chat_user_input %||% "")
      if (!nzchar(msg)) return(say("chat", "Type an answer or a question."))
      say(if (msg %in% shiny::isolate(state$chat_offered)) "suggestion" else "you", msg)
      # Whatever goes wrong in R ends in a message, so shinychat's box, which
      #   stays locked until the chat answers, is never left locked.
      tryCatch(answer(msg), error = function(e)
        say("chat", paste0(CHAT_R_ERROR, strsplit(conditionMessage(e), "\n")[[1]][1] %||% "")))
    })
    answer = function(msg) {
      if (is.function(own)) {
        who = utils::tail(shiny::isolate(state$chat_log), 1L)[[1]]$who
        mine = withProgress(message = "Working", value = 0.5, own(msg, state, who))
        flush_tells()
        if (!is.null(mine)) return(if (length(unlist(mine$text)) || length(mine$suggestions)) tell(mine) else invisible())
      }
      if (needs_key && !isTRUE(state$key_ok)) {
        nx = field_next(fields, state)
        return(say("chat", paste(CHAT_NEEDS_KEY,
                                 if (!is.null(nx)) paste("Next:", nx$ask) else "")))
      }
      log = utils::tail(state$chat_log, 2L * max_exchanges + 1L)
      last = paste(purrr::map_chr(log[-length(log)], function(m) paste0(m$who, ": ", m$text)), collapse = "\n")
      ftxt = fields_block(fields, state)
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
        note = if (length(p)) paste("R refused it:", paste(p, collapse = " "))
               else if (!is.null(attr(p, "note"))) paste(attr(p, "note"), "Nothing was changed.")
               else if (isTRUE(f$gated)) paste0("Proposed for ", f$label, ". It is not applied until you press Confirm on its card, beside R's checks.")
               else paste0("Applied to ", f$label, ".")
        return(say("chat", rep$text, note, "set"))
      }
      if (identical(rep$type, "point")) state$open_card <- as.character(rep$card)[1]
      if (identical(rep$type, "draft")) return(say("chat", rep$text, paste0("Draft (", rep$target, "): ", rep$value), "draft"))
      say("chat", rep$text, NULL, rep$type)
    }
  })
}
