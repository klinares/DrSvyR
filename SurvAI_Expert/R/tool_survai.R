# tool_survai.R: the Ask tab, on the DrSvyR engine. Three parts: the question and its answer (the
#   question's card, the survey's and the data's cards, behind the hand route), Formulas, and the
#   Report reader (not on the public profile). The interview (phase T8): the chat fills the fields, R
#   shows them in the chat, and the analyst's Approve under that summary is asking the question: the
#   pipeline (ask(), R/pipeline.R) runs on Approve (survai_approved()), with the applied survey and
#   data. The chat's calls go to the profile's endpoint with the session's key and count against the
#   call limits. Function definitions and constants only.

# One state object, passed to every module: the fields and the decision log (R/fields.R), the chat's
#   record, the last answer (result) and report read, and a formula waiting to be pinned first.
new_state <- function() reactiveValues(fields = fields_init(APP_FIELDS), log = list(), chat_log = list(), key_ok = FALSE,
                                       results_shown = FALSE, calls = 0L, result = NULL, report_read = NULL, pending_pin = NULL)

# ---- the chat's model: the profile's worker, on the profile's endpoint ---------------------------

# APP_LLM (R/llm.R, shared) as a profile gives it: app.R puts this in its place.
profile_chat_llm <- function(profile = MODEL_PROFILE) {
  p = MODEL_PROFILES[[profile]]
  list(format = "openai", base_url = p$base_url, key_var = p$key_env, model = p$worker$id,
       max_tokens = 4000, timeout = 120, cache = "none")
}

# The key box's check: an Anthropic key is refused in words, because the library search needs
#   an OpenAI-compatible endpoint with embeddings (OpenRouter at home); any other key goes to
#   check_connection() on the profile's endpoint.
SURVAI_ANTHROPIC_KEY <- paste0("This is an Anthropic key. SurvAI needs an OpenRouter key (it starts with sk-or-): ",
                               "the library search uses OpenRouter's embeddings, which Anthropic does not offer.")
survai_key_check <- function(key, cfg = APP_LLM, get = survai_get) {
  if (grepl("^sk-ant-", key)) return(list(ok = FALSE, message = SURVAI_ANTHROPIC_KEY))
  if (grepl("openrouter[.]ai", cfg$base_url %||% "")) return(openrouter_key_check(key, cfg, get))
  r = check_connection(key, cfg)
  if (!isTRUE(r$ok) && grepl("^<", cfg$base_url %||% ""))
    r$message = paste0("The '", MODEL_PROFILE, "' profile has no endpoint yet (app.R, MODEL_PROFILES). ",
                       "At home, set SURVAI_PROFILE=test in .Renviron, or leave it unset, and use an OpenRouter key.")
  r
}

# OpenRouter: ellmer's model list cannot read OpenRouter's reply, so the key is checked on
#   OpenRouter's own key endpoint (GET /key: 200 for a working key, 401 for a wrong one) and
#   the model on its model list. Neither sends a prompt or costs anything. get(url, key)
#   returns list(status, body); a test passes its own.
survai_get <- function(url, key = NULL) {
  req = httr2::req_error(httr2::req_timeout(httr2::request(url), 30), is_error = function(r) FALSE)
  if (!is.null(key)) req = httr2::req_auth_bearer_token(req, key)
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

# A draft would be prose written by the chat; here answers come only from the library.
DRAFT_REFUSED <- "The chat writes no text of its own here: an answer comes from the library when you press Approve under R's summary of your question."

# The chat's call. Every attempt is one model call: the call limits are checked before it and it
#   is counted, so at the limit the chat says so and nothing is sent. complete is llm_complete().
chat_ask_for <- function(token, state, complete = function(...) llm_complete(...)) function(prompt, system_prompt) {
  key = session_key(token)
  if (is.null(key)) stop(no_key_note(), call. = FALSE)
  obj = llm_json(prompt, system_prompt, key, complete = function(system_prompt, user, key) {
    note = call_limit_note(1L, token)
    if (!is.null(note)) rlang::abort(note, class = "llm_client_error")
    add_calls(1L, token)
    state$calls <- (state$calls %||% 0L) + 1L
    complete(system_prompt, user, key)
  })
  if (identical(obj$type, "draft")) stop(DRAFT_REFUSED, call. = FALSE)
  obj
}

# A tool control that ran (a report read): logged beside the fields, in the decision log's shape.
tool_log <- function(state, label, value, event)
  state$log <- c(state$log, list(list(time = format(Sys.time(), "%Y-%m-%d %H:%M:%S"), field = "tool", label = label,
                                      value = value, by = "analyst", gated = FALSE, event = event,
                                      after_results = isTRUE(isolate(state$results_shown)))))

# ---- the cards ------------------------------------------------------------------------------------

CARD_TITLES <- c(question = "Your question", survey = "Your survey (optional)", data = "The columns in your data file (optional)")

card_fields <- function(card) purrr::keep(APP_FIELDS, function(f) identical(f$card, card))

# What asking a question costs, in words: beside a proposed question and in R's summary.
QUESTION_FOLLOWUP <- "It follows up on the last answers; press New topic first for a fresh start."
question_cost <- function()
  paste0("Approve asks it: ", calls_words(), " (", question_steps(), ").")

# The steps of a question, in words. In agent mode a manager model chooses each search (R/agent.R).
question_steps <- function() {
  if (identical(RETRIEVAL_MODE, "agent")) {
    steps = c("a plan", paste0("up to ", AGENT_MAX_SEARCHES, " searches chosen by a manager model"),
              if (isTRUE(RERANK)) "a ranking of what each passage search found", "an answer")
    return(paste0(paste(head(steps, -1), collapse = ", "), " and ", tail(steps, 1)))
  }
  if (isTRUE(RERANK)) "a plan, a ranking of what was found and an answer" else "a plan and an answer"
}

# What R shows beside a proposed question on its card.
question_evidence <- function(followup)
  tags$div(class = "small", question_cost(), if (followup) paste0(" ", QUESTION_FOLLOWUP))

question_card <- function(state, followup) {
  f = field_by_id(APP_FIELDS, "question")
  st = card_state("question", APP_FIELDS, state)
  q = format_value(field_slot(state, "question")$value)
  app_card(CARD_TITLES[["question"]],
           switch(st, confirmed = paste0("Asked: ", stringr::str_trunc(q, 160), " To ask a follow-up, change it and press Approve in the chat."),
                  proposed = "Proposed. R shows it in the chat: press Approve there to ask it.",
                  "Type it here, or tell the chat. A question is asked when you press Approve in the chat."),
           field_ui(NS("fields"), f, state, evidence = question_evidence(followup)), st)
}

# The survey's and the data's cards: optional, applied as typed, so they stay open.
optional_card <- function(card, state)
  app_card(CARD_TITLES[[card]], if (identical(card, "survey")) MY_SURVEY_HELP else MY_DATA_HELP,
           purrr::map(card_fields(card), function(f) field_ui(NS("fields"), f, state)), "open")

# Whether the chat can be used: the key pasted and checked, or (public) the server's key is there.
survai_has_key <- function(state, token)
  isTRUE(state$key_ok) || (isTRUE(SERVER_KEY) && !is.null(session_key(token)))

# The fields behind the hand route (fields.R): every field here is filled by the interview, and by
#   hand only when the analyst opens it. Under the public profile there is no key box, so with no
#   server key the hand route's no-key line is that the assistant is not available (no_key_note()).
survai_hand <- function(state, token, followup)
  hand_route(NS("fields"), state, has_key = survai_has_key(state, token),
             no_key = if (isTRUE(SERVER_KEY)) no_key_note() else HAND_NO_KEY,
             cards = tagList(question_card(state, followup),
                             tags$div(class = "survai-optional", optional_card("survey", state), optional_card("data", state))))

# ---- the interview (phase T8) -----------------------------------------------------------------------
# What R adds to its summary of the question (mod_chat_server(summary_extra =)): what Approve will do,
#   whether it follows up on the last answers, and how it is answered (the Ask tab's mode).
survai_summary <- function(state, stage) {
  mode = state$answer_mode %||% "auto"
  c(question_cost(), if (isTRUE(state$followup)) QUESTION_FOLLOWUP,
    paste0("How it is answered: ", names(MODE_CHOICES)[match(mode, MODE_CHOICES)] %|NA% names(MODE_CHOICES)[1], "."))
}

# The analyst's Approve (mod_chat_server(approved =)): the question is asked, as Confirm asked it
#   before, by the Ask tab's run_question(), which state$ask_now wakes. R's line in the chat.
APPROVED_ASKS <- "Approved. The question is being answered on Ask."
ANSWER_BEFORE_RESTART <- "Asked before you started over: kept here and in the report."
survai_approved <- function(stage, state) {
  state$ask_now <- (shiny::isolate(state$ask_now) %||% 0L) + 1L
  APPROVED_ASKS
}

# ---- the Ask tab ------------------------------------------------------------------------------------

mod_ask_ui <- function(id) {
  ns = NS(id)
  tool_tab(APP_TOOL,
    tags$script(HTML(APP_JS)),
    bslib::navset_underline(id = ns("part"),
      bslib::nav_panel("Question and answer", value = "qa",
        tags$p(class = "small text-muted",
               "Tell the chat what you want to know, or describe your situation for advice. R shows your question in the chat; it is asked when you press Approve there."),
        uiOutput(ns("hand")),
        tags$div(class = "survai-mode",
                 radioButtons(ns("answer_mode"), NULL, choices = MODE_CHOICES, selected = "auto", inline = TRUE),
                 tags$p(class = "small text-muted", MODE_HELP)),
        tags$div(class = "survai-topic",
                 actionButton(ns("new_topic"), "New topic", class = "btn-sm"),
                 textOutput(ns("topic"), inline = TRUE)),
        tags$p(class = "small text-muted", textOutput(ns("calls"), inline = TRUE)),
        uiOutput(ns("answer")),
        tags$p(downloadButton(ns("report"), "Download the report", class = "btn-sm btn-outline-secondary"))),
      bslib::nav_panel("Formulas", value = "formulas", formulas_ui(ns("formulas"))),
      if (!isTRUE(PUBLIC)) bslib::nav_panel("Report reader", value = "report", report_ui(ns("report")))))
}

# asker: ask(), or a test's stub. The answer is state$result, which tool_facts() reads.
mod_ask_server <- function(id, state, con, asker = ask, reader = read_report) {
  moduleServer(id, function(input, output, session) {
    ns = session$ns
    context = reactiveVal(NULL)
    # The follow-up is kept in state too, for R's summary (survai_summary()).
    set_context = function(x) {
      context(x)
      state$followup <- !is.null(x)
    }
    # An answer shown before a start over stays, marked as such, and stays in the report.
    before_restart = reactiveVal(FALSE)

    output$hand = renderUI(survai_hand(state, session$token, !is.null(context())))
    observeEvent(input$answer_mode, state$answer_mode <- input$answer_mode)

    # A question runs on the analyst's Approve under R's summary in the chat (survai_approved()
    #   raises state$ask_now), and only while that approval holds. "Show me how in R" on Formulas
    #   proposes it with a formula pinned first, and the same Approve asks it.
    observeEvent(state$ask_now, run_question())
    # Start over (the chat's): the follow-up goes; the answer on the page stays, marked.
    observeEvent(state$restarts, {
      set_context(NULL)
      state$pending_pin <- NULL
      before_restart(!is.null(state$result))
    })
    run_question = function() {
      q = field_value(state, "question")
      if (is.null(q) || !approval_holds(state, APP_FIELDS, "all")) return()
      pin = isolate(state$pending_pin)
      state$pending_pin <- NULL
      # A pin is for the question "Show me how in R" proposed, not for one put in its place since.
      if (!is.null(pin) && !identical(q, formula_question(pin$name))) pin = NULL
      bslib::nav_select("part", "qa", session = session)
      # A pinned formula ("Show me how in R") is asked as before: no follow-up and no forced mode.
      r = ask_in_session(session, state, str_squish(q), asker, con = con, open_input = ns("open"),
                         context = if (is.null(pin)) context(), my_data = fields_my_data(state), pin = pin,
                         mode = if (is.null(pin) && isTRUE(input$answer_mode %in% MODES)) input$answer_mode)
      if (is.null(r)) return()
      state$result <- r
      before_restart(FALSE)
      results_shown(state)
      if (is.null(r$error) && is.null(pin)) set_context(add_turn(context(), r$question, r$answer))
    }
    # New topic: the follow-up is dropped and the question emptied.
    observeEvent(input$new_topic, {
      set_context(NULL)
      state$result <- NULL
      before_restart(FALSE)
      field_clear(state, APP_FIELDS, "question", "New topic")
    })
    output$topic = renderText(if (is.null(context())) "" else "Follow-up: the last questions and answers are kept.")
    output$calls = renderText({
      state$calls
      paste0("Each question uses ", calls_words(), ". ",
             sprintf("This session has used %d calls in the last %s hours.", calls_in_window(session$token), CALLS_WINDOW_HOURS),
             if (!is.na(CALLS_PER_WINDOW)) sprintf(" The limit of %d is %s.", CALLS_PER_WINDOW,
                                                    if (isTRUE(SERVER_KEY)) "per visit" else "per person, so your other sessions count too"))
    })
    output$answer = renderUI({
      r = state$result
      if (is.null(r)) return(NULL)
      bslib::card(class = "survai-answer", bslib::card_header(r$question),
                  if (before_restart()) tags$p(class = "small text-muted survai-stale", ANSWER_BEFORE_RESTART),
                  answer_view(r, ns("open")))
    })
    observeEvent(input$open, open_source(state$result, input$open))
    # The report, the one download. It runs outside the session's reactive domain: the key is looked up by its token.
    output$report <- downloadHandler(
      filename = function() paste0("survai-report-", format(Sys.time(), "%Y%m%d-%H%M"), ".html"),
      content = function(file) isolate(survai_report(file, state, session$token)))

    formulas_server("formulas", state, con)
    if (!isTRUE(PUBLIC)) report_server("report", state, reader)
  })
}


# ---- the report ------------------------------------------------------------------------------------

# The answer on paper: rendered again with no links (a link opens a source in the app, not on paper),
#   its sources only when SHOW_SOURCES.
answer_on_paper <- function(r) {
  rn = renumber_sources(r$answer, r$gathered)
  tagList(HTML(render_answer(rn$answer, rn$gathered, NULL)$html),
          tags$p(tags$em(MODE_LINE[[r$mode %||% "lookup"]])),
          if (isTRUE(PUBLIC)) tags$p(tags$em(PUBLIC_ANSWER_LINE)))
}

paper_rows <- function(labels, values)
  tags$table(style = "border-collapse:collapse; font-size:14px;",
             tags$tbody(purrr::map2(labels, values, function(l, v) tags$tr(
               tags$td(style = "padding:3px 12px 3px 0; color:#555; vertical-align:top;", l),
               tags$td(style = "padding:3px 0;", v)))))

# The limits on paper: the Methodology page's own section.
survai_limits <- function() {
  text = read_md(METHODOLOGY_MD)
  if (isTRUE(PUBLIC)) text = purrr::reduce2(names(PUBLIC_METHOD_EDITS), unname(PUBLIC_METHOD_EDITS),
                                            function(t, a, b) stringr::str_replace_all(t, stringr::fixed(a), b), .init = text)
  md_page(md_sections(text)[["Limits"]] %||% "")
}

# The report: the question and the survey as applied, the answer as shown, R's check, the sources if
#   shown, the calls and cost, then the decision log and the limits. The key in force is taken out.
survai_report <- function(file, state, token) {
  r = state$result
  q = field_value(state, "question")
  given = purrr::discard(fields_my_data(state), function(v) !nzchar(v %||% ""))
  ok = !is.null(r) && is.null(r$error)
  sections = list(
    list(title = "Your question", body = tags$p(q %||% r$question %||% "No question has been asked yet.")),
    list(title = "Your survey and your data",
         body = if (length(given)) paper_rows(unname(DATA_FIELDS[names(given)]), unname(unlist(given))) else tags$p("None given.")),
    list(title = "The answer", body = if (is.null(r)) tags$p("No answer yet.") else if (!ok) tags$p("The question could not be answered: ", r$error)
                                     else answer_on_paper(r)),
    if (ok) list(title = "R's check of the answer", body = {
      notes = flag_notes(r$checks)
      if (length(notes)) tags$ul(purrr::map(notes, tags$li)) else tags$p("R's check flagged nothing.") }),
    if (ok) list(title = "Sources", body = if (!isTRUE(SHOW_SOURCES)) tags$p("This copy does not show the answer's sources.")
                                      else if (!nrow(r$cited)) tags$p("The answer cites no source.")
                                      else tags$ol(purrr::pmap(list(r$cited$description, r$cited$title, r$cited$pages), function(d, ti, pg)
                                        tags$li(d, tags$span(style = "color:#555;", paste0(" (", paste(purrr::discard(c(ti, pg), function(x) !nzchar(x %||% "")), collapse = ", "), ")")))))),
    list(title = "Calls and cost", body = tagList(
      if (ok) tags$p(sprintf("This answer used %d model call%s, about $%.4f.", r$calls, if (r$calls == 1L) "" else "s", r$usd %||% 0)),
      tags$p(sprintf("This session has used %d calls in the last %s hours.", calls_in_window(token), CALLS_WINDOW_HOURS),
             if (!is.na(CALLS_PER_WINDOW)) sprintf(" The limit is %d %s.", CALLS_PER_WINDOW, if (isTRUE(SERVER_KEY)) "per visit" else "per person"),
             if (!is.na(CALLS_PER_DAY)) sprintf(" The daily limit for everyone together is %d.", CALLS_PER_DAY)))))
  report_html(file, if (isTRUE(PUBLIC)) PUBLIC_LABEL else APP_CLASSIFICATION,
              paste("SurvAI Expert report,", format(Sys.time(), "%Y-%m-%d %H:%M")),
              purrr::compact(sections), state$log, survai_limits())
  key = key_in_force(token)
  if (nzchar(key %||% "")) {
    txt = readLines(file, encoding = "UTF-8", warn = FALSE)
    writeLines(gsub(key, "[key]", txt, fixed = TRUE), file, useBytes = TRUE)
  }
  invisible(file)
}
