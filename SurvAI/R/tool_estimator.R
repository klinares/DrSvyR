# tool_estimator.R: the tool's page (its boxes and cards), the two upload
# observers, the hand controls of the map fields, and the estimates' limits for the
# Methodology page. What is run after the approvals is tool_run.R's. Match attempts are kept in
# state$attempts, which is not a field, so Start over does not clear them.
# Function definitions and constants only.

TL_OPERATORS <- c("", ">=", ">", "<=", "<", "==", "in")
TL_CONDITION_NAMES <- c("condition_one", "condition_two", "condition_three")

# What the data box takes, and what each box says to any other file. survey_read() reads more (tests and
# console); the box does not offer it. The report box takes REPORT_UPLOAD_TYPES (R/doc_read.R).
TL_DATA_TYPES <- c("sav", "dta")
TL_WRONG_DATA <- "Upload the data as an SPSS (.sav) or Stata (.dta) file."
TL_WRONG_REPORT <- "Upload the technical report as a PDF or Word (.docx) file."
# What the chat offers after a report is uploaded; sent as it is, it asks for the summary.
REPORT_ASK <- "Summarize the technical report"

# Whether an upload is one file of a type the box takes. Any other is removed unread: the accept
# attribute alone does not stop one.
upload_taken <- function(upload, types) {
  ok <- length(upload$name) == 1L && tolower(tools::file_ext(upload$name)) %in% types
  if (!ok) unlink(upload$datapath)
  ok
}

mod_tool_ui <- function(id) {
  ns <- NS(id)
  tagList(
    tags$script(HTML(APP_JS)),
    div(class = "ws-strip",
        tags$span("Ask a question in the chat, or say there what you want to estimate (or fill the fields by hand), then press Approve under the summary.")),
    uiOutput(ns("cards")),
    run_panel_ui(ns),
    tags$div(class = "estimator-download",
             downloadButton(ns("answers"), "Download the answers", class = "btn-sm btn-outline-secondary", icon = NULL)))
}

# --- the hand controls of the map fields ---------------------------------------

tl_select <- function(ns, id, label, choices, selected) {
  selectInput(ns(id), label, choices = choices, selected = selected %||% choices[1], width = "100%")
}

tl_text <- function(ns, id, label, value) textInput(ns(id), label, value = value %||% "", width = "100%")

tl_button <- function(ns, field) {
  actionButton(ns(paste0("set_", field)), "Propose this value", class = "btn-sm mb-1")
}

# The stored conditions back into column, operator and value, one row each.
tl_domain_control <- function(ns, state) {
  data <- fld_data(state)
  stored <- as.character(unlist(field_slot(state, "domain")$value))
  tagList(
    tags$div(class = "small", "Who the estimate is about: up to three conditions, all of which must hold."),
    purrr::map(1:3, function(i) {
      part <- if (i <= length(stored)) fld_parse_condition(stored[i], data)
      bslib::layout_columns(
        col_widths = c(5, 2, 5),
        tl_select(ns, paste0("domain_var_", i), "Column", c("", names(data)), part$var),
        tl_select(ns, paste0("domain_op_", i), "Is", TL_OPERATORS, part$op),
        tl_text(ns, paste0("domain_value_", i), "Value", paste(part$value, collapse = ", ")))
    }),
    tl_button(ns, "domain"))
}

tl_counts_control <- function(ns, state) {
  value <- field_slot(state, "counts")$value
  value <- if (is.list(value)) value else list()
  tagList(
    tags$div(class = "small", "Counts the documents state. Leave all empty if they state none."),
    bslib::layout_columns(
      col_widths = c(4, 4, 4),
      tl_text(ns, "count_n_cases", "Cases", value$n_cases),
      tl_text(ns, "count_n_strata", "Strata", value$n_strata),
      tl_text(ns, "count_n_clusters", "First-stage clusters", value$n_clusters)),
    tl_button(ns, "counts"))
}

tl_figure_control <- function(ns, state, field) {
  value <- field_slot(state, field)$value
  input <- function(part) paste0(field, "_", part)
  text <- function(part, label) tl_text(ns, input(part), label, value[[part]])
  choose <- function(part, label, choices) {
    tl_select(ns, input(part), label, choices, value[[part]])
  }
  columns <- fld_columns(fld_now(state, "variable"))
  tagList(
    tags$strong(class = "small", fld_field(field)$label),
    bslib::layout_columns(
      col_widths = c(6, 6),
      choose("variable", "Column it is about (needed with several)", c("", columns)),
      text("event", "Answer it counts, such as == 1 (needed with every answer)")),
    bslib::layout_columns(
      col_widths = c(4, 4, 4),
      text("estimate", "Estimate, as printed"),
      text("se", "Standard error, as printed"),
      choose("unit", "Unit", c("value", "percent"))),
    bslib::layout_columns(col_widths = c(8, 4), text("source", "Source"), text("page", "Page")),
    bslib::layout_columns(
      col_widths = c(4, 4, 4),
      choose("variance_method", "Variance method", c("not_stated", setdiff(MATCH_METHODS, "not_stated"))),
      choose("fpc_used", "Population size used", c("not_stated", "yes", "no")),
      choose("weight", "Weight used", c("", fld_names(state)))),
    text("group", "Group it describes (empty: the same as yours; all: everyone; else conditions split by ;)"),
    bslib::layout_columns(
      col_widths = c(4, 8),
      choose("withdrawn", "Withdraw it", c("no", "yes")),
      choose("reason", "Reason for withdrawing", c("", MATCH_REASONS))),
    tl_button(ns, field))
}

# --- reading the hand controls -------------------------------------------------

tl_typed <- function(input, id) trimws(paste(input[[id]] %||% "", collapse = " "))

tl_domain_parts <- function(input, i) {
  purrr::map_chr(c("var", "op", "value"), function(p) tl_typed(input, paste0("domain_", p, "_", i)))
}

# A row filled only in part is refused, never dropped: dropping it would widen
# the estimate to people the analyst meant to leave out.
tl_domain_problem <- function(input) {
  partly <- purrr::keep(1:3, function(i) {
    filled <- nzchar(tl_domain_parts(input, i))
    any(filled) && !all(filled)
  })
  purrr::map_chr(partly, function(i) {
    paste0("Condition ", i, " is not complete: choose a column, an operator and a value, or empty all three.")
  })
}

tl_read_domain <- function(input) {
  rows <- purrr::map_chr(1:3, function(i) {
    parts <- tl_domain_parts(input, i)
    if (all(nzchar(parts))) paste(parts, collapse = " ") else ""
  })
  rows <- rows[nzchar(rows)]
  stats::setNames(as.list(rows), TL_CONDITION_NAMES[seq_along(rows)])
}

tl_read_counts <- function(input) {
  typed <- purrr::map(purrr::set_names(names(FLD_COUNT_WORDS)), function(n) tl_typed(input, paste0("count_", n)))
  typed <- purrr::keep(typed, nzchar)
  if (length(typed)) typed else list(counts = FLD_NOT_STATED)
}

tl_read_figure <- function(input, field) {
  typed <- purrr::map(purrr::set_names(FLD_FIGURE_PARTS), function(p) tl_typed(input, paste0(field, "_", p)))
  if (!nzchar(typed$estimate)) return(list())
  if (typed$withdrawn != "yes") typed$reason <- ""
  purrr::keep(typed, nzchar)
}

# Writes a hand value; an emptied optional field is cleared.
tl_propose <- function(state, id, value) {
  if (!length(value)) return(invisible(field_clear(state, APP_FIELDS, id, "emptied by hand")))
  problems <- field_set(state, APP_FIELDS, id, value, by = "analyst")
  if (length(problems)) showNotification(paste(problems, collapse = " "), type = "warning")
  else if (!is.null(attr(problems, "note"))) showNotification(attr(problems, "note"))
}

# --- answers that no longer hold ------------------------------------------------

tl_forget <- function(state, id, why, told) {
  shiny::isolate(field_clear(state, APP_FIELDS, id, why))
  showNotification(told, type = "warning", duration = 10)
}

# Clears what was said about another design. seen keeps, for each such answer,
# its value and what it was said about.
tl_watch <- function(state, seen) {
  # What was said in the chat up to a change of cluster columns was said about
  # other clusters: it no longer answers 'everyone taken'.
  cluster <- fld_bound_to("all_taken", state)
  if (!is.null(cluster)) {
    if (!is.null(seen$cluster) && !identical(seen$cluster, cluster)) {
      state$taken_from <- length(shiny::isolate(state$chat_log))
    }
    seen$cluster <- cluster
  }
  # A mean has no event: one already given is removed aloud, never ignored.
  if (!fld_applies_event(state) && !identical(field_slot(state, "event")$status, "empty")) {
    tl_forget(state, "event", "a mean has no event",
              "The event is removed: a mean has none. For the share it names, choose proportion.")
  }
  if (fld_fpc_outdated(state)) {
    tl_forget(state, "fpc", "the number of stages changed",
              "The number of stages changed: name the population size columns again, one per stage, or none.")
  }
  purrr::walk(FLD_BOUND, function(id) {
    value <- field_slot(state, id)$value
    if (is.null(value)) return(assign(id, NULL, envir = seen))
    about <- fld_bound_to(id, state)
    before <- seen[[id]]
    if (is.null(before) || !identical(before$value, value) || is.null(before$about)) {
      assign(id, list(value = value, about = about), envir = seen)
    } else if (!is.null(about) && !identical(before$about, about)) {
      assign(id, NULL, envir = seen)
      tl_forget(state, id, "what it was said about changed",
                paste0("'", fld_field(id)$label, "' is asked again: what it was said about has changed."))
    }
  })
}

# --- the server ----------------------------------------------------------------

# A field's card with each column listed by its name and label (fld_column_words()). The shared card
# (R/fields.R) lists a choice by its value alone, so the text of each option is rewritten here; the
# option's value, which is what the field takes, is left as it is.
tl_show_words <- function(card, shown) {
  if (!length(shown)) return(card)
  by_value <- stats::setNames(htmltools::htmlEscape(unname(shown)), htmltools::htmlEscape(names(shown), attribute = TRUE))
  option <- "<option value=\"([^\"]*)\"([^>]*)>[^<]*</option>"
  rewrite <- function(html) {
    found <- gregexpr(option, html, perl = TRUE)
    regmatches(html, found) <- purrr::map(regmatches(html, found), function(options) {
      value <- sub(option, "\\1", options, perl = TRUE)
      ifelse(value %in% names(by_value),
             paste0(sub(">[^<]*</option>$", ">", options, perl = TRUE), by_value[value], "</option>"), options)
    })
    html
  }
  walk <- function(x) {
    if (inherits(x, "html")) return(htmltools::HTML(rewrite(as.character(x))))
    if (inherits(x, "shiny.tag")) x$children <- lapply(x$children, walk)
    else if (is.list(x)) x[] <- lapply(x, walk)
    x
  }
  walk(card)
}

# What a box filled by hand is for: the question the interview asks for it, above the box. Without it
# a box such as Event gives no sign of what to write.
TL_HAND_HINTS <- c(variable = "Choose the columns to estimate. Each is listed with the file's own description of it.")
tl_hand_hint <- function(f) {
  if (!isTRUE(f$gated)) return(NULL)
  hint <- if (f$id %in% names(TL_HAND_HINTS)) TL_HAND_HINTS[[f$id]] else f$ask
  if (length(hint) == 1L && nzchar(hint)) tags$p(class = "text-muted small mb-1 hand-hint", hint)
}

# What the file itself suggests for the design, above the design boxes filled by hand: the candidate
# columns, what the structure shows and the counts (design_find_text(), without its lines of checks,
# which the Design checks card shows). Without it a person filling in by hand picks the weight from
# every column of the file with no help. Found once for a file and kept in the session's memo.
TL_FOUND_HEAD <- "What the tool found in the file. Check it against the technical report before you use it:"
tl_found_lines <- function(data, memo = NULL) {
  if (is.null(data)) return(character())
  find <- function() {
    lines <- tryCatch(design_find_text(data), error = function(e) character())
    lines[!grepl("^(- |With )", lines)]
  }
  if (!is.environment(memo)) return(find())
  if (!identical(memo$hint_data, data)) {
    memo$hint_data <- data
    memo$hint_lines <- find()
  }
  memo$hint_lines
}
tl_found_note <- function(state) {
  lines <- tl_found_lines(fld_data(state), shiny::isolate(state$memo))
  if (!length(lines)) return(NULL)
  tags$div(class = "small mb-3 hand-found", tags$p(class = "mb-1", tags$strong(TL_FOUND_HEAD)),
           tags$ul(class = "mb-0", purrr::map(lines, tags$li)))
}

tl_cards <- function(state, ns, fns) {
  one <- function(id, control = NULL) {
    f <- fld_field(id)
    card <- field_ui(fns, f, state, control = control)
    card <- if (f$type %in% c("column", "columns")) tl_show_words(card, fld_words_kept(state)) else card
    tagList(tl_hand_hint(f), card)
  }
  card <- function(name, summary, ..., ids) {
    app_card(APP_CARDS[[name]], summary, tagList(...), card_state(name, APP_FIELDS, state))
  }
  data <- fld_data(state)
  checks <- if (!is.null(data)) fld_checks(state)
  asked <- function(id, check) if (check %in% checks$check[checks$action != "WARN"]) one(id)
  applies <- function(id) field_applies(fld_field(id), state)
  waits <- "Waits for the data file."
  tagList(
    app_card(APP_CARDS[["data"]], "Which file to work with. It stays in this session and is removed with it.",
             tagList(fileInput(ns("upload_data"), "Upload a survey file (SPSS .sav or Stata .dta)",
                               accept = paste0(".", TL_DATA_TYPES), width = "100%"),
                     one("data")),
             card_state("data", APP_FIELDS, state)),
    app_card(APP_CARDS[["report"]], "What the producer says about the sample.",
             tagList(fileInput(ns("upload_report"), "Upload the report (PDF or Word)",
                               accept = paste0(".", REPORT_UPLOAD_TYPES), width = "100%"),
                     one("report")),
             card_state("report", APP_FIELDS, state)),
    hand_route(fns, state, has_key = isTRUE(state$key_ok), cards = tagList(
      card("survey", "What the survey is.", one("description")),
      card("request", if (is.null(data)) waits else "The estimate you want.",
           one("variable"), one("stat"), if (applies("event")) one("event"), one("by"),
           one("domain", tl_domain_control(ns, state))),
      card("design", if (is.null(data)) waits else "How the sample was drawn.",
           tl_found_note(state), one("weight"), one("strata"), one("cluster"), if (applies("nest")) one("nest"), one("fpc"),
           one("counts", tl_counts_control(ns, state)), one("sample_type"),
           if (applies("all_taken")) asked("all_taken", "F4"),
           if (applies("weight_only_reason")) asked("weight_only_reason", "A1"),
           if (applies("count_difference_reason")) one("count_difference_reason")),
      card("figures", if (is.null(data)) waits else "Figures published from this same file.",
           one("figures_choice"),
           purrr::map(FLD_FIGURE_IDS, function(id) {
             if (applies(id)) one(id, tl_figure_control(ns, state, id))
           })))))
}

# con, asker and reader are the expert's (expert_new(), R/tool_expert.R): a question in the chat.
mod_tool_server <- function(id, state, live_chat = function() NULL, con = store_open(), asker = converse,
                            reader = read_report) {
  expert <- expert_new(con, asker, reader)
  moduleServer(id, function(input, output, session) {
    fns <- NS("fields")
    uploaded <- new.env(parent = emptyenv())
    uploaded$paths <- character()
    session$onSessionEnded(function() unlink(uploaded$paths))

    # Reads an upload from the session's temporary folder, keeps what was read
    # under the file's name and chooses it in its box. A file of another type is
    # refused unread (upload_taken()). Returns the name it is kept under, or NULL.
    take <- function(upload, types, wrong, read, slot, field, refused) {
      uploaded$paths <- c(uploaded$paths, upload$datapath)
      refuse <- function(note) {
        showNotification(note, type = "warning")
        invisible(NULL)
      }
      if (!upload_taken(upload, types)) return(refuse(wrong))
      value <- gate_try(read(upload$datapath), "read the file")
      if (inherits(value, "est_refusal")) return(refuse(refused))
      kept <- state[[slot]]
      name <- upload$name
      if (name %in% names(kept) && !identical(kept[[name]], value)) {
        name <- make.unique(c(names(kept), name), sep = " ")[length(kept) + 1L]
      }
      kept[[name]] <- value
      state[[slot]] <- kept
      tl_propose(state, field, name)
      invisible(name)
    }
    # R's own comparison of a report with the file (R/report_match.R), said in the chat as soon as
    # both are there, whichever came first: no model call, and no answer held by the file.
    tell_mismatch <- function(data_name, report_name) {
      if (is.null(data_name) || is.null(report_name)) return(invisible())
      lines <- gate_try(report_against_file(state$files[[data_name]], state$reports[[report_name]], data_name),
                        "compare the report with the file")
      if (!inherits(lines, "est_refusal") && length(lines)) {
        chat_tell(state, paste(sub("^- ", "", lines), collapse = "\n\n"))   # the chat sets a paragraph for each
      }
    }
    observeEvent(input$upload_data, {
      kept <- take(input$upload_data, TL_DATA_TYPES, TL_WRONG_DATA, survey_read, "files", "data",
                   "That file could not be read as a survey file.")
      tell_mismatch(kept, field_value(state, "report"))
    })
    observeEvent(input$upload_report, {
      name <- input$upload_report$name
      path <- input$upload_report$datapath
      kept <- take(input$upload_report, REPORT_UPLOAD_TYPES, TL_WRONG_REPORT, function(path) doc_read(path, name = name), "reports", "report",
                   "That report could not be read. A scanned PDF has no text.")
      if (is.null(kept)) return()
      # The whole pages are kept for a summary, which is made only when asked: no model call here.
      pages <- gate_try(report_text(path, name), "read the file")
      if (!inherits(pages, "est_refusal")) state$report_pages[[kept]] <- pages
      chat_tell(state, paste0("I have the report ", kept, ". Ask about it, or ask for its summary."),
                suggestions = REPORT_ASK)
      tell_mismatch(field_value(state, "data"), kept)
    })

    observeEvent(input$set_domain, {
      problems <- tl_domain_problem(input)
      if (length(problems)) return(showNotification(paste(problems, collapse = " "), type = "warning"))
      tl_propose(state, "domain", tl_read_domain(input))
    })
    observeEvent(input$set_counts, tl_propose(state, "counts", tl_read_counts(input)))
    purrr::walk(FLD_FIGURE_IDS, function(field) {
      observeEvent(input[[paste0("set_", field)]], {
        value <- tl_read_figure(input, field)
        # Emptying a figure is emptying it: what is left of one is not dropped unsaid.
        left <- purrr::map_chr(c("se", "source", "page", "group"),
                               function(p) tl_typed(input, paste0(field, "_", p)))
        if (!length(value) && any(nzchar(left))) {
          return(showNotification("A figure needs its estimate: type it, or empty the other boxes.",
                                  type = "warning"))
        }
        tl_propose(state, field, value)
      })
    })

    seen <- new.env(parent = emptyenv())
    observe(tl_watch(state, seen), priority = 10)

    # After the shared chat's opening question: that a question can be asked here too, with examples.
    observeEvent(TRUE, once = TRUE, priority = -1, {
      chat_tell(state, "You can also ask a survey methodology question here, for example:", suggestions = EXAMPLES)
      chat_placeholder(state, PLACEHOLDER)
    })
    # Start over: the chat forgets the conversation, and the expert with it.
    observeEvent(state$restarts, expert$context <- NULL)
    # It runs outside the session's reactive domain: the key is looked up by its token.
    output$answers <- downloadHandler(
      filename = function() paste0("Surv_ExpeRt-answers-", format(Sys.time(), "%Y%m%d-%H%M"), ".html"),
      content = function(file) isolate(conversation_html(file, expert$turns, session$token)))
    output$cards <- renderUI(tl_cards(state, session$ns, fns))
    session$userData$expert <- expert
    run_panel_server(input, output, session, state, live_chat, expert)
  })
}

# --- Methodology ---------------------------------------------------------------

method_limits <- function() {
  tags$ul(
    tags$li("With a key, a faculty agent reviews the design and the results, and the report needs both",
            "approvals. With no key, results are marked 'Not reviewed' and there is no report."),
    tags$li("Means and proportions only, with Taylor linearisation. Replicate weights are refused."),
    tags$li("A matching published estimate says nothing about the standard error. If the documents state no",
            "counts and no figure is published, no check here can find a cluster variable that was left out."),
    tags$li("Sampling error only: nothing here covers coverage, nonresponse or measurement error."),
    tags$li("Failed comparisons are kept for this session and count against every file used in it."))
}
