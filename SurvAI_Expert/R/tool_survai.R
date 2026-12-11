# tool_survai.R: the Ask tab, on the DrSvyR engine. Three parts: the question and its answer (the
#   question's card, the survey's and the data's cards), Formulas, and the Report reader (not on the
#   public profile). Confirming the question is asking it: the pipeline (ask(), R/pipeline.R) runs
#   on Confirm, with the applied survey and data. The chat's calls go to the profile's endpoint with
#   the session's key and count against the call limits. Function definitions and constants only.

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

# A draft would be prose written by the chat; here answers come only from the library.
DRAFT_REFUSED <- "The chat writes no text of its own here: an answer comes from the library when you confirm the question on its card."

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

# What R shows beside a proposed question, above Confirm.
question_evidence <- function(followup)
  tags$div(class = "small",
           paste0("Confirming asks it: ", calls_per_question(), " model calls (",
                  if (isTRUE(RERANK)) "a plan, a ranking of what was found and an answer" else "a plan and an answer", ")."),
           if (followup) " It follows up on the last answers; press New topic first for a fresh start.")

question_card <- function(state, followup) {
  f = field_by_id(APP_FIELDS, "question")
  st = card_state("question", APP_FIELDS, state)
  q = format_value(field_slot(state, "question")$value)
  app_card(CARD_TITLES[["question"]],
           switch(st, confirmed = paste0("Asked: ", stringr::str_trunc(q, 160), " To ask a follow-up, open Show and change it."),
                  proposed = "Proposed. Read it, then press Confirm to ask it.",
                  "Type it here, or tell the chat. A question is asked when you confirm it."),
           field_ui(NS("fields"), f, state, evidence = question_evidence(followup)), st)
}

# The survey's and the data's cards: optional, applied as typed, so they stay open.
optional_card <- function(card, state)
  app_card(CARD_TITLES[[card]], if (identical(card, "survey")) MY_SURVEY_HELP else MY_DATA_HELP,
           purrr::map(card_fields(card), function(f) field_ui(NS("fields"), f, state)), "open")

# ---- the Ask tab ------------------------------------------------------------------------------------

mod_ask_ui <- function(id) {
  ns = NS(id)
  tool_tab(APP_TOOL,
    tags$script(HTML(APP_JS)),
    bslib::navset_underline(id = ns("part"),
      bslib::nav_panel("Question and answer", value = "qa",
        uiOutput(ns("question_card")),
        tags$div(class = "survai-mode",
                 radioButtons(ns("answer_mode"), NULL, choices = MODE_CHOICES, selected = "auto", inline = TRUE),
                 tags$p(class = "small text-muted", MODE_HELP)),
        tags$div(class = "survai-topic",
                 actionButton(ns("new_topic"), "New topic", class = "btn-sm"),
                 textOutput(ns("topic"), inline = TRUE)),
        tags$p(class = "small text-muted", textOutput(ns("calls"), inline = TRUE)),
        uiOutput(ns("answer")),
        tags$p(downloadButton(ns("report"), "Download the report", class = "btn-sm btn-outline-secondary")),
        bslib::accordion(open = FALSE, class = "survai-optional",
          bslib::accordion_panel("Your survey and your data (optional)",
                                 uiOutput(ns("survey_card")), uiOutput(ns("data_card"))))),
      bslib::nav_panel("Formulas", value = "formulas", formulas_ui(ns("formulas"))),
      if (!isTRUE(PUBLIC)) bslib::nav_panel("Report reader", value = "report", report_ui(ns("report")))))
}

# asker: ask(), or a test's stub. The answer is state$result, which tool_facts() reads.
mod_ask_server <- function(id, state, con, asker = ask, reader = read_report) {
  moduleServer(id, function(input, output, session) {
    ns = session$ns
    context = reactiveVal(NULL)
    seen = reactiveVal(0L)

    output$question_card = renderUI(question_card(state, !is.null(context())))
    output$survey_card = renderUI(optional_card("survey", state))
    output$data_card = renderUI(optional_card("data", state))

    # A question runs when the log shows it confirmed: by the analyst's Confirm, or by "Show me how
    #   in R" on Formulas, which sets and confirms it in one act with a formula pinned first.
    observeEvent(state$log, {
      log = state$log
      new = utils::tail(log, length(log) - seen())
      seen(length(log))
      if (any(purrr::map_lgl(new, function(e) identical(e$field, "question") && startsWith(e$event %||% "", "confirmed"))))
        run_question()
    })
    run_question = function() {
      q = field_value(state, "question")
      if (is.null(q)) return()
      pin = isolate(state$pending_pin)
      state$pending_pin <- NULL
      bslib::nav_select("part", "qa", session = session)
      # A pinned formula ("Show me how in R") is asked as before: no follow-up and no forced mode.
      r = ask_in_session(session, state, str_squish(q), asker, con = con, open_input = ns("open"),
                         context = if (is.null(pin)) context(), my_data = fields_my_data(state), pin = pin,
                         mode = if (is.null(pin) && isTRUE(input$answer_mode %in% MODES)) input$answer_mode)
      if (is.null(r)) return()
      state$result <- r
      results_shown(state)
      if (is.null(r$error) && is.null(pin)) context(add_turn(context(), r$question, r$answer))
    }
    # New topic: the follow-up is dropped and the question emptied.
    observeEvent(input$new_topic, {
      context(NULL)
      state$result <- NULL
      field_clear(state, APP_FIELDS, "question", "New topic")
    })
    output$topic = renderText(if (is.null(context())) "" else "Follow-up: the last questions and answers are kept.")
    output$calls = renderText({
      state$calls
      paste0("Each question uses ", calls_per_question(), " model calls. ",
             sprintf("This session has used %d calls in the last %s hours.", calls_in_window(session$token), CALLS_WINDOW_HOURS),
             if (!is.na(CALLS_PER_WINDOW)) sprintf(" The limit of %d is %s.", CALLS_PER_WINDOW,
                                                    if (isTRUE(SERVER_KEY)) "per visit" else "per person, so your other sessions count too"))
    })
    output$answer = renderUI({
      r = state$result
      if (is.null(r)) return(NULL)
      bslib::card(class = "survai-answer", bslib::card_header(r$question), answer_view(r, ns("open")))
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
