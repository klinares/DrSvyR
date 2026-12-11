# ui.R: the app's pages. What the tabs share (boxes, the office logo, the source card), the session
#   key and call count, and the five tabs: Start here, Ask, Formulas, Report reader, Methodology. Function
#   definitions and constants only.

APP_TABS <- c("Start here", "Ask", "Formulas", "Report reader", "Methodology")

APP_CSS <- paste(
  ".survai-code { background: var(--bs-tertiary-bg); padding: 8px 10px; border-radius: 4px; font-size: 88%; overflow-x: auto; }",
  ".card-body pre { overflow-x: auto; max-width: 100%; }",
  ".tok-com { color: #6a737d; font-style: italic; } .tok-str { color: #22863a; } .tok-fn { color: #005cc5; }",
  ".tok-kw { color: #d73a49; font-weight: 600; } .survai-formula { margin: 0.6em 0; overflow-x: auto; }",
  ".survai-sources li { margin-bottom: 2px; }",
  ".survai-flags { font-size: 90%; color: var(--bs-warning-text-emphasis, #8a6d3b); }",
  ".survai-uncited { text-decoration: underline dotted; text-decoration-color: var(--bs-secondary-color); text-underline-offset: 3px; }")

APP_JS <- paste(
  "function survaiCopy(b) { var c = b.parentElement.querySelector('code'); if (!c) return;",
  "  navigator.clipboard.writeText(c.innerText).then(function() { b.textContent = 'Copied'; });",
  "  setTimeout(function() { b.textContent = 'Copy'; }, 1500); }")

advice_box <- function(...)
  tags$div(style = paste("background: var(--bs-tertiary-bg); border-left: 3px solid var(--bs-primary);",
                         "color: var(--bs-body-color); padding: 8px 12px; margin: 12px 0;"), ...)

warn_box <- function(...)
  tags$div(style = paste("background: var(--bs-warning-bg-subtle, #fdf6ec); border-left: 3px solid var(--bs-warning, #d9a441);",
                         "padding: 8px 12px; margin: 12px 0; font-size: 90%;"), ...)

# The banner and the office logo are in R/ui_shell.R.

# ---- the public profile -------------------------------------------------------------------------------------
# The label above every page, the line under every answer, and the styles: no banner or logo, and a
#   page that fits a 440px panel (the chat panel on klinares.github.io, in an iframe).
PUBLIC_LABEL <- paste("AI assistant. It answers in Kevin Linares's voice, but Kevin is not typing:",
                      "an AI model writes each answer from his survey methodology coursework. It can be wrong;",
                      "check anything that matters.")
PUBLIC_ANSWER_LINE <- "Written by an AI model in Kevin's voice, from his coursework. It can be wrong."
public_label <- function() tags$div(class = "survai-ai-label", role = "note", tags$strong("AI "), PUBLIC_LABEL)

PUBLIC_CSS <- paste(
  ".app-banner, .app-logo, .app-logo-empty { display: none !important; }",
  ".survai-ai-label { background: #1d3a4a; color: #e6eef3; border-bottom: 2px solid #fac863; font-size: 12.5px;",
  "  line-height: 1.35; padding: 6px 12px; }",
  ".survai-ai-label strong { background: #fac863; color: #0f1c23; border-radius: 3px; padding: 0 5px; margin-right: 4px; font-size: 11px; }",
  ".survai-chat { height: calc(100vh - 150px); min-height: 380px; max-width: 900px; display: flex; flex-direction: column; }",
  ".survai-chat > shiny-chat-container { flex: 1 1 auto; min-height: 0; }",
  ".survai-chat-tools { padding: 4px 2px 0; }",
  "@media (max-width: 575.98px) {",
  "  .navbar { padding: 4px 10px !important; }",
  "  body.bslib-page-navbar > .container-fluid > .tab-content, .bslib-page-navbar .tab-content { padding: 10px 10px !important; }",
  "  .modal-dialog { margin: 6px; }",
  "  .survai-formula, .card-body pre, .survai-code { font-size: 85%; }",
  "  .shiny-input-container:not(.shiny-input-container-inline) { width: 100% !important; max-width: 100%; }",
  "}")

# What a question says when there is no key: the visitor's to paste, or (public) the server's missing.
no_key_note <- function()
  if (isTRUE(SERVER_KEY)) "The assistant is not available right now: the server has no key. Please try again later." else
    "Paste your API key on Start here first."

# ---- Start here ---------------------------------------------------------------------------------------------

# The page text is www/start_here.md, edited without touching code; read for each session. A line
#   holding only a marker below is replaced by that figure from www/. The figures are PNGs; each has its alt text in FIGURE_ALT.
START_MD <- "www/start_here.md"
START_FIGURES <- c("[TSE figure]" = "fw_tse.png", "[What it does figure]" = "what_it_does.png")
FIGURE_ALT <- c(fw_tse.png = "Total Survey Error (TSE) framework", what_it_does.png = "What you can do with this tool")

read_md <- function(file) paste(readLines(file, warn = FALSE, encoding = "UTF-8"), collapse = "
")
md_page <- function(text) HTML(str_replace_all(render_md(text), "<table>", "<table class='table table-sm'>"))

figure_alt <- function(file) if (file %in% names(FIGURE_ALT)) FIGURE_ALT[[file]] else ""

figure_tag <- function(file)
  as.character(tags$img(src = file, alt = figure_alt(file), style = "width: 100%; max-width: 900px; display: block; margin: 1em 0;"))

with_figures <- function(text, figures = START_FIGURES)
  reduce2(names(figures), unname(figures), function(txt, marker, file)
    str_replace_all(txt, paste0("(?m)^[ \\t]*", str_replace_all(marker, "([\\[\\]])", "\\\\\\1"), "[ \\t]*$"), figure_tag(file)),
    .init = text)

start_ui <- function(id) {
  ns = NS(id)
  tagList(
    uiOutput(ns("text")),
    tags$hr(),
    if (isTRUE(SERVER_KEY)) advice_box(tags$p(tags$strong("About this assistant")), tags$p(PUBLIC_LABEL),
                                       tags$p("You do not need a key. Questions are limited per visit and per day to keep the cost modest."))
    else mod_key_ui(ns("key")),
    tags$p(textOutput(ns("calls"), inline = TRUE)))
}

start_server <- function(id, state) {
  moduleServer(id, function(input, output, session) {
    if (!isTRUE(SERVER_KEY)) mod_key_server("key", state)
    output$text = renderUI(md_page(with_figures(read_md(START_MD))))
    output$calls = renderText({
      state$calls
      paste0("Each question uses ", calls_per_question(), " model calls (",
             if (isTRUE(RERANK)) "a plan, a ranking of what was found and an answer" else "a plan and an answer", "). ",
             sprintf("This session has used %d calls in the last %s hours.", calls_in_window(session$token), CALLS_WINDOW_HOURS),
             if (!is.na(CALLS_PER_WINDOW)) sprintf(" The limit of %d is %s.", CALLS_PER_WINDOW,
                                                    if (isTRUE(SERVER_KEY)) "per visit" else "per person, so your other sessions count too"))
    })
  })
}

# ---- Methodology ------------------------------------------------------------------------------------------------

# The page text is www/methodology.md; {{LIBRARY_TABLE}} in it becomes the counts table below.
METHODOLOGY_MD <- "www/methodology.md"

# The library's sources in plain words, in the order shown; a source not listed shows its own name.
SOURCE_LABELS <- c(jpsm = "Graduate coursework in survey methodology", practools = "Textbook on sample design and weighting",
                   tidysurvey = "Open books on survey analysis and sampling", sampling = "Open books on survey analysis and sampling",
                   training = "Training material", added = "Papers and documents added later")

library_table <- function(con) library_counts(con) |>
  mutate(` ` = coalesce(unname(SOURCE_LABELS[source]), source)) |>
  group_by(` `) |> summarise(across(c(Documents, Passages, Formulas, `Code examples`), sum)) |>
  arrange(match(` `, unique(SOURCE_LABELS)))

# A data frame as a markdown table, numbers with thousands separators.
md_table_of <- function(d) {
  cells = map(d, function(x) if (is.numeric(x)) format(x, big.mark = ",", trim = TRUE) else as.character(x))
  rows = pmap_chr(cells, function(...) paste0("| ", paste(c(...), collapse = " | "), " |"))
  paste(c(paste0("| ", paste(names(d), collapse = " | "), " |"), paste0("|", strrep("---|", ncol(d))), rows), collapse = "
")
}

# Under the public profile the library has no textbook (it is on the private side): the page's text
#   says so. Each name is replaced by its value.
PUBLIC_METHOD_EDITS <- c("a textbook on\nsample design and weighting, and open books" = "and open books")

methodology_ui <- function(id) uiOutput(NS(id, "text"))

methodology_server <- function(id, con) {
  moduleServer(id, function(input, output, session) {
    text = str_replace(read_md(METHODOLOGY_MD), fixed("{{LIBRARY_TABLE}}"), md_table_of(library_table(con)))
    if (isTRUE(PUBLIC)) text = reduce2(names(PUBLIC_METHOD_EDITS), unname(PUBLIC_METHOD_EDITS),
                                       function(t, a, b) str_replace_all(t, fixed(a), b), .init = text)
    output$text = renderUI(md_page(text))
  })
}

# ---- the source card ------------------------------------------------------------------------------------------

# Where a markdown file opens: APP_SOURCE_URL followed by its path under SurvAI_Expert/; NULL for a
#   file kept out of the repository (its name starts with NOT_IN_REPO_PREFIX).
source_url <- function(markdown) {
  if (str_starts(basename(markdown), fixed(NOT_IN_REPO_PREFIX))) return(NULL)
  paste0(APP_SOURCE_URL, paste(map_chr(str_split_1(markdown, "/"), function(s) utils::URLencode(s, reserved = TRUE)), collapse = "/"))
}

# What a source window shows: c is a row of an answer's cited sources.
card_head <- function(c) paste(discard(c(c$title, c$pages), function(x) !nzchar(x %||% "")), collapse = ", ")
card_content <- function(c)
  tagList(if (nzchar(c$heading)) tags$p(tags$strong(c$heading)), tags$p(tags$em(c$description)),
          HTML(render_md(c$text)), tags$hr(),
          tags$p(class = "small", "Text file: ", tags$code(c$markdown), " ",
                 if (is.null(source_url(c$markdown))) tags$em("Text file not in the repository")
                 else tags$a("Open the file", href = source_url(c$markdown), target = "_blank", rel = "noopener")))

# A passage in a window over the page, with a button that fills the screen with it.
MAXIMIZE_JS <- paste("var d = this.closest('.modal-dialog'); d.classList.toggle('modal-fullscreen');",
                     "this.textContent = d.classList.contains('modal-fullscreen') ? 'Restore' : 'Maximize';")
source_modal <- function(c, number = NULL)
  modalDialog(card_content(c), title = paste0(if (!is.null(number)) paste0(number, ". "), card_head(c)),
              size = "l", easyClose = TRUE,
              footer = tagList(tags$button(type = "button", class = "btn btn-outline-secondary", onclick = MAXIMIZE_JS, "Maximize"),
                               modalButton("Close")))


# ==== the session key and call count ====
# The key and the call count of each Shiny session. The key is pasted on Start here and held here
#   for the session only: never on disk, in a log, or in the environment. Calls are counted over the
#   last CALLS_WINDOW_HOURS (app.R).

.sessions <- new.env(parent = emptyenv())
.sessions$keys <- list()
.sessions$calls <- list()

session_token <- function(session = shiny::getDefaultReactiveDomain()) if (is.null(session)) "console" else session$token

# Under the public profile (SERVER_KEY) every session uses the server's key, from the environment
#   variable the profile names; it stays on the server and is never put in the page.
session_key <- function(token = session_token()) {
  k = if (isTRUE(SERVER_KEY)) profile_key(MODEL_PROFILE) else .sessions$keys[[token]]
  if (is.null(k) || !nzchar(k)) NULL else k
}
set_session_key <- function(key, token = session_token()) .sessions$keys[[token]] <- key
forget_session <- function(token) { .sessions$keys[[token]] <- NULL; .sessions$calls[[token]] <- NULL }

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

# NULL when n more calls are allowed, else the message to show.
call_limit_note <- function(n, token = session_token(), limit = CALLS_PER_WINDOW, per_day = CALLS_PER_DAY) {
  if (!is.na(per_day) && calls_today() + n > per_day)
    return("The assistant has answered as many questions as it can today. Please come back tomorrow.")
  if (is.na(limit) || calls_in_window(token) + n <= limit) return(NULL)
  if (isTRUE(SERVER_KEY))
    return(sprintf("You have asked as many questions as one visit allows (%d model calls in %s hours). Please come back later.",
                   limit, CALLS_WINDOW_HOURS))
  sprintf("This session has used %d calls in the last %s hours, and the limit is %d per person. Wait a while and try again.",
          calls_in_window(token), CALLS_WINDOW_HOURS, limit)
}

KEY_INSTRUCTIONS <- c(
  "Ask the person who manages the AI service for your office for a key.",
  "Use a key issued to you, not one shared by a team, so that use can be traced to the person who made it.",
  "If a request is refused for quota or cost, stop and ask the person who issued the key.")

mod_key_ui <- function(id) {
  ns = NS(id)
  tagList(
    tags$h4("Your API key"), uiOutput(ns("status")),
    passwordInput(ns("key"), NULL, width = "100%", placeholder = "Paste your key here"),
    actionButton(ns("save"), "Use this key", class = "btn-primary"), actionButton(ns("clear"), "Forget it"),
    advice_box(tags$p(tags$strong("Where to get one")), map(KEY_INSTRUCTIONS, tags$p),
               tags$p(tags$em("The key is kept for this session only. It is not saved anywhere, and closing the tab discards it."))))
}

mod_key_server <- function(id, state) {
  moduleServer(id, function(input, output, session) {
    token = session$token
    changed = function(note) {
      updateTextInput(session, "key", value = "")
      state$key_version = state$key_version + 1L
      showNotification(note, type = "message")
    }
    observeEvent(input$save, {
      k = trimws(input$key %||% "")
      if (!nzchar(k)) return(showNotification("Nothing pasted.", type = "warning"))
      set_session_key(k, token)
      changed("Key accepted for this session.")
    })
    observeEvent(input$clear, { .sessions$keys[[token]] <- NULL; changed("Key forgotten.") })
    session$onSessionEnded(function() forget_session(token))
    output$status = renderUI({
      state$key_version
      if (!is.null(session_key(token))) tags$p(class = "text-success", "A key you supplied is in use for this session.")
      else warn_box("No key has been pasted. Questions and the report reader need one; the Formulas page does not.")
    })
  })
}


# ==== Ask ====
# A question runs as ask() (plan, search, answer) under a progress bar. The answer is rendered with
#   formulas from the library and its cited sources renumbered 1, 2, 3 in the order the answer cites
#   them.

STAGE_NOTE <- c(plan = "Planning the search...", search = "Searching the library...", answer = "Writing the answer...")

MY_SURVEY_HELP <- paste(
  "Optional. Describe the survey once and every answer will take it into account. Fill in only what you know.",
  "Nothing here is uploaded as data: it is a description in your own words.")

MODE_CHOICES <- c("Let the tool decide" = "auto", "Quick answer" = "lookup", "Advise me" = "advice")
MODE_HELP <- paste("Quick answer: a fact, a formula or code from the library.",
                   "Advise me: your options, their trade-offs and a recommendation for your situation.")
MODE_LINE <- c(lookup = "Quick answer, written from the library.",
               advice = "Advice. Sentences beginning \"My assessment\" are the tool's own judgment; you decide.")

MY_DATA_HELP <- paste(
  "Tell the tool what the columns in your data file are called, and its example code will use your names,",
  "so you can copy it with fewer changes. These are only names.",
  "Weight: the column that says how many people each row stands for. Strata: the groups the sample was drawn within.",
  "Cluster: the unit that was sampled first, such as a school or an area. Population size: only if you know how many",
  "units exist in each group. Outcome: the column you want to estimate.")

ask_ui <- function(id) {
  ns = NS(id)
  field = function(name, label, eg) textInput(ns(name), label, placeholder = eg)
  wide = function(name, label, eg) textInput(ns(name), label, placeholder = eg, width = "100%")
  my_data = bslib::accordion(open = FALSE, bslib::accordion_panel(
    "My survey (optional)",
    tags$p(class = "small text-muted", MY_SURVEY_HELP),
    bslib::layout_columns(col_widths = c(6, 6),
      wide("population", "Who the survey is about", "e.g. adults living in the country"),
      wide("selection", "How people were chosen", "e.g. random sample of addresses from the postal list"),
      wide("collection", "How they answered", "e.g. web, with a phone follow-up"),
      wide("counts", "How many were selected and how many answered", "e.g. 5,000 selected, 1,400 answered"),
      wide("estimates", "What you need to estimate, and for which groups", "e.g. share employed, by region and sex"),
      wide("limits", "Limits", "e.g. fieldwork is finished; no budget for more interviews")),
    tags$p(tags$strong("Columns in my data file")),
    tags$p(class = "small text-muted", MY_DATA_HELP),
    bslib::layout_columns(col_widths = c(4, 4, 4),
      field("weight", "Weight", "e.g. finalwt"), field("strata", "Strata", "e.g. stratum"), field("cluster", "Cluster", "e.g. school_id"),
      field("fpc", "Population size", "e.g. n_schools"), field("outcomes", "Outcome", "e.g. smokes"),
      field("replicates", "Replicate weights", "e.g. repwt1 to repwt80")),
    textInput(ns("design"), "About the design", width = "100%",
              placeholder = "e.g. two-stage sample of schools then students, 40 strata")))
  tags$div(style = "max-width: 900px;",
    textAreaInput(ns("question"), "Your question, or the situation you want advice on", width = "100%", rows = 4),
    radioButtons(ns("answer_mode"), NULL, choices = MODE_CHOICES, selected = "auto", inline = TRUE),
    tags$p(class = "small text-muted", style = "margin-top: -8px;", MODE_HELP),
    my_data,
    tags$div(style = "margin: 8px 0;", bslib::input_task_button(ns("ask"), "Ask", label_busy = "Working..."),
             actionButton(ns("new_topic"), "New topic"), textOutput(ns("topic"), inline = TRUE)),
    uiOutput(ns("answer")))
}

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
  tags$details(class = "small", style = "margin-top: 1em;",
    tags$summary(sprintf("Sources (%d)", nrow(cited))),
    tags$ol(class = "survai-sources", style = "list-style: none; padding-left: 0; margin-top: 0.5em;",
      pmap(list(cited$label, cited$description, cited$title, cited$pages), function(l, d, ti, pg) {
        doc = paste(discard(c(ti, pg), function(x) !nzchar(x %||% "")), collapse = ", ")
        tags$li(HTML(open_link(open_input, l, paste0("<strong>", str_remove(l, "^S"), ".</strong> ", htmltools::htmlEscape(d)))),
                tags$span(class = "text-muted", paste0(" (", doc, ")")))
      })))

# ask() for a session: checks the key and the call limit, counts the calls and shows the stages.
#   The result, list(error =) when it failed, or NULL when it was not run (a note says why, through
#   notify(note, type): a notification, or in the chat a reply).
ask_in_session <- function(session, state, question, asker, ...,
                           notify = function(note, type) showNotification(note, type = type, duration = if (type == "error") NULL else 5)) {
  key = session_key(session$token)
  if (is.null(key)) { notify(no_key_note(), "warning"); return(NULL) }
  note = call_limit_note(calls_per_question(), session$token)
  if (!is.null(note)) { notify(note, "error"); return(NULL) }
  add_calls(calls_per_question(), session$token)
  state$calls = state$calls + 1L
  withProgress(message = STAGE_NOTE[["plan"]], value = 0, tryCatch(
    asker(question, MODEL_PROFILE, key, ..., on_stage = function(s) setProgress(c(plan = 0.1, search = 0.4, answer = 0.6)[[s]], STAGE_NOTE[[s]])),
    error = function(e) list(error = conditionMessage(e))))
}

# An answer as shown: the text, what the check flagged, the mode line and the sources.
answer_view <- function(r, open_input, mode_line = TRUE) {
  if (is.null(r)) return(NULL)
  if (!is.null(r$error)) return(warn_box(tags$strong("The question could not be answered. "), r$error))
  notes = flag_notes(r$checks)
  tagList(HTML(r$html), if (length(notes)) tags$div(class = "survai-flags", map(notes, tags$div)),
          if (mode_line) tags$div(class = "small text-muted", style = "margin-top: 0.75em;", MODE_LINE[[r$mode %||% "lookup"]]),
          tags$p(class = "small text-muted", sprintf("Planned in %.0f s, searched in %.1f s, answered in %.0f s.", r$sec[["plan"]], r$sec[["search"]], r$sec[["answer"]])),
          if (SHOW_SOURCES && nrow(r$cited)) source_lines(r$cited, open_input),
          if (isTRUE(PUBLIC)) tags$p(class = "small text-muted survai-answer-line", PUBLIC_ANSWER_LINE))
}

# A cited source (S1, ...) of an answer opens in a window.
open_source <- function(r, label) {
  s = r$cited
  if (is.null(s) || !label %in% s$label) return()
  showModal(source_modal(as.list(s[s$label == label, ][1, ]), str_remove(label, "^S")))
}

ask_server <- function(id, state, con, asker = ask) {
  moduleServer(id, function(input, output, session) {
    ns = session$ns
    context = reactiveVal(NULL)
    result = reactiveVal(NULL)
    observe(state$my_data <- map(set_names(names(DATA_FIELDS)), function(f) input[[f]] %||% ""))
    observeEvent(input$ask, {
      q = str_squish(input$question %||% "")
      if (!nzchar(q)) return(showNotification("Type a question first.", type = "warning"))
      r = ask_in_session(session, state, q, asker, con = con, context = context(), open_input = ns("open"),
                         my_data = map(set_names(names(DATA_FIELDS)), function(f) input[[f]] %||% ""),
                         mode = if (isTRUE(input$answer_mode %in% MODES)) input$answer_mode)
      if (is.null(r)) return()
      result(r)
      if (is.null(r$error)) context(add_turn(context(), r$question, r$answer))
    })
    observeEvent(input$new_topic, { context(NULL); result(NULL); updateTextAreaInput(session, "question", value = "") })
    output$topic = renderText(if (is.null(context())) "" else "Follow-up: the last questions and answers are kept.")
    output$answer = renderUI(answer_view(result(), ns("open")))
    observeEvent(input$open, open_source(result(), input$open))
  })
}


# ==== Ask as a chat (the public profile) ====
# The same ask() as the Ask tab, in a shinychat conversation: each message is a question (the plan
#   decides between a quick answer and advice), the last three exchanges are kept for follow-ups, and
#   each reply is the checked, rendered answer with its formulas, sent as HTML so it is not read as
#   markdown again. Every message gets a reply, a refusal included, so the input never stays locked.

CHAT_GREETING <- paste0(
  "**Hi, I'm Kevin's AI assistant.** Ask me about survey methodology: sampling, weighting, variance estimation, ",
  "nonresponse, questionnaire design, or survey analysis in R. I answer in Kevin's voice from his graduate ",
  "coursework, but I am an AI model, not Kevin, and I can be wrong.")

ask_chat_ui <- function(id) {
  ns = NS(id)
  tags$div(class = "survai-chat",
    shinychat::chat_ui(ns("chat"), greeting = CHAT_GREETING, placeholder = "Ask a survey methodology question...",
                       width = "100%", height = "100%", fill = TRUE, footer = PUBLIC_ANSWER_LINE),
    tags$div(class = "survai-chat-tools small text-muted",
             actionLink(ns("new_topic"), "New topic"), textOutput(ns("topic"), inline = TRUE)))
}

# A reply: the answer as the Ask tab shows it, without the timing line. The AI line is the chat's
#   footer, always in view under the input, and the AI label stands above the page.
chat_answer <- function(r) {
  if (!is.null(r$error)) return(tagList(tags$p(tags$strong("I could not answer that. ")), tags$p(r$error)))
  notes = flag_notes(r$checks)
  tagList(HTML(r$html), if (length(notes)) tags$div(class = "survai-flags", map(notes, tags$div)))
}

ask_chat_server <- function(id, state, con, asker = ask) {
  moduleServer(id, function(input, output, session) {
    context = reactiveVal(NULL)
    reply = function(x) shinychat::chat_append("chat", x)
    observeEvent(input$chat_user_input, {
      q = str_squish(input$chat_user_input %||% "")
      if (!nzchar(q)) return(reply("Type a question first."))
      r = ask_in_session(session, state, q, asker, con = con, context = context(), open_input = session$ns("open"),
                         notify = function(note, type) reply(note))
      if (is.null(r)) return()
      if (is.null(r$error)) context(add_turn(context(), r$question, r$answer))
      reply(chat_answer(r))
    })
    observeEvent(input$new_topic, { context(NULL); shinychat::chat_clear("chat") })
    output$topic = renderText(if (is.null(context())) "" else " Follow-ups build on the last answers.")
  })
}


# ==== Formulas ====
# Searches the stored formulas; no model calls, except "Show me how in R" (a question's calls, the key needed).

FORMULA_RESULTS <- 40L
FORMULA_EXAMPLES <- 3L

formulas_ui <- function(id) {
  ns = NS(id)
  tags$div(style = "max-width: 900px;",
    textInput(ns("query"), "Search formulas", width = "100%", placeholder = "e.g. variance of the ratio estimator"),
    uiOutput(ns("results")), uiOutput(ns("detail")), uiOutput(ns("how")))
}

# Formulas and code by keywords only: the Formulas page makes no model call and needs no key.
library_lookup <- function(con, query, k) search_library(con, query, k = replace(c(passages = 0L, formulas = 0L, code = 0L), names(k), k),
                                                          mode = "keyword", rerank = FALSE)

symbol_table <- function(symbols) {
  s = str_trim(unlist(str_split(symbols %||% "", ";")))
  s = s[nzchar(s)]
  if (!length(s)) return(tags$p(class = "text-muted small", "No symbols are defined in the text around it."))
  tags$table(class = "table table-sm small", tags$tbody(map(s, function(x) tags$tr(
    tags$td(HTML(kx(str_trim(str_extract(x, "^[^=]+")), FALSE) %|NA% htmltools::htmlEscape(str_extract(x, "^[^=]+")))),
    tags$td(str_trim(str_remove(x, "^[^=]+=\\s*")))))))
}

`%|NA%` <- function(a, b) if (is.na(a)) b else a

# R code, highlighted, with a button that copies it.
code_box <- function(code)
  tags$div(style = "position: relative;",
           tags$button(type = "button", class = "btn btn-sm btn-outline-secondary", style = "position: absolute; top: 4px; right: 4px;",
                       onclick = "survaiCopy(this)", "Copy"),
           HTML(highlight_r(code)))

examples_box <- function(ex)
  tagList(tags$h6("R examples from the library", style = "margin-top: 1em;"),
          if (!nrow(ex)) tags$p(class = "text-muted small", "No example in the library for this formula.")
          else map2(ex$task, ex$code, function(t, cd) tagList(if (nzchar(t %||% "")) tags$p(class = "small", tags$em(t)), code_box(cd))))

formula_question <- function(name) sprintf("How do I compute %s in R?", name)

formulas_server <- function(id, state, con, asker = ask) {
  moduleServer(id, function(input, output, session) {
    ns = session$ns
    found = reactive(library_lookup(con, input$query %||% "", c(formulas = FORMULA_RESULTS))$formulas) |> debounce(400)
    picked = reactiveVal(NULL)
    how = reactiveVal(NULL)
    output$results = renderUI({
      f = found()
      if (!nrow(f)) return(tags$p(class = "text-muted", "No formula matches."))
      tags$div(style = "max-height: 320px; overflow-y: auto;", tags$ol(class = "small", map(seq_len(nrow(f)), function(i)
        tags$li(HTML(open_link(ns("pick"), f$group_id[i], htmltools::htmlEscape(f$name[i]))),
                if (SHOW_SOURCES) tags$span(class = "text-muted", paste0(" (", f$course[i], ", ", f$title[i], ")"))))))
    })
    observeEvent(input$pick, { picked(input$pick); how(NULL) })
    row = reactive({
      g = picked()
      f = found()
      if (is.null(g) || !g %in% f$group_id) NULL else f[f$group_id == g, ][1, ]
    })
    output$detail = renderUI({
      r = row()
      if (is.null(r)) return(NULL)
      tagList(tags$hr(), tags$h5(r$name),
              tags$div(class = "survai-formula", HTML(kx(r$latex, TRUE) %|NA% htmltools::htmlEscape(r$latex))),
              tags$p(class = "small", tags$strong("Role: "), r$role, "; ", tags$strong("design: "), r$design),
              symbol_table(r$symbols),
              if (nzchar(r$condition %||% "")) tags$p(class = "small", tags$strong("Condition: "), r$condition),
              if (SHOW_SOURCES) tags$p(class = "small", tags$strong(sprintf("Where it occurs (%d): ", r$places_n)), r$places),
              examples_box(library_lookup(con, r$name, c(code = FORMULA_EXAMPLES))$code),
              tags$div(style = "margin-top: 0.8em;",
                       bslib::input_task_button(ns("how_btn"), "Show me how in R", label_busy = "Working..."),
                       tags$span(class = "small text-muted", sprintf(" Uses %d model calls%s.", calls_per_question(), if (isTRUE(SERVER_KEY)) "" else " and needs your key (Start here)"))))
    })
    # "Show me how in R": ask() with this formula given first, and My data from the Ask tab
    observeEvent(input$how_btn, {
      r = row()
      if (is.null(r)) return()
      how(ask_in_session(session, state, formula_question(r$name), asker, con = con, my_data = state$my_data,
                         pin = select(r, -score), open_input = ns("how_open")))
    })
    output$how = renderUI({ r = how(); if (!is.null(r)) tagList(tags$hr(), tags$h6(r$question), answer_view(r, ns("how_open"), FALSE)) })
    observeEvent(input$how_open, open_source(how(), input$how_open))
  })
}


# ==== Report reader ====

report_ui <- function(id) {
  ns = NS(id)
  tagList(
    tags$p("Upload a survey's technical or methodology report (PDF or Word). It is read by the model, not searched in the store, ",
           "and summarized in a fixed checklist: the design, the weights, variance estimation, and a design call for R, with page numbers."),
    fileInput(ns("file"), NULL, accept = c(".pdf", ".docx"), buttonLabel = "Choose a report", width = "100%"),
    uiOutput(ns("about")),
    bslib::input_task_button(ns("read"), "Read the report", label_busy = "Reading..."),
    tags$div(style = "margin-top: 1em;", uiOutput(ns("summary"))))
}

report_server <- function(id, state, reader = read_report) {
  moduleServer(id, function(input, output, session) {
    rep = reactive({ req(input$file); report_text(input$file$datapath, input$file$name) })
    output$about = renderUI({
      r = rep()
      if (!is.null(r$note)) return(warn_box(r$note))
      chars = sum(nchar(r$pages))
      calls = report_calls(report_parts(r$pages))
      tags$p(sprintf("%s: %s, %s characters. Reading it will use %d model call%s%s.", input$file$name,
                     if (r$paged) paste(length(r$pages), "pages") else "a Word file (no page numbers)",
                     format(chars, big.mark = ","), calls, if (calls == 1) "" else "s",
                     if (calls > 1) sprintf(" (it is split into %d parts, then combined)", calls - 1L) else ""))
    })
    summary = reactiveVal(NULL)
    observeEvent(input$read, {
      r = rep()
      key = session_key(session$token)
      if (!is.null(r$note)) return(showNotification(r$note, type = "warning"))
      if (is.null(key)) return(showNotification(no_key_note(), type = "warning"))
      n = report_calls(report_parts(r$pages))
      note = call_limit_note(n, session$token)
      if (!is.null(note)) return(showNotification(note, type = "error", duration = NULL))
      add_calls(n, session$token)
      state$calls = state$calls + 1L
      summary(withProgress(message = "Reading the report...", tryCatch(reader(r, MODEL_PROFILE, key), error = function(e) list(error = conditionMessage(e)))))
    })
    output$summary = renderUI({
      x = summary()
      if (is.null(x)) return(NULL)
      if (!is.null(x$error)) return(warn_box(tags$strong("The report could not be read. "), x$error))
      tagList(HTML(render_md(x$text)), tags$p(class = "small text-muted", sprintf("%d model call%s.", x$calls, if (x$calls == 1) "" else "s")))
    })
  })
}
