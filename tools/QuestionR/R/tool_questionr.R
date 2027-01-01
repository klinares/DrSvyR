# tool_questionr.R: the Questions tab (the cards of the fields, Run, the review and the written
#   items), the facts the chat is given, and the Methodology page. A run is built from applied
#   fields only: fields_form() for the brief and field_value(state, "message") for the text sent.
#   Since phase T8 the questionnaire box stays on the tab, the job, brief and
#   message cards are behind hand_route(), R's summary in the chat ends by saying where the full
#   request is, and Run waits for the analyst's Approve there (approval_holds()).
#   Function definitions and constants only.


# ---- the full request, assembled by R ------------------------------------------------------

MESSAGE_WHY <- "assembled from the brief"
MESSAGE_WHY_RUN <- "the text sent in the last run of this job, from the same brief"

# Sets the message R assembles for the brief as it now is, as pressing "Review these questions" or
#   "Write the items" did before T3: once per brief (state$message_key), so an edit the analyst
#   proposes is kept until a field of the brief changes. When the job's last run was from the same
#   brief, the text it sent is put back, so going to the other job and back loses no edit. It is
#   proposed, set by R with its reason, and waits for the analyst's Approve.
assemble_message_field <- function(state) {
  # Not before every other required field that applies is filled: the interview asks for each of
  #   them first, and then says it has what it needs.
  waiting = purrr::some(APP_FIELDS, function(f) !identical(f$id, "message") && isTRUE(f$required) &&
                          field_applies(f, state) && is.null(field_value(state, f$id)))
  if (waiting) return(invisible(FALSE))
  job = field_value(state, "job")
  form = tryCatch(fields_form(state), error = function(e) NULL)
  if (is.null(form)) return(invisible(FALSE))
  key = list(job = job, form = form)
  if (identical(key, isolate(state$message_key))) return(invisible(FALSE))
  state$message_key <- key
  run = isolate(run_of(state, job))
  same = !is.null(run) && identical(run$form, form)
  isolate(field_set(state, APP_FIELDS, "message", if (same) run$prompt$sent else assemble_message(form),
                    by = "R", why = if (same) MESSAGE_WHY_RUN else MESSAGE_WHY))
  invisible(TRUE)
}

# ---- R's summary and Approve (the interview, phase T8) -------------------------------------

# How much of the first question R's summary shows.
SUMMARY_FIRST_CHARS <- 80L

# What QuestionR adds to R's summary (mod_chat_server(summary_extra =)): the questionnaire as
#   "N questions; the first: ...", in place of its text. Every other brief field is shown as it
#   is, and the full request, waiting for Approve, comes last as one sentence (its composed).
questionr_summary <- function(state, stage) {
  q = field_value(state, "questionnaire")
  if (is.null(q) || !field_applies(field_by_id(APP_FIELDS, "questionnaire"), state)) return(character(0))
  qs = tryCatch(split_questions(q), error = function(e) character(0))
  if (!length(qs)) return(character(0))
  first = trimws(gsub("\\s+", " ", qs[[1]]))
  if (nchar(first) > SUMMARY_FIRST_CHARS) first = paste0(substr(first, 1L, SUMMARY_FIRST_CHARS), "...")
  c(questionnaire = paste0(length(qs), if (length(qs) == 1L) " question" else " questions", "; the first: ", first))
}

# Where things stand, in one sentence, for each job: not approved (new), approved and not run, the
#   result on the page, a result from an earlier brief (approved again or not), and a run that
#   returned nothing. No digits, so a model copies none.
RUN_STATUS <- list(
  write = c(new = "Nothing has been written yet. Press Approve under the summary, then Run on the Questions tab.",
            approved = "Nothing has been written yet. Press Run on the Questions tab and the tool writes the items.",
            done = "The items are on the Questions tab, under The items.",
            stale = "The items on the Questions tab are from an earlier brief. Approve the new one, then press Run.",
            stale_approved = "The items on the Questions tab are from an earlier brief. Press Run to write new ones.",
            failed = "The last run did not return items. Press Run to try again."),
  evaluate = c(new = "Nothing has been reviewed yet. Press Approve under the summary, then Run on the Questions tab.",
               approved = "Nothing has been reviewed yet. Press Run on the Questions tab and the tool reviews the questions.",
               done = "The review is on the Questions tab, under The review.",
               stale = "The review on the Questions tab is from an earlier brief. Approve the new one, then press Run.",
               stale_approved = "The review on the Questions tab is from an earlier brief. Press Run to review again.",
               failed = "The last run did not return a review. Press Run to try again."))

# The job whose result is spoken of: the one chosen, and after a start over the one with a result.
status_job <- function(state)
  field_value(state, "job") %||% if (is.null(state$wr) && !is.null(state$ev)) "evaluate" else "write"

run_failed <- function(run, job) {
  if (identical(job, "evaluate")) identical(run$review$status, "failed") && !length(run$review$batches)
  else !identical(run$draft$status, "ok")
}

run_status <- function(state) {
  job = status_job(state)
  run = run_of(state, job)
  approved = approval_holds(state, APP_FIELDS, "all")
  case = if (is.null(run)) { if (approved) "approved" else "new" }
         else if (run_stale(state, job)) { if (approved) "stale_approved" else "stale" }
         else if (run_failed(run, job)) "failed" else "done"
  RUN_STATUS[[job]][[case]]
}

# R's line after the analyst's Approve (mod_chat_server(approved =)). Approve confirms the full
#   request; Run stays the analyst's.
questionr_approved <- function(stage, state) paste(APPROVED_LINE, run_status(state))

# The strip's button (mod_chat_server(go_to =)): to the tab where Run is, while the brief is approved
#   and there is no result from it. It never runs anything.
GO_TO_RUN <- "Go to Run on the Questions tab"
questionr_go_to <- function(state) {
  if (is.null(field_value(state, "job")) || !approval_holds(state, APP_FIELDS, "all")) return(NULL)
  job = status_job(state)
  run = run_of(state, job)
  if (!is.null(run) && !run_stale(state, job) && !run_failed(run, job)) return(NULL)
  list(label = GO_TO_RUN, tab = APP_TAB)
}

# What Run says when the approval does not hold.
RUN_WAITS <- "Press Approve under the summary in the chat first: Run sends only what you approved."

# ---- the runs, kept in the state --------------------------------------------------------

# state$ev: the last review (form, prompt, review, time); state$wr: the last written items (form,
#   prompt, draft, refine, time), with state$wr_items and state$wr_edits, the items as the analyst has
#   them. A new run of a job replaces its result; the report holds whichever results are on the page.
run_of <- function(state, job) if (identical(job, "evaluate")) state$ev else state$wr

# A result is stale when a field it was run from has changed, or, while its job is the one chosen,
#   the full request is no longer the text it sent. Changing the job alone makes neither stale.
run_stale <- function(state, job) {
  run = run_of(state, job)
  if (is.null(run)) return(FALSE)
  now = tryCatch(fields_form(state, job), error = function(e) NULL)
  !identical(now, run$form) ||
    (identical(field_value(state, "job"), job) && !identical(field_slot(state, "message")$value, run$prompt$sent))
}

# What a result was run from, one line each: the brief as the prompts give it, and for a review the
#   kinds of question and the number of questions.
run_from <- function(run)
  c(brief_lines(run$form),
    if (identical(run$form$task, "evaluate"))
      c(paste("Rules applied for these kinds of question:", paste(run$form$kinds, collapse = ", ")),
        paste("Questions:", length(split_questions(run$form$questionnaire)))),
    if (!identical(run$prompt$assembled, run$prompt$sent)) "The full request: edited by you")

# ---- what the chat is given ---------------------------------------------------------------------

# The most characters of FACTS. A long review is cut there, with a note; the fields are in FIELDS.
FACTS_MAX_CHARS <- 9000L

# The questions the analyst's last message names, by their label (Q11) or position (question 11).
asked_about <- function(state, ids) {
  you = purrr::keep(state$chat_log %||% list(), function(m) identical(m$who, "you"))
  if (!length(you)) return(integer(0))
  last = tolower(utils::tail(you, 1)[[1]]$text)
  by_id = which(purrr::map_lgl(tolower(ids), function(id) grepl(paste0("(^|[^[:alnum:]])", id, "($|[^[:alnum:]])"), last)))
  by_pos = as.integer(unlist(regmatches(last, gregexpr("(?<=question )[0-9]+|(?<=#)[0-9]+", last, perl = TRUE))))
  sort(unique(c(by_id, by_pos[by_pos >= 1L & by_pos <= length(ids)])))
}

# FACTS: first where things stand, so the length cut never takes it out; then the questions R found; after a review, the bottom line and each question's chip and flags
#   as R shaped them (label, level, why), with the text of a question the analyst asks about; after
#   a write run, the final items and what the faculty reviewer changed. Never the key; at most FACTS_MAX_CHARS.
questionr_facts <- function(state) {
  q = field_value(state, "questionnaire")
  found = if (!is.null(q)) tryCatch({
    ids = purrr::imap_chr(split_questions(q), question_id)
    paste0("Found ", length(ids), if (length(ids) == 1L) " question" else " questions", " in the questionnaire: ",
           paste(ids, collapse = ", "), ".")
  }, error = function(e) NULL)
  ev = state$ev
  review = if (!is.null(ev$review)) local({
    sh = shape_review(ev$review)
    want = asked_about(state, purrr::map_chr(sh$questions, "id"))
    c(paste0("THE REVIEW", if (run_stale(state, "evaluate")) " (stale: a field it was run from has changed since)", ":"),
      if (!is.null(ev$review$verdict)) doc_text(verdict_blocks(sh, ev$review$verdict)),
      paste("Bottom line:", paste(bottom_line(sh), collapse = " ")),
      purrr::map_chr(sh$questions, function(x) paste0(question_header(x), ": ", question_chip(x),
        if (length(x$flags)) paste0(". Flags: ", paste(purrr::map_chr(x$flags, function(fl)
          paste0(fl$label, " (", fl$level, "): ", fl$why)), collapse = " | ")) else "")),
      purrr::map_chr(sh$questions[want], function(x) paste0("Text of ", question_header(x), ", as pasted: ", x$text)),
      if (length(sh$instrument)) paste("About the questionnaire as a whole:",
        paste(purrr::map_chr(sh$instrument, function(fl) paste0(fl$label, " (", fl$level, "): ", fl$why)), collapse = " | ")))
  })
  wr = state$wr
  items = if (identical(wr$draft$status, "ok")) local({
    its = final_items(state$wr_items %||% list(), state$wr_edits %||% list())
    c(paste0("THE WRITTEN ITEMS", if (run_stale(state, "write")) " (stale: a field they were written from has changed since)", ":"),
      verdict_line(wr$verdict),
      purrr::imap_chr(its, function(it, i) paste0("Question ", i, ":\n", doc_text(question_blocks(it)),
        if (nzchar(it$changes)) paste0("\nWhat the faculty reviewer changed: ", it$changes) else "",
        paste0("\n", objections_of(wr$verdict)[[it$uid]], recycle0 = TRUE, collapse = ""))))
  })
  none = if (identical(field_value(state, "job"), "evaluate")) "No questionnaire applied."
  txt = paste(c(paste("WHERE THINGS STAND:", run_status(state)), found %||% none, review, items), collapse = "\n")
  txt = scrub_secrets(txt, known_keys())
  if (nchar(txt) > FACTS_MAX_CHARS) paste0(substr(txt, 1, FACTS_MAX_CHARS), "\n[FACTS cut here: the rest is on the page.]") else txt
}

# ---- the tab ---------------------------------------------------------------------------------------

mod_questions_ui <- function(id) {
  ns <- NS(id)
  tool_tab(APP_TOOL,
    tags$p(class = "qr-lead", "The chat interviews you and fills the brief; paste the questions to review in their box here. ",
           "The tool shows every value in its summary in the chat: Run waits for your Approve there, ",
           "and Run is yours."),
    uiOutput(ns("cards")),
    uiOutput(ns("run_ui")),
    uiOutput(ns("ev_card")),
    uiOutput(ns("wr_card")))
}

# A field's own input in place of field_ui()'s, with a button whose id is the module's, so the
#   tool decides what pressing it does (a set, or a clear when nothing is ticked).
ticks <- function(ns, id, label, choices, selected, help = NULL)
  tagList(checkboxGroupInput(ns(paste0("tick_", id)), label, choices = choices, selected = selected, inline = TRUE),
          if (!is.null(help)) tags$p(class = "text-muted small mt-n2", help),
          actionButton(ns(paste0("use_ticks_", id)), "Use these", class = "btn-sm"))

help_line <- function(...) tags$p(class = "text-muted small mt-n2", ...)

# The tab's server. make_team makes what a run makes its roles' chats with; a test hands in a
#   scripted one.
mod_questions_server <- function(id, state, make_team = function() make_chat_live(APP_ROLES)) {
  moduleServer(id, function(input, output, session) {
    ns = session$ns
    fns = NS("fields")
    problem <- reactiveVal(NULL)
    # What a run tells progress(): the step is named on the page, the bar moving one step of `of`.
    step_teller <- function(of) {
      done = new.env()
      done$n = 0L
      function(text) {
        setProgress(value = min(0.9, done$n / of), message = text, detail = "This can take a few minutes.")
        done$n = done$n + 1L
      }
    }
    session$onSessionEnded(function() llm_clear_counters(session$token))

    # Before the chat's summary observer, so one change brings one summary, with the new request.
    observe(assemble_message_field(state), priority = 10)
    # After a start over the same brief, typed again, is assembled again (state$restarts is NULL
    #   until the first one).
    observeEvent(state$restarts, state$message_key <- NULL)

    # The ticks: a set, or, when nothing is ticked, the field emptied (none chosen means none).
    purrr::walk(c("modes", "kinds"), function(id)
      observeEvent(input[[paste0("use_ticks_", id)]], {
        v = input[[paste0("tick_", id)]]
        if (!length(v)) return(field_clear(state, APP_FIELDS, id, "nothing ticked"))
        p = field_set(state, APP_FIELDS, id, v, by = "analyst")
        if (length(p)) showNotification(paste(p, collapse = " "), type = "warning")
      }))

    output$cards <- renderUI(safe_ui({
      f = function(id) field_by_id(APP_FIELDS, id)
      val = function(id) field_slot(state, id)$value
      applies = function(id) field_applies(f(id), state)
      ui = function(id, ...) if (applies(id)) field_ui(fns, f(id), state, ...)
      control = function(input, label) tagList(input, actionButton(fns(paste0("use_", label)), "Use this value", class = "btn-sm"))
      job = val("job")
      q = val("questionnaire")
      found = if (!is.null(q)) tryCatch(length(split_questions(q)), error = function(e) NULL)
      tagList(
        # The questionnaire is the analyst's own material: its box stays on the tab (own_box).
        if (applies("questionnaire"))
          app_card(APP_CARDS[["questionnaire"]], "The questions to review, pasted here.",
                   tagList(
                     ui("questionnaire", control = control(textAreaInput(fns("in_questionnaire"), f("questionnaire")$label, value = q %||% "",
                                                                         rows = 12, width = "100%", resize = "vertical"), "questionnaire")),
                     help_line("Leave a blank line between questions, or start each with its label (Q1., 1., 1), A1). ",
                               "Do not paste anything you may not share with the AI service this office uses."),
                     if (!is.null(found)) advice_box(paste0("Found ", found, if (found == 1L) " question." else " questions."),
                                                     " If that is wrong, put a blank line between questions and use them again.")),
                   card_state("questionnaire", APP_FIELDS, state)),
        # Every other field is the interview's, and behind the one "Fill in by hand" link.
        hand_route(fns, state, has_key = isTRUE(state$key_ok), cards = tagList(
          app_card(APP_CARDS[["job"]], "Evaluate questions you have, or write new ones.",
                   ui("job", control = control(radioButtons(fns("in_job"), NULL, inline = TRUE, selected = job %||% character(0),
                                                            choices = rlang::set_names(names(JOBS), unname(JOBS))), "job")),
                   card_state("job", APP_FIELDS, state)),
          app_card(APP_CARDS[["brief"]], "What the questions are for, and who will answer them.",
                   tagList(
                     ui("research_question"), ui("population"), ui("country"), help_line("Type not known if you cannot say."),
                     ui("modes", control = ticks(ns, "modes", "Survey mode", c(rlang::set_names(names(MODE_LABELS), unname(MODE_LABELS)),
                                                                             rlang::set_names(NOT_DECIDED, NOT_DECIDED)), val("modes"))),
                     ui("kinds", control = ticks(ns, "kinds", "Kinds of question in the questionnaire", rlang::set_names(KINDS, KINDS),
                                                 val("kinds"), "None chosen means all three, as before.")),
                     ui("kind", control = control(radioButtons(fns("in_kind"), "Kind of item", inline = TRUE, selected = val("kind") %||% character(0),
                                                               choices = rlang::set_names(DRAFT_TASKS, purrr::map_chr(TASKS[DRAFT_TASKS], "label"))), "kind")),
                     ui("construct"), if (applies("construct")) help_line("In a sentence, and its domains if it has several."),
                     ui("n_items", control = control(numericInput(fns("in_n_items"), "Number of items (1 to 10)", value = val("n_items") %||% 3,
                                                                  min = 1, max = MAX_ITEMS_PER_RUN, step = 1), "n_items")),
                     ui("reference_period"), if (applies("reference_period")) help_line("For example: the past 7 days.")),
                   card_state("brief", APP_FIELDS, state)),
          app_card(APP_CARDS[["message"]], "The tool writes it from the brief; you may edit it here, and Approve confirms it.",
                   ui("message", control = tagList(
                     textAreaInput(fns("in_message"), "The full request (you can edit it)", value = val("message") %||% "",
                                   rows = 10, width = "100%", resize = "vertical"),
                     actionButton(fns("use_message"), "Propose this text", class = "btn-sm"))),
                   card_state("message", APP_FIELDS, state)))))
    }))

    output$run_ui <- renderUI({
      # Run needs the analyst's Approve, still holding: any later change to a value ends it.
      ready = approval_holds(state, APP_FIELDS, "all") && !is.null(field_value(state, "message"))
      tagList(
        tags$p(class = "qr-run",
               tagAppendAttributes(actionButton(ns("run"), "Run", class = "btn-primary"), disabled = if (!ready) NA),
               tags$span(class = "small text-muted ms-2",
                         if (ready) "Sends the full request, as you approved it."
                         else "Waits for your Approve, under the summary in the chat.")),
        if (!is.null(problem())) warn_box(problem()),
        if (!is.null(state$ev) || !is.null(state$wr))
          tags$p(downloadButton(ns("report"), "Download the report", class = "btn-sm btn-outline-secondary"),
                 tags$span(class = "small text-muted ms-2",
                           "One file: every result on this page, the brief and text it was run from, its calls, and the decision log.")))
    })

    observeEvent(input$run, {
      problem(NULL)
      if (!approval_holds(state, APP_FIELDS, "all")) return(problem(RUN_WAITS))
      msg = field_value(state, "message")
      if (is.null(msg)) return(problem(RUN_WAITS))
      msg = gsub("\r\n?", "\n", msg)
      if (!nzchar(trimws(msg))) return(problem("The box is empty: there is nothing to send."))
      job = field_value(state, "job")
      f = tryCatch(fields_form(state), error = function(e) { problem(plain_message(e)); NULL })
      if (is.null(f)) return()
      prompt = list(assembled = assemble_message(f), sent = msg)
      out = tryCatch(
        if (identical(job, "evaluate")) withProgress(message = "Reviewing the questionnaire", value = 0, {
          groups = ceiling(length(review_plan(f$questionnaire)) / REVIEW_AT_ONCE)
          list(review = run_review(f, make_team(), message = msg, progress = step_teller(groups + 3)))
          # With a revision Write has four steps, else two.
        }) else withProgress(message = "Writing the items", value = 0,
                             run_write(f, make_team(), message = msg, progress = step_teller(4))),
        error = function(e) { problem(paste0("The run stopped: ", plain_message(e))); NULL })
      if (is.null(out)) return()
      if (identical(job, "evaluate")) state$ev <- list(form = f, prompt = prompt, review = out$review, time = Sys.time()) else {
        state$wr <- c(list(form = f, prompt = prompt), out, list(time = Sys.time()))
        state$wr_items <- if (identical(out$draft$status, "ok")) draft_items(final_reply(out)) else list()
        state$wr_edits <- list()
      }
    })

    observeEvent(input$rerun, {
      ev = state$ev
      req(ev$review, ev$form)
      out = tryCatch(withProgress(message = "Running the part again", value = 0,
                                  rerun_review_part(ev$form, make_team(), ev$review, as.integer(input$rerun),
                                                    message = ev$prompt$sent, progress = step_teller(4))),
                     error = function(e) { problem(paste0("The part could not be run again: ", plain_message(e))); NULL })
      if (is.null(out)) return()
      ev$review = out
      state$ev <- ev
    })

    observe({
      req(length(state$wr_items) > 0L)
      state$wr_edits <- edits_from_inputs(state$wr_items, function(id) input[[id]])
    })
    observeEvent(input$remove, state$wr_items <- item_remove(state$wr_items, input$remove))

    # ---- the review ----
    output$ev_card <- renderUI({
      ev = state$ev
      req(ev)
      stale = run_stale(state, "evaluate")
      app_card("The review", paste("Run from:", paste(run_from(ev), collapse = "; ")),
               tagList(uiOutput(ns("results")), uiOutput(ns("bottom"))), if (stale) "stale" else "open")
    })

    output$results <- renderUI(safe_ui({
      rv = state$ev$review
      req(rv)
      results_shown(state)
      if (identical(rv$status, "failed") && !length(rv$batches)) return(warn_box(rv$error))
      state$key_ok
      HTML(scrub_secrets(as.character(review_page(rv, ns)), known_keys()))
    }))

    ev_blocks <- reactive(review_blocks(shape_review(state$ev$review), details = isTRUE(input$details),
                                        verdict = state$ev$review$verdict))

    output$bottom <- renderUI(safe_ui({
      req(state$ev$review)
      state$key_ok
      files = names(reflexes_in_force(state$ev$form, "items"))
      tagList(copy_and_log(ev_blocks(), ns, "ev", known_keys(),
                           checkboxInput(ns("details"), "Include details", value = isTRUE(isolate(input$details)))),
              produced_panel(files, state$ev$review$calls))
    }))

    # ---- the written items ----
    output$wr_card <- renderUI({
      wr = state$wr
      req(wr)
      stale = run_stale(state, "write")
      app_card("The items", paste("Run from:", paste(run_from(wr), collapse = "; ")),
               tagList(uiOutput(ns("results_wr")), uiOutput(ns("items_ui")), uiOutput(ns("bottom_wr"))),
               if (stale) "stale" else "open")
    })

    output$results_wr <- renderUI(safe_ui({
      d = state$wr$draft
      req(d)
      results_shown(state)
      if (!identical(d$status, "ok")) return(warn_box(tags$strong("The draft did not come back. "), d$error))
      line = verdict_line(state$wr$verdict)
      tagList(tags$p(tags$em(write_notice(state$wr))),
              if (identical(state$wr$refine$status, "ok")) tags$p(line) else warn_box(line))
    }))

    # Drawn on their own, so a removal redraws them and nothing else; what the analyst typed is put
    #   back from state$wr_edits, which they do not read.
    output$items_ui <- renderUI(safe_ui({
      w = state$wr
      req(identical(w$draft$status, "ok"))
      needs = final_reply(w)$needs_from_analyst %||% list()
      checks = if (identical(w$refine$status, "ok")) unique(unname(check_label(w$refine$checks %||% character(0))))
      objections = objections_of(w$verdict)
      tagList(
        purrr::imap(state$wr_items, function(it, i)
          item_card(it, i, ns, isolate(state$wr_edits)[[it$uid]], checks, objections[[it$uid]])),
        if (length(needs)) tagList(tags$h5("Before you field these"), tags$ul(purrr::map(needs, function(x) tags$li(option_text(x))))),
        written_panel(w))
    }))

    wr_blocks <- reactive(written_blocks(state, state$wr))

    output$bottom_wr <- renderUI(safe_ui({
      req(identical(state$wr$draft$status, "ok"))
      state$key_ok
      copy_and_log(wr_blocks(), ns, "wr", known_keys())
    }))

    # ---- the report, the one download ----
    output$report <- downloadHandler(
      filename = function() paste0("questionr-report-", format(Sys.time(), "%Y%m%d-%H%M"), ".html"),
      # The download runs outside the session's reactive domain, so the key is looked up by its token.
      content = function(file) questionr_report(file, state, secrets = known_keys(session$token)))
  })
}


# ---- the report -------------------------------------------------------------------------------------

# A table on paper, from a list of named lists of one row each.
paper_table <- function(rows) {
  if (!length(rows)) return(tags$p("None."))
  cell = "border-bottom:1px solid #ddd; padding:3px 6px; vertical-align:top;"
  tags$table(style = "border-collapse:collapse; font-size:13px; width:100%;",
             tags$thead(tags$tr(purrr::map(names(rows[[1]]), function(h)
               tags$th(style = "text-align:left; border-bottom:1px solid #999; padding:3px 6px;", h)))),
             tags$tbody(purrr::map(rows, function(r) tags$tr(purrr::map(r, function(v) tags$td(style = cell, v))))))
}

num_text <- function(x) if (is.null(x) || !length(x) || is.na(x)) "" else format(round(as.numeric(x)), big.mark = ",")

# Every call of a run: what it was, the model, the prompt's hash, how it ended, attempts, tokens and
#   seconds, and why an earlier attempt was refused.
calls_table <- function(calls, m = APP_MODEL)
  paper_table(purrr::map(calls, function(x) list(
    Call = x$label, Model = x$model %||% m$id, `Prompt hash` = x$hash %||% "", Status = x$status %||% "",
    Attempts = num_text(x$attempts), `Tokens in` = num_text(x$tokens$input), `Tokens out` = num_text(x$tokens$output),
    Seconds = num_text(x$seconds),
    Notes = paste(c(if (!is.null(x$error) && !is.na(x$error)) x$error, unlist(x$refused)), collapse = " | "))))

# The review on paper: the bottom line, then every question in pasted order with its chip; a question
#   with flags shows them, with the question as pasted (the quoted words marked), and one to fix its
#   summary and suggested wording; then the points on the questionnaire as a whole. Fuller than the
#   Word copy, which holds only the questions to fix.
report_review_blocks <- function(sh, verdict = NULL)
  c(list(blk_h("Bottom line", 2L)), purrr::map(bottom_line(sh), blk_p), verdict_blocks(sh, verdict),
    unlist(purrr::map(sh$questions, function(q)
      c(list(blk_h(paste0(question_header(q), ": ", question_chip(q)), 3L)),
        if (question_chip(q) == "Fix") fix_blocks(q) else if (nzchar(q$summary %||% "")) list(blk_p(q$summary)),
        if (length(q$flags)) c(list(blk_p(q$text, marks = purrr::map_chr(q$flags, "quote"))), flag_blocks(q)))),
      recursive = FALSE),
    if (length(sh$instrument))
      c(list(blk_h("The questionnaire as a whole", 3L)),
        list(blk_list(purrr::map_chr(sh$instrument, function(fl)
          paste0(fl$label, " (", fl$level, "; ", paste(unlist(fl$questions), collapse = ", "), "): ", fl$why))))))

# The written items as the analyst has them, as blocks, for Copy for Word and the report.
written_blocks <- function(state, run)
  draft_blocks(final_items(state$wr_items, state$wr_edits), final_reply(run)$needs_from_analyst %||% list(),
               write_notice(run), verdict_line(run$verdict), objections_of(run$verdict))

# The sections of one result: what it was run from, the full request, the result, the calls.
run_sections <- function(state, job) {
  run = run_of(state, job)
  name = JOBS[[job]]
  stale = run_stale(state, job)
  edited = !identical(run$prompt$assembled, run$prompt$sent)
  review_job = identical(job, "evaluate")
  calls = if (review_job) run$review$calls else run$calls
  files = unique(unlist(purrr::map(if (review_job) "items" else c("draft", "refine"), function(step)
    names(reflexes_in_force(run$form, step)))))
  models = unique(unlist(purrr::map(calls, "model")))
  used = utils::modifyList(APP_MODEL, list(id = paste(models %||% APP_MODEL$id, collapse = ", ")))
  result = if (identical(job, "evaluate")) {
    if (identical(run$review$status, "failed") && !length(run$review$batches)) tags$p(run$review$error)
    else doc_html(report_review_blocks(shape_review(run$review), run$review$verdict))
  } else if (!identical(run$draft$status, "ok")) tags$p("The draft did not come back: ", run$draft$error)
  else doc_html(written_blocks(state, run))
  list(
    list(title = paste0(name, ": what it was run from"),
         body = tagList(
           if (stale) tags$p(tags$strong("Stale: "), "a field this result was run from has changed since. It is the result of the brief below."),
           tags$ul(purrr::map(c(paste("Run:", format(run$time %||% Sys.time(), "%Y-%m-%d %H:%M")), run_from(run)), tags$li)))),
    list(title = paste0(name, ": the full request"),
         body = tagList(tags$p(if (edited) "As sent, edited by the analyst from the text the tool assembled."
                               else "As sent: the text the tool assembled, approved by the analyst."),
                        tags$pre(style = "white-space: pre-wrap; font-size: 13px; background:#f6f6f6; padding:8px;", run$prompt$sent))),
    list(title = paste0(name, ": the result"), body = result),
    list(title = paste0(name, ": the calls"),
         body = tagList(tags$ul(purrr::map(produced_lines(files, calls, used, time = run$time %||% Sys.time()), tags$li)),
                        calls_table(calls))))
}

# The report: every result on the page, each with the brief and the text it was run from, whether it
#   is stale, its calls; then the decision log and the limits. Any key is taken out of the file.
questionr_report <- function(file, state, secrets = character(0)) {
  jobs = purrr::keep(names(JOBS), function(j) !is.null(run_of(state, j)))
  sections = if (!length(jobs)) list(list(title = "No result", body = tags$p("Nothing has been run yet.")))
             else unlist(purrr::map(jobs, function(j) run_sections(state, j)), recursive = FALSE)
  report_html(file, paste("QuestionR report,", format(Sys.time(), "%Y-%m-%d %H:%M")),
              sections, state$log, method_limits())
  txt = readLines(file, encoding = "UTF-8", warn = FALSE)
  writeLines(scrub_secrets(txt, secrets), file, useBytes = TRUE)
  invisible(file)
}


# ---- Methodology ---------------------------------------------------------------------------------

# www/methodology.md, by its "## " sections: name -> markdown. The page is built from them.
method_sections <- function(path = METHODOLOGY_FILE) {
  lines = readLines(path, encoding = "UTF-8", warn = FALSE)
  head = cumsum(grepl("^## ", lines))
  parts = split(lines, head)
  parts = purrr::keep(parts, function(s) grepl("^## ", s[1]))
  rlang::set_names(purrr::map(parts, function(s) trimws(paste(s[-1], collapse = "\n"))),
                   purrr::map_chr(parts, function(s) trimws(sub("^## ", "", s[1]))))
}

# The test summary written by tests/gold_test.R, or a stand-in.
gold_summary <- function() {
  if (!file.exists(GOLD_SUMMARY_FILE)) return("The test has not been run on this installation yet.")
  paste(readLines(GOLD_SUMMARY_FILE, encoding = "UTF-8", warn = FALSE), collapse = "\n")
}

# The limits: the section "Limits" of www/methodology.md. On Methodology, and for the report.
method_limits <- function(s = method_sections()) md_html(s[["Limits"]])

# The sections below the three cards, in their order; the reflexes and the sources are drawn from
#   their files where the section says {{reflexes}} and {{sources}}.
METHOD_MORE <- c("From construct to question", "The response process", "Response options and scales",
                 "Sensitive questions", "An example",
                 "How the AI reviewer is kept in check", "Limits", "The AI reflexes", "Sources")

method_page <- function()
  safe_ui({
    s = method_sections()
    sources = read_sources()
    # What follows a placeholder in a section; nothing when the placeholder ends it.
    after = function(a) if (length(a) > 1L) a[2] else ""
    body = function(name) {
      txt = s[[name]]
      if (grepl("{{reflexes}}", txt, fixed = TRUE)) {
        a = strsplit(txt, "{{reflexes}}", fixed = TRUE)[[1]]
        return(tagList(md_html(a[1]), reflexes_ui(), md_html(after(a))))
      }
      if (grepl("{{sources}}", txt, fixed = TRUE)) {
        a = strsplit(txt, "{{sources}}", fixed = TRUE)[[1]]
        return(tagList(md_html(a[1]), sources_ui(sources), md_html(after(a))))
      }
      md_html(txt)
    }
    method_ui(
      what = md_html(s[["What this tool is"]]),
      addresses = md_html(s[["The sources of error it addresses"]]),
      tested = md_html(sub("{{gold_summary}}", gold_summary(), s[["How it was tested"]], fixed = TRUE)),
      more = tags$div(class = "qr-method-more",
                      purrr::map(METHOD_MORE, function(name) tagList(tags$h2(name), if (name == "Limits") method_limits(s) else body(name)))))
  })
