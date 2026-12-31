# measures.R: the approved calculations as commons measures, for an agent in
# commons' trusted-only mode (no run_r, no run_sql).
#
# The model chooses an approved request id and the design id, nothing else. The
# data and the design stay in the measures' own environment: commons is given a
# dummy one-row table. A measure returns the estimate table after the report
# rules and gate_estimates(). The same table with exact counts goes to the R log.
# Errors are replaced by fixed sentences, because commons passes error text to
# the model.
#
# THE LIMITS. The log says source "R" for calc_run() and "agent" for every other
# call, so a direct call of calc$commons$measure() is logged as "agent". The
# gate covers the label; group names are the category labels of the grouping
# columns and are shown as they are. Tools registered on the agent after
# calc_agent() would not be checked.

CALC_MEASURES <- c(mean = "design_mean", proportion = "design_proportion")
CALC_TOOLS <- c("search_pool", "call_measure", "search_context", "describe_table",
                "load_skill")
CALC_ID_PATTERN <- "^[A-Za-z0-9_.-]{1,40}$"
CALC_INSTRUCTIONS <- paste(
  "Every figure comes from design_mean or design_proportion, run for an approved",
  "request id under the approved design id. Never compute, round off into a new",
  "figure or recall a number yourself. A row with status 'held' has no numbers:",
  "say that it is held back and give its note. A row with status 'review' is not",
  "to be presented as a finding. Proportions are on the 0 to 1 scale.")

calc_refusal <- function(message) {
  structure(list(refused = TRUE, message = message), class = "est_refusal")
}

# The category labels of the variables a request names.
calc_keep <- function(data, request) {
  named <- c(request$variable, request$by, purrr::map(as.list(request$domain), "var"))
  named <- intersect(as.character(unlist(named)), names(data))
  unique(unlist(purrr::map(named, function(name) {
    x <- data[[name]]
    c(if (is.factor(x)) levels(x),
      if (inherits(x, "haven_labelled")) names(attr(x, "labels", exact = TRUE)))
  })))
}

# A label is written by the user or a model, so it may quote the data.
calc_label <- function(label, data, decl, request, memo = NULL) {
  gate_text(label, data, "model", keep = calc_keep(data, request),
            identifiers = c(decl$cluster, decl$strata, decl$weight), memo = memo)
}

# One approved calculation: the model's copy of the table, or a refusal.
calc_compute <- function(state, stat, request_id, design_id) {
  id <- as.character(unlist(request_id))
  if (length(id) != 1L || !id %in% names(state$requests)) {
    return(calc_refusal("That request id is not an approved calculation."))
  }
  if (!identical(as.character(unlist(design_id)), state$design_id)) {
    return(calc_refusal("That design id is not the approved design."))
  }
  request <- state$requests[[id]]
  if (!identical(as.character(unlist(request$stat)), stat)) {
    return(calc_refusal(paste("That request is for another statistic: use",
                              setdiff(CALC_MEASURES, CALC_MEASURES[[stat]]), "for it.")))
  }
  gate_try({
    exact <- apply_report_rules(estimate_request(state$data, state$decl, request))
    seen <- gate_estimates(exact, domain_ids = state$domain_ids)
    seen$label <- calc_label(seen$label, state$data, state$decl, request, state$gate_memo)
    exact$source <- state$source
    state$log <- c(state$log, list(exact))
    seen
  }, "calculate")
}

calc_description <- function(state, stat) {
  requests <- purrr::keep(state$requests, function(r) {
    identical(as.character(unlist(r$stat)), stat)
  })
  lines <- purrr::imap_chr(requests, function(r, id) {
    label <- as.character(unlist(r$label))
    if (!length(label)) {
      event <- est_event(state$data, r)
      label <- as.character(unlist(r$variable))
      if (!is.null(event)) label <- est_share_label(label, event, est_column(state$data, r$variable))
    }
    paste0(id, ": ", calc_label(label[1], state$data, state$decl, r, state$gate_memo))
  })
  paste0(
    "Design-based ", stat, " under the approved survey design (id ", state$design_id,
    "), with standard error, 95% interval, margin of error, degrees of freedom and n. ",
    if (length(lines)) {
      paste0("Approved requests: ", paste(lines, collapse = "; "), ".")
    } else {
      paste0("No approved request asks for a ", stat, ".")
    })
}

calc_measure <- function(state, stat) {
  force(state)
  force(stat)
  run <- function(request_id, design_id) {
    out <- calc_compute(state, stat, request_id, design_id)
    # For the model a refusal is a tool error holding a fixed sentence.
    if (inherits(out, "est_refusal") && state$source == "agent") {
      stop(out$message, call. = FALSE)
    }
    out
  }
  commons::measure(
    CALC_MEASURES[[stat]], calc_description(state, stat), run,
    arguments = list(
      request_id = ellmer::type_enum(names(state$requests), "An approved request id."),
      design_id = ellmer::type_enum(state$design_id, "The approved design id.")))
}

# requests are the APPROVED ones. A user's dictionary is only checked: it is
# never given to commons.
calc_new <- function(data, decl, requests, dictionary = NULL, memo = NULL) {
  problems <- if (!is.null(dictionary)) dictionary_problems(dictionary)
  if (length(problems)) {
    stop(paste(problems, collapse = " "), call. = FALSE)
  }
  ids <- purrr::map_chr(requests, function(r) {
    id <- as.character(unlist(r$id))
    if (length(id) == 1L) id else ""
  })
  if (!length(ids) || anyDuplicated(ids) || !all(grepl(CALC_ID_PATTERN, ids)) ||
      !identical(gate_text(ids, data, "model"), unname(ids))) {
    stop("Each approved request needs its own short id of letters and digits, ",
         "not taken from the data.", call. = FALSE)
  }
  stats <- purrr::map_chr(requests, function(r) paste(unlist(r$stat), collapse = " "))
  if (!all(stats %in% names(CALC_MEASURES))) {
    stop("A request's statistic must be 'mean' or 'proportion'.", call. = FALSE)
  }
  if (!identical(decl$design_id, design_id(decl))) {
    stop("The declaration has changed since its design id was made.", call. = FALSE)
  }

  state <- new.env(parent = emptyenv())
  state$data <- data
  state$decl <- decl
  state$design_id <- decl$design_id
  state$requests <- stats::setNames(as.list(requests), ids)
  state$domain_ids <- unname(ids[purrr::map_lgl(requests, function(r) length(r$domain) > 0)])
  state$log <- list()
  state$source <- "agent"
  # the memo of the file's protected values and its id: the run's own when it gives one (gate_known())
  state$gate_memo <- if (is.environment(memo)) memo else new.env(parent = emptyenv())

  object <- commons::commons(
    data_sources = list(survey = commons::data_source(
      design = data.frame(design_id = state$design_id))),
    semantic_layer = do.call(commons::semantic_layer, unname(purrr::map(
      names(CALC_MEASURES), function(stat) calc_measure(state, stat)))),
    instructions = CALC_INSTRUCTIONS)
  list(commons = object, design_id = state$design_id, data_id = data_id_kept(data, state$gate_memo),
       request_ids = unname(ids), state = state)
}

# No model: the same measure the agent would call.
calc_run <- function(calc, request_id) {
  id <- as.character(unlist(request_id))
  if (length(id) != 1L || !id %in% calc$request_ids) {
    return(calc_refusal("That request id is not an approved calculation."))
  }
  stat <- as.character(unlist(calc$state$requests[[id]]$stat))
  calc$state$source <- "R"
  on.exit(calc$state$source <- "agent")
  gate_try(calc$commons$measure(CALC_MEASURES[[stat]],
                                list(request_id = id, design_id = calc$design_id)),
           "run the calculation")
}

calc_agent <- function(calc, client) {
  made <- commons::agent(client, calc$commons, mode = "trusted only", network = "none")
  if (!setequal(names(made$get_tools()), CALC_TOOLS)) {
    stop("The agent's tools are not exactly the trusted-only set.", call. = FALSE)
  }
  made
}

# Every table returned, with exact counts and where it was asked from.
calc_log <- function(calc) {
  if (!length(calc$state$log)) return(tibble::tibble())
  dplyr::bind_rows(calc$state$log)
}
