# tool_expert.R: the ExpeRt sub-tab, which is a chat of its own (APP_OWN_CHAT, R/tool_survai.R), and
#   everything that chat shows. A message is a question: the pipeline (converse(), R/pipeline.R) plans
#   it, decides by itself whether it wants a quick answer or advice, searches the library and answers,
#   all in the conversation. The one other control that takes anything in is the upload of a technical
#   report (PDF or Word), whose summary is also a message of the conversation, so questions about it
#   can follow. ExpeRt never sees EstimatoR's fields, data file or documents. What is typed passes the
#   gate (gate_text(), R/gate.R) before a model sees it; the pages of an uploaded report do not, since
#   the totals in a report must survive. Every shinychat call of this chat is in this file, and no
#   other. Function definitions and constants only.

# ---- the chat's words ------------------------------------------------------------------------------
MESSAGE_MAX_CHARS <- 6000L
GREETING <- paste(
  "Hello. I am an AI survey methodologist, glad to help you get your survey right. Ask me a question, or tell me about",
  "your survey and what you need to decide. I will tell you when I am not sure.")
EXAMPLES <- c("What is the design effect from unequal weighting?",
              "How do I rake survey weights in R?",
              "Only 12% of my sample answered. Can I still use the results?")
PLACEHOLDER <- "Ask a question, or describe your survey"
EXPERT_NOTE <- paste(
  "I answer survey methodology questions and read technical reports (PDF or Word): R takes out the text and sends all of it to the model.",
  "Please do not paste or upload respondent records here: data files belong in EstimatoR.")
EXPERT_UPLOAD_REFUSAL <- "I read technical reports only, as PDF or Word (.docx) files; a data file belongs in EstimatoR, on the other sub-tab."
EXPERT_GATED_NOTE <- paste(
  "A number of seven or more digits was taken out of your message, in case it identified a respondent.",
  "If it was a total, write it with commas, for example 12,500,000.")

# The Copy buttons, listened for on the page: the chat draws its messages itself.
APP_JS <- paste(
  "document.addEventListener('click', function(e) { var b = e.target.closest && e.target.closest('.survai-copy'); if (!b) return;",
  "  var c = b.parentElement.querySelector('code'); if (!c) return;",
  "  navigator.clipboard.writeText(c.innerText).then(function() { b.textContent = 'Copied'; });",
  "  setTimeout(function() { b.textContent = 'Copy'; }, 1500); });")

warn_box <- function(...) tags$div(class = "survai-warn", ...)

# What an R error says to the log: its class and the failing function's name, never its message, which
#   can quote what was typed or uploaded.
log_failure <- function(e) {
  call = conditionCall(e)
  message("ExpeRt: ", class(e)[1], " in ", if (is.null(call)) "an unknown call" else deparse(call[[1]])[1])
}

# What a question says when there is no key.
no_key_note <- function() "Paste your API key on Start here first."

# The first message: the greeting, then examples that are sent when pressed (shinychat's suggestions).
greeting_message <- function()
  paste0(GREETING, "\n\n",
         paste0("- <span class=\"suggestion submit\">", EXAMPLES, "</span>", collapse = "\n"))

# ==== the call count ====
# The model calls a session has made: the pipeline's and the report reader's. Nothing limits them.
#   The session's key is R/profiles.R's (session_key()).

.sessions <- new.env(parent = emptyenv())

add_calls <- function(n, token = session_token()) .sessions$calls[[token]] <- calls_made(token) + n
calls_made <- function(token = session_token()) .sessions$calls[[token]] %||% 0L
forget_calls <- function(token) .sessions$calls[[token]] <- NULL

# Agent mode (RETRIEVAL_MODE, R/agent.R) makes a number of calls that varies; this is the most it can make: the plan,
#   for each search the manager's turn asked twice and one rerank, and the answer (14 with 4 searches and RERANK).
agent_max_calls <- function() 2L + AGENT_MAX_SEARCHES * (2L + isTRUE(RERANK))


# ==== the answer ====
# A question runs as ask() (plan, search, answer) under a progress bar. The answer is rendered with
#   formulas from the library; its sources are checked and not shown.

STAGE_NOTE <- c(plan = "Planning the search...", search = "Searching the library...", answer = "Writing the answer...")

MODE_LINE <- c(lookup = "Quick answer, written from the library.",
               advice = "Advice. Sentences beginning \"My assessment\" are the tool's own judgment; you decide.")

# Plain notes for whatever check_answer() flagged. Sentences with no citation are not counted here.
flag_notes <- function(ck) {
  n = function(k, one, many) if (k == 1) one else sprintf(many, k)
  c(if (length(ck$bad_cites)) "The answer points to a source that was not among those found.",
    if (length(ck$bad_tokens)) "The answer refers to a formula that was not among those found.",
    if (ck$display_math) "The answer typed a formula itself instead of using one from the library; check it against the sources.",
    if (!ck$code_parses) "The R code does not run as written.",
    if (length(ck$unverified)) paste0(n(length(ck$unverified), "1 function in the code is", "%d functions in the code are"),
                                       " not in the library's examples or in R itself: ", paste(ck$unverified, collapse = ", ")))
}

# ask() for a session: checks the key, counts the calls and shows the stages.
#   The result, list(error =) when it failed, or NULL when it was not run (a note says why, through
#   notify(note, type), a notification).
#   Calls: the calls really made (the result's calls) are counted after it: one for a plain reply, and in
#   agent mode a number that varies. When the question ends in an error, or in anything but a result, the
#   most it can make is counted.
#   In agent mode each search is shown in the progress bar, as plain text (Shiny sets a progress message as text).
ask_in_session <- function(session, state, question, asker, ...,
                           notify = function(note, type) showNotification(note, type = type, duration = if (type == "error") NULL else 5)) {
  key = session_key(session$token)
  if (is.null(key)) { notify(no_key_note(), "warning"); return(NULL) }
  agent = identical(RETRIEVAL_MODE, "agent")
  # outside agent mode: the plan, the rerank when it is on, and the answer
  most = if (agent) agent_max_calls() else 2L + isTRUE(RERANK)
  paid = FALSE
  on.exit(if (!paid) add_calls(most, session$token))
  state$calls = state$calls + 1L
  stage = function(s) setProgress(c(plan = 0.1, search = 0.4, answer = 0.6)[[s]], STAGE_NOTE[[s]])
  searches = new.env()
  searches$n = 0L
  # Each search moves the bar a little, from 0.4 to below 0.6 (the answer's).
  searching = function(text) {
    searches$n = searches$n + 1L
    setProgress(0.4 + 0.15 * min(searches$n, AGENT_MAX_SEARCHES) / (AGENT_MAX_SEARCHES + 1L), as.character(text))
  }
  failed = function(e) list(error = hide_key(conditionMessage(e), key))
  r = withProgress(message = STAGE_NOTE[["plan"]], value = 0, tryCatch(
    if (agent) asker(question, MODEL_PROFILE, key, ..., on_stage = stage, on_search = searching) else asker(question, MODEL_PROFILE, key, ..., on_stage = stage),
    error = failed))
  add_calls(if (is.null(r$error) && is.numeric(r$calls)) r$calls else most, session$token)
  paid = TRUE
  r
}

# An answer as shown: the text, what the check flagged and the mode line.
answer_view <- function(r) {
  if (is.null(r)) return(NULL)
  if (!is.null(r$error)) return(warn_box(tags$strong("The question could not be answered. "), r$error))
  notes = flag_notes(r$checks)
  tagList(HTML(with_copy(r$html)), if (length(notes)) tags$div(class = "survai-flags", map(notes, tags$div)),
          tags$div(class = "small text-muted survai-mode-line", MODE_LINE[[r$mode %||% "lookup"]]))
}

# The report's summary as shown: rendered as an answer is, with what R's check flagged about its
#   citations and code.
report_view <- function(x, name) {
  g = x$gathered
  body = render_md(if (is.null(g)) x$text else hide_sources(renumber_sources(x$text, g)$answer))
  bad = !is.null(g) && length(check_answer(x$text, g)$bad_cites) > 0
  tagList(tags$p(tags$strong("Summary of ", name)), HTML(with_copy(body)),
          if (bad) tags$div(class = "survai-flags", "The summary points to a source that was not among those found."))
}


# ==== the expert in the docked chat ====
# The tool's own turn (panel_turn(), R/tool_run.R) asks a question here. One expert per session: the
#   context of its follow-ups, the turns for the download, and what asks and reads (a test's stubs).

# What the chat's log holds in place of an answer, so that the interviewer's LAST stays short.
EXPERT_LOGGED <- "Answered from the library."
EXPERT_FAILED <- "Something went wrong, so there is no answer. Try again, or start over."

# con is read only when a question needs the library.
expert_new <- function(con, asker = converse, reader = read_report) {
  expert = new.env(parent = emptyenv())
  expert$con = function() con
  expert$context = NULL
  expert$turns = list()
  expert$asker = asker
  expert$reader = reader
  expert
}

EXPERT_FILE_CHARS <- 8000L

# What the expert is told of the loaded file: column names and labels, the design columns and what was
#   found about the design. Never a value, a category's label, an estimate or a count of cases: of
#   design_find_text() the lines of counts and of the design checks are left out.
expert_file <- function(state) {
  data = fld_data(state)
  if (is.null(data)) return(NULL)
  columns = gate_columns(data)
  one = function(x) if (length(x)) paste(unlist(x), collapse = ", ")
  found = discard(design_find_text(data), function(x) str_detect(x, "^(- |Counted in the file|With )"))
  list(found = paste(found, collapse = " "),
       columns = str_trunc(paste0(columns$name, ifelse(nzchar(columns$label), paste0(": ", substr(columns$label, 1L, FACTS_LABEL_CHARS)), ""),
                                  collapse = "; "), EXPERT_FILE_CHARS),
       weight = one(fld_now(state, "weight")), strata = one(fld_now(state, "strata")), cluster = one(fld_now(state, "cluster")),
       fpc = one(fld_now(state, "fpc")), outcomes = one(fld_columns(fld_now(state, "variable"))))
}

# With a file loaded, earlier questions and answers are cleaned against it, for this request only: they
#   may have been typed before the file was there. The report's summary stays as it is.
expert_context <- function(state, context) {
  if (is.null(fld_data(state)) || !length(context$turns)) return(context)
  context$turns = map(context$turns, function(t) map(t, function(x) role_chat_gate(x, state)))
  context
}

REPORT_WORDS <- "(?i)\\breport\\b"
# A request for the report's summary: the offered words, or a summarize word close before "report".
REPORT_ASKED_WORDS <- "(?i)\\b(summari[sz]e|summary of|overview of)\\b.{0,40}\\breport\\b"
EXPERT_NO_REPORT <- "There is no report yet. Upload it in the report box on the tool's page, then ask me again."
EXPERT_LONG_REPORT <- "This report is too long to summarise here. Upload the part on the sample design and weighting."
REPORT_EXCERPTS <- 3L

report_asked <- function(msg) identical(msg, REPORT_ASK) || grepl(REPORT_ASKED_WORDS, msg, perl = TRUE)

# The report in use as report_reader.R reads it, list(name, pages, paged, note), or NULL. The built-in
#   example has no pages: its chunks stand in for them.
expert_report <- function(state) {
  name = field_value(state, "report")
  chunks = fld_chunks(state)
  if (is.null(name) || is.null(chunks)) return(NULL)
  pages = state$report_pages[[name]] %||% list(pages = paste0(chunks$heading, "\n", chunks$text), paged = FALSE)
  c(list(name = name), pages)
}

# The context of one request: the summary of another report than the one in use is forgotten, and a
#   question about a report with no summary is given the passages that match it, for this request only.
expert_report_context <- function(msg, state, expert, context) {
  name = field_value(state, "report")
  if (!is.null(context$report) && !identical(context$report$name, name)) {
    expert$context$report = NULL
    context$report = NULL
  }
  chunks = fld_chunks(state)
  if (!is.null(context$report) || is.null(chunks) || !grepl(REPORT_WORDS, msg, perl = TRUE)) return(context)
  found = doc_search(chunks, msg, k = REPORT_EXCERPTS)
  if (!nrow(found)) return(context)
  page = ifelse(is.na(found$page), "", paste0(" (p. ", found$page, ")"))
  context = context %||% list(turns = list())
  context$report = list(name = name, text = paste0(found$text, page, collapse = "\n\n"), excerpts = TRUE)
  context
}

# The summary of the report in use, asked for in the chat. As expert_say(), it gives the own-turn value.
expert_summarize <- function(msg, state, expert) {
  rep = expert_report(state)
  if (is.null(rep)) return(list(text = EXPERT_NO_REPORT))
  if (!is.null(rep$note)) return(list(text = rep$note))
  if (report_too_long(rep$pages)) return(list(text = EXPERT_LONG_REPORT))
  session = shiny::getDefaultReactiveDomain()
  key = session_key(session$token)
  if (is.null(key)) return(NULL)
  add_calls(report_calls(report_parts(rep$pages)), session$token)
  state$calls = state$calls + 1L
  x = withProgress(message = "Reading the report...", value = 0.5,
                   tryCatch(expert$reader(rep, MODEL_PROFILE, key, con = expert$con()),
                            error = function(e) list(error = hide_key(conditionMessage(e), key))))
  if (!is.null(x$error)) return(list(text = paste("The report could not be read:", x$error)))
  # The summary is kept beside the last turns, whole, so questions about the report can follow.
  context = expert$context %||% list(turns = list())
  context$report = list(name = rep$name, text = hide_sources(x$text))
  expert$context = context
  shown = tags$div(class = "app-tool-survai", tags$div(class = "survai-answer", report_view(x, rep$name)))
  chat_show(shown)
  expert$turns = c(expert$turns, list(list(who = "you", text = msg), list(who = "report", name = rep$name, report = x)))
  expert_log(state, as.character(shown))
  list()
}

# ask_in_session()'s result, or NULL with no key (the shared chat then says so itself).
expert_ask <- function(msg, state, expert, my_data = NULL, plan = NULL) {
  session = shiny::getDefaultReactiveDomain()
  if (is.null(session_key(session$token))) return(NULL)
  more = purrr::compact(list(my_data = my_data, plan = plan))
  context = expert_report_context(msg, state, expert, expert_context(state, expert$context))
  rlang::inject(ask_in_session(session, state, msg, expert$asker, con = expert$con(), context = context, !!!more))
}

# The log of a question and its answer: the question is not among the analyst's words about the
#   survey (analyst_words()), and a long answer is kept as `shown` only.
expert_log <- function(state, shown = NULL) {
  entries = shiny::isolate(state$chat_log)
  n = length(entries)
  if (n && identical(entries[[n]]$who, "you")) entries[[n]]$who = "question"
  if (!is.null(shown)) entries = c(entries, list(list(who = "expert", text = EXPERT_LOGGED, kind = "expert", shown = shown)))
  state$chat_log <- entries
}

# Shows a result and gives the own-turn value: the text of a plain reply, else list() once the
#   answer is in the chat. The chat is the shared one, so the session is the one in force.
expert_say <- function(msg, r, state, expert) {
  if (is.null(r$error)) expert$context = add_turn(expert$context, msg, r$reply %||% r$answer)
  asked = list(who = "you", text = msg)
  if (!is.null(r$reply)) {
    expert$turns = c(expert$turns, list(asked, list(who = "tool", text = r$reply)))
    expert_log(state)
    return(list(text = as.list(str_split_1(r$reply, "\\n\\s*\\n"))))
  }
  shown = tags$div(class = "app-tool-survai", tags$div(class = "survai-answer", answer_view(r)))
  chat_show(shown)
  expert$turns = c(expert$turns, list(asked, list(who = "answer", result = r)))
  expert_log(state, as.character(shown))
  list()
}

# Whatever goes wrong in R becomes one fixed sentence: the error's own words can quote the request.
expert_try <- function(code) tryCatch(code, error = function(e) {
  log_failure(e)
  list(text = EXPERT_FAILED)
})

# A message as a question. NULL leaves it to the shared chat. my_data: the loaded file (expert_file());
#   plan: the plan already made for this message.
expert_turn <- function(msg, state, expert, my_data = NULL, plan = NULL) expert_try(
  if (nchar(msg) > MESSAGE_MAX_CHARS) {
    list(text = sprintf("That message is too long: keep it under %s characters.", format(MESSAGE_MAX_CHARS, big.mark = ",")))
  } else {
    r = expert_ask(msg, state, expert, my_data, plan)
    if (!is.null(r)) expert_say(msg, r, state, expert)
  })


# ==== the page ====
mod_expert_ui <- function(id) {
  ns = NS(id)
  tags$div(class = "survai-expert",
    tags$p(class = "small text-muted survai-note", EXPERT_NOTE),
    tags$div(class = "survai-chat",
      shinychat::chat_ui(ns("chat"), placeholder = PLACEHOLDER, width = "100%", height = "100%", fill = TRUE, allow_attachments = FALSE)),
    tags$div(class = "survai-tools",
      tags$div(class = "survai-upload", title = "A survey's technical or methodology report, PDF or Word",
               fileInput(ns("file"), NULL, accept = paste0(".", REPORT_UPLOAD_TYPES), buttonLabel = "Upload a report (PDF or Word)")),
      actionButton(ns("new"), "New conversation", class = "btn-sm"),
      downloadButton(ns("download"), "Download", class = "btn-sm btn-outline-secondary", icon = NULL),
      tags$span(class = "small text-muted survai-calls", textOutput(ns("calls"), inline = TRUE))))
}

# asker: converse(), or a test's stub; reader: read_report(), or a test's stub. con is read only when
#   a question or a report needs it.
mod_expert_server <- function(id, state, con, asker = converse, reader = read_report) {
  moduleServer(id, function(input, output, session) {
    context = reactiveVal(NULL)
    # The conversation as shown, for the download: list(list(who, name, text, result, report), ...).
    turns = reactiveVal(list())
    keep_turn = function(...) turns(c(isolate(turns()), list(list(...))))
    show = function(content, role = "assistant") shinychat::chat_append_message("chat", list(role = role, content = content), chunk = FALSE, session = session)
    # R's own words, as text: tags escape them.
    say = function(text, class = NULL) {
      keep_turn(who = "tool", text = text)
      show(tags$div(class = class, purrr::map(str_split_1(text, "\\n\\s*\\n"), tags$p)))
    }
    observeEvent(TRUE, once = TRUE, show(greeting_message()))

    observeEvent(input$chat_user_input, {
      q = str_trim(input$chat_user_input %||% "")
      # Whatever goes wrong ends in a message: shinychat's box stays locked until one comes.
      tryCatch(answer(q), error = function(e) {
        log_failure(e)
        say("Something went wrong in R, so there is no answer. Try again, or start a new conversation.", "survai-warn")
      })
    })
    answer = function(q) {
      if (!nzchar(q)) return(say("Type a question."))
      # From here on only what passed the gate is used: kept, searched and sent.
      sent = gate_text(q, origin = "user")
      keep_turn(who = "you", text = sent)
      if (nchar(q) > MESSAGE_MAX_CHARS) return(say(sprintf("That message is too long: keep it under %s characters.", format(MESSAGE_MAX_CHARS, big.mark = ","))))
      if (!identical(sent, q)) say(EXPERT_GATED_NOTE, "survai-warn")
      refused = NULL
      r = ask_in_session(session, state, sent, asker, con = con, context = context(), notify = function(note, type) refused <<- note)
      if (is.null(r)) return(say(refused %||% "There is no answer.", "survai-warn"))
      if (!is.null(r$reply)) {
        context(add_turn(context(), sent, r$reply))
        return(say(r$reply))
      }
      if (is.null(r$error)) context(add_turn(context(), sent, r$answer))
      keep_turn(who = "answer", result = r)
      show(tags$div(class = "survai-answer", answer_view(r)))
    }

    # A report: read as soon as it is uploaded. Any other file is refused unread and removed.
    observeEvent(input$file, {
      if (!upload_taken(input$file, REPORT_UPLOAD_TYPES)) return(say(EXPERT_UPLOAD_REFUSAL, "survai-warn"))
      name = input$file$name
      keep_turn(who = "you", text = paste("Uploaded", name))
      show(tags$p("Uploaded ", tags$strong(name)), "user")
      tryCatch(read(input$file$datapath, name), error = function(e) {
        log_failure(e)
        say("The report could not be read.", "survai-warn")
      })
    })
    read = function(path, name) {
      rep = report_text(path, name)
      if (!is.null(rep$note)) return(say(rep$note, "survai-warn"))
      parts = report_parts(rep$pages)
      if (report_too_long(rep$pages))
        return(say("This report is too long to summarise here. Upload the part on the sample design and weighting.", "survai-warn"))
      key = session_key(session$token)
      if (is.null(key)) return(say(no_key_note(), "survai-warn"))
      add_calls(report_calls(parts), session$token)
      state$calls = state$calls + 1L
      x = withProgress(message = "Reading the report...", value = 0.5,
                       tryCatch(reader(rep, MODEL_PROFILE, key, con = con), error = function(e) list(error = hide_key(conditionMessage(e), key))))
      if (!is.null(x$error)) return(say(paste("The report could not be read:", x$error), "survai-warn"))
      # The summary is kept beside the last turns, whole, so questions about the report can follow.
      ctx = context() %||% list(turns = list())
      ctx$report = list(name = name, text = hide_sources(x$text))
      context(ctx)
      keep_turn(who = "report", name = name, report = x)
      show(tags$div(class = "survai-answer", report_view(x, name)))
    }

    observeEvent(input$new, {
      context(NULL)
      turns(list())
      shinychat::chat_clear("chat", session = session)
      show(greeting_message())
    })
    output$calls = renderText({
      state$calls
      paste0(calls_made(session$token), " model calls used in ExpeRt")
    })
    # It runs outside the session's reactive domain: the key is looked up by its token.
    output$download <- downloadHandler(
      filename = function() paste0("Surv_AI-conversation-", format(Sys.time(), "%Y%m%d-%H%M"), ".html"),
      content = function(file) isolate(conversation_html(file, turns(), session$token)))
  })
}

# ==== the conversation on paper ====
# The answer rendered again for the download.
answer_on_paper <- function(r) {
  if (!is.null(r$error)) return(tags$p("The question could not be answered: ", r$error))
  rn = renumber_sources(r$answer, r$gathered)
  notes = flag_notes(r$checks)
  tagList(HTML(render_answer(rn$answer, rn$gathered)$html),
          if (length(notes)) tags$ul(purrr::map(notes, tags$li)),
          tags$p(tags$em(MODE_LINE[[r$mode %||% "lookup"]])))
}

# The limits on paper: the Methodology page's own section.
survai_limits <- function() md_page(md_sections(read_md(METHODOLOGY_MD))[["Limits"]] %||% "")

# One HTML file, drawn on white: the conversation in order and the limits. The key in force is taken out.
conversation_html <- function(file, turns, token) {
  one = function(t) switch(t$who,
    you = tags$div(style = "background:#eef3f7; border-radius:8px; padding:8px 14px; margin:24px 0 8px; font-weight:600; white-space:pre-wrap;", t$text),
    tool = tags$p(style = "white-space:pre-wrap;", t$text),
    answer = answer_on_paper(t$result),
    report = report_view(t$report, t$name))
  title = paste("Surv_AI,", format(Sys.time(), "%Y-%m-%d %H:%M"))
  htmltools::save_html(tags$html(
    tags$head(tags$meta(charset = "utf-8"), tags$title(title),
              tags$style(HTML("pre { background:#f5f5f5; padding:8px 10px; overflow-x:auto; } button { display:none; } table { border-collapse:collapse; } td, th { border:1px solid #ccc; padding:3px 8px; }"))),
    tags$body(style = "font-family: system-ui, 'Segoe UI', Arial, sans-serif; margin:0; color:#111; background:#fff; line-height:1.5;",
              tags$main(style = "max-width: 820px; margin: 2rem auto; padding: 0 1rem;", tags$h1(title),
                        if (length(turns)) purrr::map(turns, one) else tags$p("Nothing has been asked yet."), tags$h2("Limits"), survai_limits()))), file)
  key = key_in_force(token)
  if (nzchar(key %||% "")) {
    txt = readLines(file, encoding = "UTF-8", warn = FALSE)
    writeLines(hide_key(txt, key), file, useBytes = TRUE)
  }
  invisible(file)
}
