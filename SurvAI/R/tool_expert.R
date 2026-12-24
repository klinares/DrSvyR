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
  "I answer survey methodology questions and read technical reports (PDF or Word), which are sent to the model as they are.",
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

# ---- the source card ------------------------------------------------------------------------------------------

# What a source window shows: c is a row of an answer's cited sources.
card_head <- function(c) paste(discard(c(neutral_text(source_title(c$markdown, c$title)), c$pages), function(x) !nzchar(x %||% "")), collapse = ", ")
card_content <- function(c)
  tagList(if (nzchar(c$heading)) tags$p(tags$strong(neutral_text(c$heading))), tags$p(tags$em(neutral_text(c$description))),
          HTML(render_md(neutral_text(c$text))))

# A passage in a window over the page, with a button that fills the screen with it.
MAXIMIZE_JS <- paste("var d = this.closest('.modal-dialog'); d.classList.toggle('modal-fullscreen');",
                     "this.textContent = d.classList.contains('modal-fullscreen') ? 'Restore' : 'Maximize';")
source_modal <- function(c, number = NULL)
  modalDialog(card_content(c), title = paste0(if (!is.null(number)) paste0(number, ". "), card_head(c)),
              size = "l", easyClose = TRUE,
              footer = tagList(tags$button(type = "button", class = "btn btn-outline-secondary", onclick = MAXIMIZE_JS, "Maximize"),
                               modalButton("Close")))


# ==== the call count ====
# Calls are counted over the last CALLS_WINDOW_HOURS (app.R): the pipeline's and the report reader's.
#   The session's key is R/profiles.R's (session_key()).

.sessions <- new.env(parent = emptyenv())

forget_calls <- function(token) .sessions$calls[[token]] <- NULL

# Calls are recorded with their time; the count shown is for the whole session. With a daily cap
#   (CALLS_PER_DAY) they are also written to a file of the day (UTC) in the folder that holds R's
#   temporary folders, so every R process of the app on one machine counts against the same cap; a
#   restart of the machine starts the count again.
add_calls <- function(n, token = session_token(), per_day = CALLS_PER_DAY) {
  if (!is.na(per_day)) cat(n, "\n", sep = "", file = daily_file(), append = TRUE)
  .sessions$calls[[token]] <- c(.sessions$calls[[token]], rep(Sys.time(), n))
}
daily_file <- function(day = format(Sys.time(), "%Y-%m-%d", tz = "UTC")) file.path(dirname(tempdir()), paste0("survai_calls_", day, ".txt"))
calls_today <- function(file = daily_file()) if (!file.exists(file)) 0L else sum(suppressWarnings(as.integer(readLines(file, warn = FALSE))), na.rm = TRUE)
calls_made <- function(token = session_token()) length(.sessions$calls[[token]])
calls_in_window <- function(token = session_token())
  sum(.sessions$calls[[token]] > Sys.time() - CALLS_WINDOW_HOURS * 3600)

# Model calls a question makes: the plan, the rerank when it is on, and the answer.
calls_per_question <- function() 2L + isTRUE(RERANK)

# Agent mode (RETRIEVAL_MODE, R/agent.R) makes a number of calls that varies; this is the most it can make: the plan,
#   for each search the manager's turn asked twice and one rerank, and the answer (14 with 4 searches and RERANK).
agent_max_calls <- function() 2L + AGENT_MAX_SEARCHES * (2L + isTRUE(RERANK))

# The calls a question uses, in words: "3 model calls", or in agent mode "up to 14 model calls".
calls_words <- function()
  if (identical(RETRIEVAL_MODE, "agent")) paste0("up to ", agent_max_calls(), " model calls") else paste0(calls_per_question(), " model calls")

# NULL when n more calls are allowed, else the message to show.
call_limit_note <- function(n, token = session_token(), limit = CALLS_PER_WINDOW, per_day = CALLS_PER_DAY) {
  if (!is.na(per_day) && calls_today() + n > per_day)
    return("The assistant has answered as many questions as it can today. Please come back tomorrow.")
  if (is.na(limit) || calls_in_window(token) + n <= limit) return(NULL)
  sprintf("This session has used %d calls in the last %s hours, and the limit is %d per person. Wait a while and try again.",
          calls_in_window(token), CALLS_WINDOW_HOURS, limit)
}


# ==== the answer ====
# A question runs as ask() (plan, search, answer) under a progress bar. The answer is rendered with
#   formulas from the library and its cited sources renumbered 1, 2, 3 in the order the answer cites
#   them.

STAGE_NOTE <- c(plan = "Planning the search...", search = "Searching the library...", answer = "Writing the answer...")

MODE_LINE <- c(lookup = "Quick answer, written from the library.",
               advice = "Advice. Sentences beginning \"My assessment\" are the tool's own judgment; you decide.")

# Plain notes for whatever check_answer() flagged. Sentences with no citation are shown by the
#   dotted underline, not counted here.
flag_notes <- function(ck) {
  n = function(k, one, many) if (k == 1) one else sprintf(many, k)
  c(if (length(ck$bad_cites)) "The answer points to a source that was not among those found.",
    if (length(ck$bad_tokens)) "The answer refers to a formula that was not among those found.",
    if (ck$display_math) "The answer typed a formula itself instead of using one from the library; check it against the sources.",
    if (!ck$code_parses) "The R code does not run as written.",
    if (length(ck$unverified)) paste0(n(length(ck$unverified), "1 function in the code is", "%d functions in the code are"),
                                       " not in the library's examples or in R itself: ", paste(ck$unverified, collapse = ", ")))
}

# The cited sources, one line each: number, description, document. Collapsed until opened.
source_lines <- function(cited, open_input)
  tags$details(class = "small survai-source-list",
    tags$summary(sprintf("Sources (%d)", nrow(cited))),
    tags$ol(class = "survai-sources",
      pmap(list(cited$label, neutral_text(cited$description), neutral_text(source_title(cited$markdown, cited$title)), cited$pages), function(l, d, ti, pg) {
        doc = paste(discard(c(ti, pg), function(x) !nzchar(x %||% "")), collapse = ", ")
        tags$li(HTML(open_link(open_input, l, paste0("<strong>", str_remove(l, "^S"), ".</strong> ", htmltools::htmlEscape(d)))),
                tags$span(class = "text-muted", paste0(" (", doc, ")")))
      })))

# ask() for a session: checks the key and the call limit, counts the calls and shows the stages.
#   The result, list(error =) when it failed, or NULL when it was not run (a note says why, through
#   notify(note, type), a notification).
#   Calls: the limits are checked against the most a question can make, and the calls really made (the result's
#   calls) are counted after it: one for a plain reply, and in agent mode a number that varies. When the question
#   ends in an error, or in anything but a result, the maximum is counted.
#   In agent mode each search is shown in the progress bar, as plain text (Shiny sets a progress message as text).
ask_in_session <- function(session, state, question, asker, ...,
                           notify = function(note, type) showNotification(note, type = type, duration = if (type == "error") NULL else 5)) {
  key = session_key(session$token)
  if (is.null(key)) { notify(no_key_note(), "warning"); return(NULL) }
  agent = identical(RETRIEVAL_MODE, "agent")
  most = if (agent) agent_max_calls() else calls_per_question()
  note = call_limit_note(most, session$token)
  if (!is.null(note)) { notify(note, "error"); return(NULL) }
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
  failed = function(e) list(error = gsub(key, "[key]", conditionMessage(e), fixed = TRUE))
  r = withProgress(message = STAGE_NOTE[["plan"]], value = 0, tryCatch(
    if (agent) asker(question, MODEL_PROFILE, key, ..., on_stage = stage, on_search = searching) else asker(question, MODEL_PROFILE, key, ..., on_stage = stage),
    error = failed))
  add_calls(if (is.null(r$error) && is.numeric(r$calls)) r$calls else most, session$token)
  paid = TRUE
  r
}

# An answer as shown: the text, what the check flagged, the mode line and the sources.
answer_view <- function(r, open_input) {
  if (is.null(r)) return(NULL)
  if (!is.null(r$error)) return(warn_box(tags$strong("The question could not be answered. "), r$error))
  notes = flag_notes(r$checks)
  tagList(HTML(with_copy(r$html)), if (length(notes)) tags$div(class = "survai-flags", map(notes, tags$div)),
          tags$div(class = "small text-muted survai-mode-line", MODE_LINE[[r$mode %||% "lookup"]]),
          if (SHOW_SOURCES && nrow(r$cited)) source_lines(r$cited, open_input))
}

# A cited source (S1, ...) of an answer opens in a window.
open_source <- function(r, label) {
  s = r$cited
  if (is.null(s) || !label %in% s$label) return()
  showModal(source_modal(as.list(s[s$label == label, ][1, ]), str_remove(label, "^S")))
}

# The report's summary as shown: rendered as an answer is, with what R's check flagged about its
#   citations and code. The summary's facts about the report carry pages, not citations, so sentences
#   without a citation are not marked.
report_view <- function(x, name, open_input = NULL) {
  g = x$gathered
  body = if (is.null(g)) render_md(x$text) else {
    rn = renumber_sources(x$text, g)
    render_md(if (isTRUE(SHOW_SOURCES)) rn$answer else hide_sources(rn$answer), NULL, if (isTRUE(SHOW_SOURCES)) open_input)
  }
  bad = !is.null(g) && length(check_answer(x$text, g)$bad_cites) > 0
  tagList(tags$p(tags$strong("Summary of ", name)), HTML(with_copy(body)),
          if (bad) tags$div(class = "survai-flags", "The summary points to a source that was not among those found."),
          if (isTRUE(SHOW_SOURCES) && !is.null(g) && nrow(renumber_sources(x$text, g)$cited)) source_lines(renumber_sources(x$text, g)$cited, open_input))
}


# ==== the page ====
mod_expert_ui <- function(id) {
  ns = NS(id)
  tags$div(class = "survai-expert",
    tags$script(HTML(APP_JS)),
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
    ns = session$ns
    context = reactiveVal(NULL)
    # The conversation as shown, for the download: list(list(who, name, text, result, report), ...).
    turns = reactiveVal(list())
    count = reactiveVal(0L)
    keep_turn = function(...) turns(c(isolate(turns()), list(list(...))))
    show = function(content, role = "assistant") shinychat::chat_append_message("chat", list(role = role, content = content), chunk = FALSE, session = session)
    # R's own words, as text: tags escape them.
    say = function(text, class = NULL) {
      keep_turn(who = "tool", text = text)
      show(tags$div(class = class, purrr::map(str_split_1(text, "\\n\\s*\\n"), tags$p)))
    }
    # The input a source link of this message sets, when sources are shown.
    open_for = function() {
      if (!isTRUE(SHOW_SOURCES)) return(list(id = NULL, listen = function(...) NULL))
      count(isolate(count()) + 1L)
      one = paste0("open", isolate(count()))
      list(id = ns(one), listen = function(cited) observeEvent(input[[one]], open_source(list(cited = cited), input[[one]])))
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
      link = open_for()
      refused = NULL
      r = ask_in_session(session, state, sent, asker, con = con, context = context(), open_input = link$id, notify = function(note, type) refused <<- note)
      if (is.null(r)) return(say(refused %||% "There is no answer.", "survai-warn"))
      if (!is.null(r$reply)) {
        context(add_turn(context(), sent, r$reply))
        return(say(r$reply))
      }
      if (is.null(r$error)) {
        context(add_turn(context(), sent, r$answer))
        link$listen(r$cited)
      }
      keep_turn(who = "answer", result = r)
      show(tags$div(class = "survai-answer", answer_view(r, link$id)))
    }

    # A report: read as soon as it is uploaded. Any other file is refused unread and removed.
    observeEvent(input$file, {
      name = input$file$name
      if (!tolower(tools::file_ext(name)) %in% REPORT_UPLOAD_TYPES) {
        unlink(input$file$datapath)
        return(say(EXPERT_UPLOAD_REFUSAL, "survai-warn"))
      }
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
      if (length(parts) > REPORT_MAX_PARTS)
        return(say("This report is too long to summarise here. Upload the part on the sample design and weighting.", "survai-warn"))
      key = session_key(session$token)
      if (is.null(key)) return(say(no_key_note(), "survai-warn"))
      n = report_calls(parts)
      note = call_limit_note(n, session$token)
      if (!is.null(note)) return(say(note, "survai-warn"))
      add_calls(n, session$token)
      state$calls = state$calls + 1L
      x = withProgress(message = "Reading the report...", value = 0.5,
                       tryCatch(reader(rep, MODEL_PROFILE, key, con = con), error = function(e) list(error = gsub(key, "[key]", conditionMessage(e), fixed = TRUE))))
      if (!is.null(x$error)) return(say(paste("The report could not be read:", x$error), "survai-warn"))
      link = open_for()
      if (!is.null(x$gathered)) link$listen(renumber_sources(x$text, x$gathered)$cited)
      # The summary is kept beside the last turns, whole, so questions about the report can follow.
      ctx = context() %||% list(turns = list())
      ctx$report = list(name = name, text = hide_sources(x$text))
      context(ctx)
      keep_turn(who = "report", name = name, report = x)
      show(tags$div(class = "survai-answer", report_view(x, name, link$id)))
    }

    observeEvent(input$new, {
      context(NULL)
      turns(list())
      shinychat::chat_clear("chat", session = session)
      show(greeting_message())
    })
    output$calls = renderText({
      state$calls
      paste0(calls_in_window(session$token), " model calls used in ExpeRt",
             if (!is.na(CALLS_PER_WINDOW)) sprintf(" of %d", CALLS_PER_WINDOW), sprintf(" in %s hours", CALLS_WINDOW_HOURS))
    })
    # It runs outside the session's reactive domain: the key is looked up by its token.
    output$download <- downloadHandler(
      filename = function() paste0("Surv_AI-conversation-", format(Sys.time(), "%Y%m%d-%H%M"), ".html"),
      content = function(file) isolate(conversation_html(file, turns(), session$token)))
  })
}

# ==== the conversation on paper ====
# The answer rendered again with no links (a link opens a source in the app, not on paper).
answer_on_paper <- function(r) {
  if (!is.null(r$error)) return(tags$p("The question could not be answered: ", r$error))
  rn = renumber_sources(r$answer, r$gathered)
  notes = flag_notes(r$checks)
  tagList(HTML(render_answer(rn$answer, rn$gathered, NULL)$html),
          if (length(notes)) tags$ul(purrr::map(notes, tags$li)),
          if (isTRUE(SHOW_SOURCES) && nrow(rn$cited)) tagList(tags$p(tags$strong("Sources")), tags$ol(purrr::map2(rn$cited$description, source_title(rn$cited$markdown, rn$cited$title), function(d, ti) tags$li(d, " (", ti, ")")))),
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
    writeLines(gsub(key, "[key]", txt, fixed = TRUE), file, useBytes = TRUE)
  }
  invisible(file)
}
