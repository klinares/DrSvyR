# tool_survai.R: the Ask page, which is a chat. A message is a question: the pipeline (converse(),
#   R/pipeline.R) plans it, decides by itself whether it wants a quick answer or advice, searches the
#   library and answers, all in the conversation. The one other control that takes anything in is the
#   upload of a technical report (PDF or Word; not on the public profile), whose summary is also a
#   message of the conversation, so questions about it can follow. SurvAI does not use the shared
#   interview chat of the other tools: it has no fields to fill. Styles are www/survai.css. Function
#   definitions and constants only.

APP_TOOL <- "survai"
APP_TAB <- "Ask"

# ---- Start here ------------------------------------------------------------------------------------
START_WHAT_WORK <- paste(
  "SurvAI Expert is a survey methodologist you can talk to. It answers questions on sampling, weighting,",
  "variance estimation, nonresponse, questionnaire design and survey analysis in R, gives the formulas and the",
  "R code, advises on a situation you describe, and summarizes a survey's technical report. Its answers are",
  "written from a library of survey methodology material, and R checks every citation, formula and function.")
START_WHAT_PUBLIC <- paste(
  "Kevin's AI assistant for survey methodology: sampling, weighting, variance estimation, nonresponse,",
  "questionnaire design and survey analysis in R. It answers in Kevin's voice from his graduate coursework,",
  "but it is an AI model, not Kevin, and it can be wrong: check anything that matters.")
START_STEPS_WORK <- c(
  "Paste your API key here, and the chat on Ask opens.",
  "Type a question, or describe your survey and what you must decide, and keep going: the chat remembers the conversation.",
  "To have a technical report summarized, upload the PDF or Word file under the chat, then ask about it.")
START_STEPS_SERVER <- c(
  "Open Ask and type a question, or describe your survey and what you must decide: this copy has its own key, so you need none.",
  "Keep going: the chat remembers the conversation.",
  "To have a technical report summarized, upload the PDF or Word file under the chat, then ask about it.")
START_STEPS_PUBLIC <- c(
  "Type a question on Ask, or describe your survey and what you must decide: you need no key.",
  "Keep going: the chat remembers the conversation.",
  "Questions are limited per visit and per day to keep the cost modest, so start a new conversation when you change subject.")

# The Start here card "Who decides what" (R/shell.R, shared, speaks of fields, which this tool does not
#   have): this file is sourced after it, so these are the words shown.
WHO_DECIDES <- list(
  c("The chat", "finds what the library says, explains it and advises."),
  c("R", "checks every citation, formula and function in an answer before you see it."),
  c("You", "decide: it does not see or run your data."))

# The shared key box (R/llm.R) speaks of fields while there is no key: the same line without them.
status_line <- local({
  shared = status_line
  function(kind, ...) if (grepl("^No key yet", paste0(..., collapse = ""))) shared(kind, "No key yet. Paste one to use the chat.") else shared(kind, ...)
})

# ---- the password ----------------------------------------------------------------------------------
# A copy whose variable PASSWORD_VAR is set (in the content's Vars on Connect) asks for that password first, and
#   the modules that read the store, search and answer start only once it is given: the page behind the box holds
#   nothing from the library. The password is in no file, only in the variable. After PASSWORD_TRIES wrong tries
#   each further try waits PASSWORD_WAIT_S seconds. With the variable unset there is no box, except on a copy that
#   runs on the server's key with the full library (PASSWORD_REQUIRED, app.R): that copy stays shut, saying so,
#   until both the password and the key are set, so it is never open before it is set up.
PASSWORD_VAR <- "SURVAI_PASSWORD"
PASSWORD_TRIES <- 5L
PASSWORD_WAIT_S <- 5
app_password <- function() Sys.getenv(PASSWORD_VAR)
password_ok <- function(given, want = app_password())
  nzchar(want) && is.character(given) && length(given) == 1L && identical(enc2utf8(given), enc2utf8(want))
PASSWORD_JS <- paste(
  "$(document).on('keyup', '#app_password', function(e) { if (e.key === 'Enter') $('#app_password_go').click(); });",
  "$(document).on('shown.bs.modal', function() { $('#app_password').trigger('focus'); });")
PASSWORD_UNSET <- "This copy is not set up yet: its password or its key is not set. Nothing runs until both are."
password_gate <- function(input, output, session, start, required = isTRUE(get0("PASSWORD_REQUIRED", envir = globalenv()))) {
  if (required && (!nzchar(app_password()) || !nzchar(key_in_force(session$token) %||% ""))) {
    showModal(modalDialog(title = "SurvAI Expert", tags$p(PASSWORD_UNSET), footer = NULL, easyClose = FALSE, size = "s"))
    return(invisible(NULL))
  }
  if (!nzchar(app_password())) return(start())
  tries = 0L
  note = reactiveVal("")
  output$app_password_note = renderText(note())
  showModal(modalDialog(title = "SurvAI Expert", tags$script(HTML(PASSWORD_JS)),
                        passwordInput("app_password", "Password", width = "100%"),
                        tags$div(class = "small text-danger", textOutput("app_password_note", inline = TRUE)),
                        footer = actionButton("app_password_go", "Open", class = "btn-primary"), easyClose = FALSE, size = "s"))
  go = observeEvent(input$app_password_go, {
    if (tries >= PASSWORD_TRIES) Sys.sleep(PASSWORD_WAIT_S)
    if (password_ok(input$app_password)) {
      go$destroy()
      removeModal()
      start()
    } else {
      tries <<- tries + 1L
      updateTextInput(session, "app_password", value = "")
      note("That is not the password.")
    }
  })
  invisible(NULL)
}

# One state object for a session: the key box writes key_ok (R/llm.R), the pipeline's count calls.
new_state <- function() reactiveValues(key_ok = FALSE, calls = 0L)

# APP_LLM (R/llm.R, shared) as a profile gives it, for the key box's check: app.R puts this in its place.
profile_chat_llm <- function(profile = MODEL_PROFILE) {
  p = MODEL_PROFILES[[profile]]
  list(format = "openai", base_url = p$base_url, key_var = p$key_env, model = p$worker$id,
       max_tokens = 4000, timeout = 120, cache = "none")
}

# The key box's check. A key that belongs to the other provider is refused in words before any call, so
#   it is never sent to the wrong one. The Claude API profiles check the key and the model on the API's model
#   route, an OpenRouter profile on OpenRouter's; any other endpoint through check_connection().
SURVAI_ANTHROPIC_KEY <- "This is an Anthropic key. This copy of SurvAI is set to OpenRouter and needs an OpenRouter key (it starts with sk-or-)."
SURVAI_OPENROUTER_KEY <- "This is an OpenRouter key. This copy of SurvAI calls Claude on the Claude API and needs an Anthropic key (it starts with sk-ant-)."
survai_key_check <- function(key, cfg = APP_LLM, get = survai_get) {
  claude = grepl("api[.]anthropic[.]com", cfg$base_url %||% "")
  if (claude && grepl("^sk-or-", key)) return(list(ok = FALSE, message = SURVAI_OPENROUTER_KEY))
  if (claude) return(claude_key_check(key, cfg, get))
  if (grepl("^sk-ant-", key)) return(list(ok = FALSE, message = SURVAI_ANTHROPIC_KEY))
  if (grepl("openrouter[.]ai", cfg$base_url %||% "")) return(openrouter_key_check(key, cfg, get))
  r = check_connection(key, cfg)
  if (!isTRUE(r$ok) && grepl("^<", cfg$base_url %||% ""))
    r$message = paste0("The '", MODEL_PROFILE, "' profile has no endpoint yet (app.R, MODEL_PROFILES). ",
                       "At home, set SURVAI_PROFILE=test in .Renviron, or leave it unset, and use an Anthropic key.")
  r
}

# The Claude API: GET /models/{id} is 200 for a working key and a model it lists, 401 for a wrong key,
#   404 for an unknown model. No prompt is sent and it costs nothing. This is the API's own route, not the
#   OpenAI-compatible one the chat calls use, so it takes the anthropic-version header (survai_get()).
ANTHROPIC_VERSION <- "2026-10-21"
claude_key_check <- function(key, cfg, get = survai_get) {
  r = get(paste0(cfg$base_url, "/models/", cfg$model), key)
  if (is.na(r$status))
    return(list(ok = FALSE, message = paste0("The Claude API could not be reached: ", substr(gsub(key, "[key]", r$error %||% "", fixed = TRUE), 1, 200))))
  if (r$status == 401L) return(list(ok = FALSE, message = "The Claude API does not know this key: check that it was copied whole."))
  if (r$status == 404L)
    return(list(ok = FALSE, message = paste0("The key works, but the Claude API does not list ", cfg$model, ", the model this tool is set to use.")))
  if (r$status != 200L) {
    why = substr(gsub(key, "[key]", r$body$error$message %||% "", fixed = TRUE), 1, 200)
    return(list(ok = FALSE, message = paste0("The Claude API answered ", r$status, " for this key.", if (nzchar(why)) paste0(" It said: ", why))))
  }
  list(ok = TRUE, message = paste0("Connected to the Claude API. ", cfg$model, " is available."))
}

# OpenRouter: ellmer's model list cannot read OpenRouter's reply, so the key is checked on
#   OpenRouter's own key endpoint (GET /key: 200 for a working key, 401 for a wrong one) and
#   the model on its model list. Neither sends a prompt or costs anything. get(url, key)
#   returns list(status, body); a test passes its own.
survai_get <- function(url, key = NULL) {
  req = httr2::req_error(httr2::req_timeout(httr2::request(url), 30), is_error = function(r) FALSE)
  if (!is.null(key)) req = httr2::req_auth_bearer_token(req, key)
  if (startsWith(url, "https://api.anthropic.com/")) req = httr2::req_headers(req, `anthropic-version` = ANTHROPIC_VERSION)
  r = tryCatch(httr2::req_perform(req), error = function(e) e)
  if (inherits(r, "error")) return(list(status = NA_integer_, body = NULL, error = conditionMessage(r)))
  list(status = httr2::resp_status(r), body = tryCatch(httr2::resp_body_json(r), error = function(e) NULL))
}
openrouter_key_check <- function(key, cfg, get = survai_get) {
  k = get(paste0(cfg$base_url, "/key"), key)
  if (is.na(k$status))
    return(list(ok = FALSE, message = paste0("OpenRouter could not be reached: ", substr(gsub(key, "[key]", k$error %||% "", fixed = TRUE), 1, 200))))
  if (k$status == 401L) return(list(ok = FALSE, message = "OpenRouter does not know this key: check that it was copied whole."))
  if (k$status != 200L) return(list(ok = FALSE, message = paste0("OpenRouter answered ", k$status, " for this key.")))
  m = get(paste0(cfg$base_url, "/models"))
  ids = purrr::map_chr(m$body$data %||% list(), function(x) x$id %||% "")
  if (!cfg$model %in% ids)
    return(list(ok = FALSE, message = paste0("The key works, but OpenRouter does not list ", cfg$model, ", the model this tool is set to use.")))
  list(ok = TRUE, message = paste0("Connected to OpenRouter. ", cfg$model, " is available."))
}

# ---- the chat's words ------------------------------------------------------------------------------
MESSAGE_MAX_CHARS <- 6000L
GREETING <- paste(
  "Hello. I am an AI survey methodologist, glad to help you get your survey right. Ask me a question, or tell me about",
  "your survey and what you need to decide. I will tell you when I am not sure.")
GREETING_PUBLIC <- "Hello. I am an AI assistant that answers in Kevin's voice. Ask me a survey methodology question, or tell me about your survey and what you need to decide."
EXAMPLES <- c("What is the design effect from unequal weighting?",
              "How do I rake survey weights in R?",
              "Only 12% of my sample answered. Can I still use the results?")
PLACEHOLDER <- "Ask a question, or describe your survey"

# The first message: the greeting, then examples that are sent when pressed (shinychat's suggestions).
greeting_message <- function()
  paste0(if (isTRUE(PUBLIC)) GREETING_PUBLIC else GREETING, "\n\n",
         paste0("- <span class=\"suggestion submit\">", EXAMPLES, "</span>", collapse = "\n"))

# ---- the page --------------------------------------------------------------------------------------
mod_ask_ui <- function(id) {
  ns = NS(id)
  tool_tab(APP_TOOL,
    tags$script(HTML(APP_JS)),
    tags$div(class = "survai-chat",
      shinychat::chat_ui(ns("chat"), messages = list(greeting_message()), placeholder = PLACEHOLDER, width = "100%", height = "100%", fill = TRUE)),
    tags$div(class = "survai-tools",
      if (!isTRUE(PUBLIC)) tags$div(class = "survai-upload", title = "A survey's technical or methodology report, PDF or Word",
                                    fileInput(ns("file"), NULL, accept = c(".pdf", ".docx"), buttonLabel = "Upload a report (PDF or Word)")),
      actionButton(ns("new"), "New conversation", class = "btn-sm"),
      downloadButton(ns("download"), "Download", class = "btn-sm btn-outline-secondary", icon = NULL),
      tags$span(class = "small text-muted survai-calls", textOutput(ns("calls"), inline = TRUE))))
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

# asker: converse(), or a test's stub; reader: read_report(), or a test's stub.
mod_ask_server <- function(id, state, con, asker = converse, reader = read_report) {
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

    observeEvent(input$chat_user_input, {
      q = str_trim(input$chat_user_input %||% "")
      # Whatever goes wrong ends in a message: shinychat's box stays locked until one comes.
      tryCatch(answer(q), error = function(e) say(paste("Something went wrong, so there is no answer:", str_split_1(conditionMessage(e), "\n")[1]), "survai-warn"))
    })
    answer = function(q) {
      if (!nzchar(q)) return(say("Type a question."))
      keep_turn(who = "you", text = q)
      if (nchar(q) > MESSAGE_MAX_CHARS) return(say(sprintf("That message is too long: keep it under %s characters.", format(MESSAGE_MAX_CHARS, big.mark = ","))))
      link = open_for()
      refused = NULL
      r = ask_in_session(session, state, q, asker, con = con, context = context(), open_input = link$id, notify = function(note, type) refused <<- note)
      if (is.null(r)) return(say(refused %||% "There is no answer.", "survai-warn"))
      if (!is.null(r$reply)) {
        context(add_turn(context(), q, r$reply))
        return(say(r$reply))
      }
      if (is.null(r$error)) {
        context(add_turn(context(), q, r$answer))
        link$listen(r$cited)
      }
      keep_turn(who = "answer", result = r)
      show(tags$div(class = "survai-answer", answer_view(r, link$id)))
    }

    # A report: read as soon as it is uploaded. The page says how many calls it used.
    observeEvent(input$file, {
      name = input$file$name
      keep_turn(who = "you", text = paste("Uploaded", name))
      show(tags$p("Uploaded ", tags$strong(name)), "user")
      tryCatch(read(input$file$datapath, name), error = function(e) say(paste("The report could not be read:", str_split_1(conditionMessage(e), "\n")[1]), "survai-warn"))
    })
    read = function(path, name) {
      rep = report_text(path, name)
      if (!is.null(rep$note)) return(say(rep$note, "survai-warn"))
      key = session_key(session$token)
      if (is.null(key)) return(say(no_key_note(), "survai-warn"))
      n = report_calls(report_parts(rep$pages))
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
      paste0(calls_in_window(session$token), " model calls used",
             if (!is.na(CALLS_PER_WINDOW)) sprintf(" of %d", CALLS_PER_WINDOW), sprintf(" in %s hours", CALLS_WINDOW_HOURS))
    })
    # It runs outside the session's reactive domain: the key is looked up by its token.
    output$download <- downloadHandler(
      filename = function() paste0("survai-conversation-", format(Sys.time(), "%Y%m%d-%H%M"), ".html"),
      content = function(file) isolate(conversation_html(file, turns(), session$token)))
  })
}

# ---- the conversation on paper ----------------------------------------------------------------------
# The answer rendered again with no links (a link opens a source in the app, not on paper).
answer_on_paper <- function(r) {
  if (!is.null(r$error)) return(tags$p("The question could not be answered: ", r$error))
  rn = renumber_sources(r$answer, r$gathered)
  notes = flag_notes(r$checks)
  tagList(HTML(render_answer(rn$answer, rn$gathered, NULL)$html),
          if (length(notes)) tags$ul(purrr::map(notes, tags$li)),
          if (isTRUE(SHOW_SOURCES) && nrow(rn$cited)) tagList(tags$p(tags$strong("Sources")), tags$ol(purrr::map2(rn$cited$description, source_title(rn$cited$markdown, rn$cited$title), function(d, ti) tags$li(d, " (", ti, ")")))),
          tags$p(tags$em(MODE_LINE[[r$mode %||% "lookup"]])),
          if (isTRUE(PUBLIC)) tags$p(tags$em(PUBLIC_ANSWER_LINE)))
}

# The limits on paper: the Methodology page's own section.
survai_limits <- function() {
  text = read_md(METHODOLOGY_MD)
  if (isTRUE(PUBLIC)) text = purrr::reduce2(names(PUBLIC_METHOD_EDITS), unname(PUBLIC_METHOD_EDITS),
                                            function(t, a, b) stringr::str_replace_all(t, stringr::fixed(a), b), .init = text)
  md_page(md_sections(text)[["Limits"]] %||% "")
}

# One HTML file, drawn on white: the conversation in order, the limits, and in the public copy the AI label above and below.
#   The key in force is taken out.
conversation_html <- function(file, turns, token) {
  label = if (isTRUE(PUBLIC)) PUBLIC_LABEL else ""
  mark = if (nzchar(label)) tags$div(style = "background:#b40404; color:#fff; text-align:center; font-weight:700; padding:4px 8px; font-size:12px;", label)
  one = function(t) switch(t$who,
    you = tags$div(style = "background:#eef3f7; border-radius:8px; padding:8px 14px; margin:24px 0 8px; font-weight:600; white-space:pre-wrap;", t$text),
    tool = tags$p(style = "white-space:pre-wrap;", t$text),
    answer = answer_on_paper(t$result),
    report = report_view(t$report, t$name))
  title = paste("SurvAI Expert,", format(Sys.time(), "%Y-%m-%d %H:%M"))
  htmltools::save_html(tags$html(
    tags$head(tags$meta(charset = "utf-8"), tags$title(title),
              tags$style(HTML("pre { background:#f5f5f5; padding:8px 10px; overflow-x:auto; } button { display:none; } table { border-collapse:collapse; } td, th { border:1px solid #ccc; padding:3px 8px; }"))),
    tags$body(style = "font-family: system-ui, 'Segoe UI', Arial, sans-serif; margin:0; color:#111; background:#fff; line-height:1.5;", mark,
              tags$main(style = "max-width: 820px; margin: 2rem auto; padding: 0 1rem;", tags$h1(title),
                        if (length(turns)) purrr::map(turns, one) else tags$p("Nothing has been asked yet."), tags$h2("Limits"), survai_limits()),
              mark)), file)
  key = key_in_force(token)
  if (nzchar(key %||% "")) {
    txt = readLines(file, encoding = "UTF-8", warn = FALSE)
    writeLines(gsub(key, "[key]", txt, fixed = TRUE), file, useBytes = TRUE)
  }
  invisible(file)
}
