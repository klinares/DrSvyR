# ui.R: what the Ask tab's parts and Methodology share: boxes, the source card, the session's key
#   and call count, the answer as shown, Formulas, the Report reader and the Methodology page. The
#   tab itself is R/tool_survai.R; styles are www/survai.css. Function definitions and constants only.

APP_JS <- paste(
  "function survaiCopy(b) { var c = b.parentElement.querySelector('code'); if (!c) return;",
  "  navigator.clipboard.writeText(c.innerText).then(function() { b.textContent = 'Copied'; });",
  "  setTimeout(function() { b.textContent = 'Copy'; }, 1500); }")

advice_box <- function(...) tags$div(class = "survai-advice", ...)
warn_box <- function(...) tags$div(class = "survai-warn", ...)

# ---- the public profile -------------------------------------------------------------------------------------
# The label above every page (the shell's banner, app_shell(banner_kind = "ai")) and the line under
#   every answer.
PUBLIC_LABEL <- paste("AI assistant. It answers in Kevin Linares's voice, but Kevin is not typing:",
                      "an AI model writes each answer from his survey methodology coursework. It can be wrong;",
                      "check anything that matters.")
PUBLIC_ANSWER_LINE <- "Written by an AI model in Kevin's voice, from his coursework. It can be wrong."

# What a question says when there is no key: the visitor's to paste, or (public) the server's missing.
no_key_note <- function()
  if (isTRUE(SERVER_KEY)) "The assistant is not available right now: the server has no key. Please try again later." else
    "Paste your API key on Start here first."

# ---- markdown pages and figures ----------------------------------------------------------------------------

# www/start_here.md (the tool's introduction, shown on Methodology) and www/methodology.md are edited
#   without touching code and read for each session. A line holding only a marker below is replaced
#   by that figure from www/. The figures are PNGs; each has its alt text in FIGURE_ALT.
START_MD <- "www/start_here.md"
START_FIGURES <- c("[TSE figure]" = "fw_tse.png", "[What it does figure]" = "what_it_does.png")
FIGURE_ALT <- c(fw_tse.png = "Total Survey Error (TSE) framework", what_it_does.png = "What you can do with this tool")

read_md <- function(file) paste(readLines(file, warn = FALSE, encoding = "UTF-8"), collapse = "
")
md_page <- function(text) HTML(str_replace_all(render_md(text), "<table>", "<table class='table table-sm'>"))

figure_alt <- function(file) if (file %in% names(FIGURE_ALT)) FIGURE_ALT[[file]] else ""

figure_tag <- function(file) as.character(tags$img(src = file, alt = figure_alt(file), width = "100%"))

with_figures <- function(text, figures = START_FIGURES)
  reduce2(names(figures), unname(figures), function(txt, marker, file)
    str_replace_all(txt, paste0("(?m)^[ \\t]*", str_replace_all(marker, "([\\[\\]])", "\\\\\\1"), "[ \\t]*$"), figure_tag(file)),
    .init = text)

# A markdown page cut at its "## " headings: list(heading = body); the text before the first heading
#   is "intro", and a "# " title line is dropped.
md_sections <- function(text) {
  l = str_split_1(text, "\n")
  l = l[!str_detect(l, "^# ")]
  grp = cumsum(str_detect(l, "^## "))
  parts = split(l, grp)
  set_names(map(parts, function(p) paste(if (str_detect(p[1], "^## ")) p[-1] else p, collapse = "\n")),
            map_chr(parts, function(p) if (str_detect(p[1], "^## ")) str_remove(p[1], "^## ") else "intro"))
}

# ---- Methodology ------------------------------------------------------------------------------------------------

# The page text is www/methodology.md; {{LIBRARY_TABLE}} in it becomes the counts table below. Its
#   sections and the introduction (www/start_here.md) fill the shared page's cards.
METHODOLOGY_MD <- "www/methodology.md"
METHOD_CARDS <- list(
  what = list(start = "How it was built", method = c("intro", "What is in the library", "How an answer is produced")),
  addresses = list(start = "intro", method = "The sources of error"),
  tested = list(method = "How it was tested"),
  more = list(start = "What it does for you", method = c("How it keeps answers accurate", "Advice", "Limits")))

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

METHOD_TITLES <- c(what = "What this tool is", addresses = "The sources of error", tested = "How it was tested", more = "")

methodology_ui <- function(id) {
  ns = NS(id)
  method_ui(uiOutput(ns("what")), uiOutput(ns("addresses")), uiOutput(ns("tested")), uiOutput(ns("more")),
            what_heading = METHOD_TITLES[["what"]], addresses_heading = METHOD_TITLES[["addresses"]],
            tested_heading = METHOD_TITLES[["tested"]])
}

# A card's text: the introduction's sections, then the method's, each under its heading unless it is
#   the text before the first heading (intro) or has the card's own title.
method_card_text <- function(spec, start, method, title = "") {
  pick = function(secs, names) map_chr(names, function(n) {
    body = secs[[n]] %||% ""
    if (!n %in% c("intro", title)) paste0("### ", n, "\n\n", body) else body
  })
  paste(c(pick(start, spec$start %||% character()), pick(method, spec$method %||% character())), collapse = "\n\n")
}

methodology_server <- function(id, con) {
  moduleServer(id, function(input, output, session) {
    text = str_replace(read_md(METHODOLOGY_MD), fixed("{{LIBRARY_TABLE}}"), md_table_of(library_table(con)))
    if (isTRUE(PUBLIC)) text = reduce2(names(PUBLIC_METHOD_EDITS), unname(PUBLIC_METHOD_EDITS),
                                       function(t, a, b) str_replace_all(t, fixed(a), b), .init = text)
    start = md_sections(with_figures(read_md(START_MD)))
    method = md_sections(text)
    iwalk(METHOD_CARDS, function(spec, card) output[[card]] = renderUI(md_page(method_card_text(spec, start, method, METHOD_TITLES[[card]]))))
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
# The key is the shared key box's (R/llm.R): pasted on Start here and held for the session only, or
#   under the public profile (SERVER_KEY) the server's, from the variable the profile names (APP_LLM,
#   set from the profile in app.R); it is never put in the page. Calls are counted over the last
#   CALLS_WINDOW_HOURS (app.R): the pipeline's, the report reader's and the chat's.

.sessions <- new.env(parent = emptyenv())

session_token <- function(session = shiny::getDefaultReactiveDomain()) if (is.null(session)) "console" else session$token

session_key <- function(token = session_token()) {
  k = key_in_force(token)
  if (is.null(k) || !nzchar(k)) NULL else k
}
# The console's and the tests' way to hold a key for a session, as the key box does.
set_session_key <- function(key, token = session_token()) assign(token, key, envir = .app_keys)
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
  if (isTRUE(SERVER_KEY))
    return(sprintf("You have asked as many questions as one visit allows (%d model calls in %s hours). Please come back later.",
                   limit, CALLS_WINDOW_HOURS))
  sprintf("This session has used %d calls in the last %s hours, and the limit is %d per person. Wait a while and try again.",
          calls_in_window(token), CALLS_WINDOW_HOURS, limit)
}


# ==== the answer ====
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
      pmap(list(cited$label, cited$description, cited$title, cited$pages), function(l, d, ti, pg) {
        doc = paste(discard(c(ti, pg), function(x) !nzchar(x %||% "")), collapse = ", ")
        tags$li(HTML(open_link(open_input, l, paste0("<strong>", str_remove(l, "^S"), ".</strong> ", htmltools::htmlEscape(d)))),
                tags$span(class = "text-muted", paste0(" (", doc, ")")))
      })))

# ask() for a session: checks the key and the call limit, counts the calls and shows the stages.
#   The result, list(error =) when it failed, or NULL when it was not run (a note says why, through
#   notify(note, type), a notification).
#   Calls: by default the count of calls_per_question() is made before the question. In agent mode the number varies,
#   so the limits are checked against agent_max_calls() and the calls really made (the result's calls) are counted
#   after it; when the question ends in an error, or in anything but a result, the maximum is counted.
#   In agent mode each search is shown in the progress bar, as plain text (Shiny sets a progress message as text).
ask_in_session <- function(session, state, question, asker, ...,
                           notify = function(note, type) showNotification(note, type = type, duration = if (type == "error") NULL else 5)) {
  key = session_key(session$token)
  if (is.null(key)) { notify(no_key_note(), "warning"); return(NULL) }
  agent = identical(RETRIEVAL_MODE, "agent")
  most = if (agent) agent_max_calls() else calls_per_question()
  note = call_limit_note(most, session$token)
  if (!is.null(note)) { notify(note, "error"); return(NULL) }
  if (agent) {
    paid = FALSE
    on.exit(if (!paid) add_calls(most, session$token))
  } else add_calls(most, session$token)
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
  if (agent) {
    add_calls(if (is.null(r$error) && is.numeric(r$calls)) r$calls else most, session$token)
    paid = TRUE
  }
  r
}

# An answer as shown: the text, what the check flagged, the mode line and the sources.
answer_view <- function(r, open_input, mode_line = TRUE) {
  if (is.null(r)) return(NULL)
  if (!is.null(r$error)) return(warn_box(tags$strong("The question could not be answered. "), r$error))
  notes = flag_notes(r$checks)
  tagList(HTML(r$html), if (length(notes)) tags$div(class = "survai-flags", map(notes, tags$div)),
          if (mode_line) tags$div(class = "small text-muted survai-mode-line", MODE_LINE[[r$mode %||% "lookup"]]),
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


# ==== Formulas ====
# Searches the stored formulas; no model calls, except "Show me how in R", which asks a question.

FORMULA_RESULTS <- 40L
FORMULA_EXAMPLES <- 3L

formulas_ui <- function(id) {
  ns = NS(id)
  tags$div(class = "survai-part",
    textInput(ns("query"), "Search formulas", width = "100%", placeholder = "e.g. variance of the ratio estimator"),
    uiOutput(ns("results")), uiOutput(ns("detail")))
}

# Formulas and code by keywords only: the Formulas part makes no model call and needs no key.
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
  tags$div(class = "survai-code-wrap",
           tags$button(type = "button", class = "btn btn-sm btn-outline-secondary survai-copy", onclick = "survaiCopy(this)", "Copy"),
           HTML(highlight_r(code)))

examples_box <- function(ex)
  tagList(tags$h6(class = "survai-examples", "R examples from the library"),
          if (!nrow(ex)) tags$p(class = "text-muted small", "No example in the library for this formula.")
          else map2(ex$task, ex$code, function(t, cd) tagList(if (nzchar(t %||% "")) tags$p(class = "small", tags$em(t)), code_box(cd))))

formula_question <- function(name) sprintf("How do I compute %s in R?", name)
FORMULA_PROPOSED <- "Your question is in R's summary in the chat: press Approve there to ask it."

# "Show me how in R" proposes the question as the analyst, with this formula pinned first; R shows it
#   in the chat, and the analyst's Approve there asks it (the Ask tab's question part runs it).
formulas_server <- function(id, state, con) {
  moduleServer(id, function(input, output, session) {
    ns = session$ns
    found = reactive(library_lookup(con, input$query %||% "", c(formulas = FORMULA_RESULTS))$formulas) |> debounce(400)
    picked = reactiveVal(NULL)
    output$results = renderUI({
      f = found()
      if (!nrow(f)) return(tags$p(class = "text-muted", "No formula matches."))
      tags$div(class = "survai-formula-list", tags$ol(class = "small", map(seq_len(nrow(f)), function(i)
        tags$li(HTML(open_link(ns("pick"), f$group_id[i], htmltools::htmlEscape(f$name[i]))),
                if (SHOW_SOURCES) tags$span(class = "text-muted", paste0(" (", f$course[i], ", ", f$title[i], ")"))))))
    })
    observeEvent(input$pick, picked(input$pick))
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
              tags$div(class = "survai-how",
                       actionButton(ns("how_btn"), "Show me how in R"),
                       tags$span(class = "small text-muted", sprintf(" Puts it to you as your question; your Approve in the chat asks it: %s%s.",
                                                                     calls_words(), if (isTRUE(SERVER_KEY)) "" else " and your key (Start here)"))))
    })
    observeEvent(input$how_btn, {
      r = row()
      if (is.null(r)) return()
      state$pending_pin <- select(r, -score)
      p = field_set(state, APP_FIELDS, "question", formula_question(r$name), by = "analyst")
      if (length(p) || !is.null(attr(p, "note"))) {
        state$pending_pin <- NULL
        return(showNotification(paste(c(p, attr(p, "note")), collapse = " "), type = "warning"))
      }
      showNotification(FORMULA_PROPOSED)
    })
  })
}


# ==== Report reader ====
# Not on the public profile. The upload and the Read button are the analyst's controls; a read is
#   logged, and its advice (never the report's text) is what the chat may be given.

report_ui <- function(id) {
  ns = NS(id)
  tags$div(class = "survai-part",
    tags$p("Upload a survey's technical or methodology report (PDF or Word). It is read by the model, not searched in the store, ",
           "and summarized in a fixed checklist: the design, the weights, variance estimation, and a design call for R, with page numbers."),
    fileInput(ns("file"), NULL, accept = c(".pdf", ".docx"), buttonLabel = "Choose a report", width = "100%"),
    uiOutput(ns("about")),
    bslib::input_task_button(ns("read"), "Read the report", label_busy = "Reading..."),
    uiOutput(ns("summary")))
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
      x = withProgress(message = "Reading the report...",
                       tryCatch(reader(r, MODEL_PROFILE, key), error = function(e) list(error = gsub(key, "[key]", conditionMessage(e), fixed = TRUE))))
      tool_log(state, "Report reader", input$file$name,
               if (is.null(x$error)) sprintf("read: %d model call%s", x$calls, if (x$calls == 1) "" else "s") else paste("not read:", x$error))
      state$report_read <- c(x, list(name = input$file$name))
    })
    output$summary = renderUI({
      x = state$report_read
      if (is.null(x)) return(NULL)
      if (!is.null(x$error)) return(warn_box(tags$strong("The report could not be read. "), x$error))
      tags$div(class = "survai-report-summary", HTML(render_md(x$text)),
               tags$p(class = "small text-muted", sprintf("%d model call%s.", x$calls, if (x$calls == 1) "" else "s")))
    })
  })
}
