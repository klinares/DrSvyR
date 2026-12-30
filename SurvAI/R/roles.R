# roles.R: the postdoc, who proposes a survey design, and the faculty reviewer, who judges it and later
# the results. Both are ellmer chats made by make_chat(role, system_prompt), each with an explicit
# tool list: no R evaluation, no file reading or writing, no data frame tool. No streaming.
#
# Each role works in two turns on one new chat: chat() to search and check with tools, then
# chat_structured() for the reply, because chat_structured() runs no tool.
#
# What the roles read from ctx (an environment): data, dictionary (path), chunks (doc_read), store,
# requests, answers (by question id, the user's), decl, checks are recomputed here, estimates, match,
# figures, log_dir, and issues (field, problem, consequence of a DESIGN review asking for revision).
# What they add to ctx: retrieved and retrieved_faculty (passage ids searches returned), passages
# (ref, passage_id, kind, pages, show_text; never text). A model sees and cites a ref only
# (library_ref()); ctx, the declaration, the verdict and the log keep real passage ids.
#
# THE LIMITS. A cited passage id is checked to have been returned by a search, and a report chunk id
# to exist: neither shows that the text supports the claim. The model sees no respondent value from
# R, and free text is cleaned only as far as gate_text() can. Of a Match the reviewer gets the
# published figures and the results, never our values. A results review is refused when the
# estimates or the Match belong to another design, data file, set of request ids or figures. The
# estimate table carries no request_hash, so a request changed under the same id is not seen here:
# the run (E9) must void the estimates.

EST_ROLES <- c("postdoc", "faculty")   # their models are the profile's (MODEL_PROFILES, app.R)

ROLE_MAX_TOKENS <- 16000L           # thinking is charged against the same ceiling
ROLE_MAX_TOOL_CALLS <- 30L          # per chat; later calls are refused
ROLE_MAX_REPORT_CHARS <- 40000L     # a longer report reaches the faculty as its cited chunks only
ROLE_PASSAGES <- 6L
ROLE_CHUNKS <- 4L
ROLE_PROMPT_DIR <- "www/roles"
ROLE_SKILL_DIR <- "www/skills"
ROLE_SKILLS <- list(
  postdoc = c("choose-variance-estimator", "explain-then-ask", "explain-margin-of-error"),
  faculty = "review-bias-variance")
ROLE_BTW_TOOLS <- list(
  postdoc = c("btw_tool_skill", "btw_tool_docs_help_page"),
  faculty = "btw_tool_skill")
ROLE_MATCH_COLUMNS <- c("figure_id", "variable", "stat", "unit", "source", "page", "published_estimate",
                        "published_se", "variance_method", "fpc_used", "estimate_result",
                        "se_result", "refused", "also_without_clusters", "also_without_strata",
                        "also_without_fpc", "withdrawn", "reason")
ROLE_DECISIONS <- c("approve", "revise", "ask_user")
ROLE_WEIGHT_ONLY <- c("accepted", "not_accepted", "not_applicable")
ROLE_CONSEQUENCES <- c("bias", "variance", "both")
ROLE_STAGES <- c("design", "results")
ROLE_BOOK_MARK <- "[BOOK SOURCE: for your own judgement only; never quote it to the user]"
ROLE_NO_PROPOSAL <- "The postdoc gave no usable proposal."
ROLE_NO_VERDICT <- "The faculty reviewer gave no verdict. This is not an approval."
ROLE_NO_CHAT <- "No chat with the model could be set up."
ROLE_STALE <- paste("The estimates or the Match with published figures are missing, or do not belong",
                    "to the current design, data, requests and figures.")
# The answer on which each check that can be cleared rests.
ROLE_CLEARED_BY <- c(A1 = "weight_only_reason", F4 = "all_taken", C1 = "count_difference_reason")

# --- the live chats -----------------------------------------------------------

# A profile's base_url ends before /messages or /chat/completions, which is the form ellmer takes.
make_chat_live <- function(key, profile = MODEL_PROFILE) {
  if (!is.character(key) || length(key) != 1L || is.na(key) || !nzchar(key)) {
    stop("No key: paste one on Start here.", call. = FALSE)
  }
  # Resolved now, so that an unfilled profile or a refused model stops here and not inside a run.
  models <- purrr::map(rlang::set_names(EST_ROLES), function(role) profile_model(profile, role))
  function(role, system_prompt) {
    role <- match.arg(role, EST_ROLES)
    m <- models[[role]]
    profile_ellmer_chat(m, system_prompt, role_key(m, key), cache = "5m",
                        params = ellmer::params(max_tokens = ROLE_MAX_TOKENS))
  }
}

# --- small pieces -------------------------------------------------------------

role_refusal <- function(message) {
  structure(list(refused = TRUE, message = message), class = "est_refusal")
}

# One non-empty string, else NULL.
role_string <- function(x) {
  x <- unlist(x)
  if (is.character(x) && length(x) == 1L && !is.na(x) && nzchar(trimws(x))) trimws(x)
}

role_json <- function(x) {
  as.character(jsonlite::toJSON(x, auto_unbox = TRUE, null = "null", na = "null",
                                digits = NA, pretty = TRUE, force = TRUE))
}

# The category labels of the requested variables, which the gate leaves in place.
role_categories <- function(ctx) {
  named <- unlist(purrr::map(ctx$requests, function(r) {
    c(unlist(r$variable), unlist(r$by), unlist(purrr::map(r$domain, "var")))
  }))
  columns <- intersect(unique(as.character(named)), names(ctx$data))
  as.character(unlist(purrr::map(columns, function(name) {
    x <- ctx$data[[name]]
    if (inherits(x, "haven_labelled")) return(names(attr(x, "labels", exact = TRUE)))
    if (is.factor(x)) return(levels(x))
    if (is.character(x) && !gate_is_identifier(x)) return(unique(x[!is.na(x)]))
    character()
  })))
}

# Free text from the user or a model.
role_clean <- function(x, ctx, origin) {
  x <- as.character(unlist(x))
  if (!length(x)) return(character())
  identifiers <- c(ctx$decl$weight, ctx$decl$strata, ctx$decl$cluster)
  # the run's own memo of the file's values (gate_known()); a context that is not an environment has none
  if (is.environment(ctx) && is.null(ctx$gate_memo)) ctx$gate_memo <- new.env(parent = emptyenv())
  gate_text(x, ctx$data, origin = origin, keep = role_categories(ctx),
            identifiers = as.character(identifiers), memo = if (is.environment(ctx)) ctx$gate_memo)
}

role_clean_one <- function(x, ctx, origin) paste(role_clean(x, ctx, origin), collapse = " ")

# The side chat's gate (mod_chat_server(gate =)): gate_text() on what the analyst typed, and on the
# chat's FIELDS and LAST, against the data file in use and what has been named so far, proposed or
# applied. Kept besides role_clean()'s category labels: the answers the fields accept, and whole
# numbers of up to six digits (runs of seven or more are removed). A line that names a column also
# keeps that column's category labels ("Only region == North"), unless the column is the weight, a
# stratum or a cluster; so the text is cleaned line by line, the lines naming the same columns
# together. With no file, only gate_text()'s digit rule acts.
role_chat_gate <- function(text, state) {
  data <- fld_data(state)
  named <- function(id) fld_columns(fld_now(state, id))
  domain <- purrr::compact(purrr::map(as.character(unlist(fld_now(state, "domain"))),
                                      fld_parse_condition, data = data))
  asked <- list(variable = named("variable"), by = named("by"), domain = domain)
  identifiers <- c(named("weight"), named("strata"), named("cluster"))
  numbers <- unlist(regmatches(text, gregexpr("(?<![0-9])[0-9]{1,6}(?![0-9])", text, perl = TRUE)))
  answers <- unlist(purrr::map(APP_FIELDS, field_choices, state = state))
  lines <- strsplit(text, "\n", fixed = TRUE)
  flat <- unlist(lines)
  if (!length(flat)) return(text)
  columns <- purrr::map(strsplit(flat, "[^A-Za-z0-9_.]+"), function(words)
    sort(setdiff(intersect(names(data), words), identifiers)))
  same <- purrr::map_chr(columns, paste, collapse = "\n")
  clean <- unsplit(purrr::map(split(seq_along(flat), same), function(i) {
    ctx <- list(data = data, requests = list(asked, list(variable = columns[[i[1]]])))
    gate_text(flat[i], data, "user", keep = c(role_categories(ctx), answers, FLD_NOT_STATED, numbers),
              identifiers = identifiers)
  }), same)
  from <- factor(rep(seq_along(lines), lengths(lines)), levels = seq_along(lines))
  unname(purrr::map_chr(split(clean, from), paste, collapse = "\n"))
}

# --- prompts ------------------------------------------------------------------

role_skill_line <- function(name) {
  front <- frontmatter::read_front_matter(file.path(ROLE_SKILL_DIR, name, "SKILL.md"))$data
  paste0("- ", name, ": ", front$description)
}

# btw's skill tool does not name the skills, so the system prompt does.
role_system <- function(role) {
  prompt <- readLines(file.path(ROLE_PROMPT_DIR, paste0(role, ".md")), encoding = "UTF-8",
                      warn = FALSE)
  paste(c(prompt, "", "## Skills you can load with btw_tool_skill",
          purrr::map_chr(ROLE_SKILLS[[role]], role_skill_line)), collapse = "\n")
}

# A condition of a request (event or domain), its value cleaned; unchanged values keep their type.
role_condition <- function(part, ctx) {
  text <- as.character(unlist(part$value))
  cleaned <- role_clean(text, ctx, "user")
  if (!identical(cleaned, text)) part$value <- cleaned
  part
}

role_requests <- function(ctx) {
  role_json(unname(purrr::map(ctx$requests, function(r) {
    if (length(r$label)) r$label <- role_clean_one(r$label, ctx, "user")
    if (length(r$event)) r$event <- role_condition(r$event, ctx)
    if (length(r$domain)) r$domain <- purrr::map(r$domain, role_condition, ctx = ctx)
    r
  })))
}

role_answers <- function(ctx) {
  if (!length(ctx$answers)) return("(none yet)")
  role_json(purrr::map(as.list(ctx$answers), role_clean, ctx = ctx, origin = "user"))
}

# Only the three fields of a design review reach the postdoc.
role_issues_text <- function(ctx) {
  issues <- ctx$issues
  if (!length(issues) || !NROW(issues)) return(NULL)
  issues <- tibble::as_tibble(issues)[c("field", "problem", "consequence")]
  issues[] <- purrr::map(issues, role_clean, ctx = ctx, origin = "model")
  c("", "The faculty reviewer asked for a revision of the last proposal. Issues:", role_json(issues))
}

# --- the tools ----------------------------------------------------------------

# What a tool hands back when it fails: R's own error text never reaches a model.
role_tool_run <- function(expr, where) {
  out <- gate_try(expr, where)
  if (inherits(out, "est_refusal")) out$message else out
}

# Records what a search found under each passage's ref, and returns the refs in the order of found.
role_note_passages <- function(ctx, found) {
  refs <- library_ref(found$passage_id)
  seen <- tibble::tibble(ref = refs, passage_id = found$passage_id,
                         kind = store_kind(ctx$store, found$passage_id), pages = found$pages,
                         show_text = found$show_text)
  ctx$passages <- dplyr::distinct(dplyr::bind_rows(ctx$passages, seen), passage_id,
                                  .keep_all = TRUE)
  refs
}

# The real passage id of each ref a model gave; NA for one no search returned.
role_passage_ids <- function(refs, ctx) {
  as.character(ctx$passages$passage_id)[match(refs, ctx$passages$ref)]
}

# The ref of each real passage id, for text that goes to a model.
role_passage_refs <- function(ids, ctx) {
  dplyr::coalesce(as.character(ctx$passages$ref)[match(ids, ctx$passages$passage_id)],
                  "(an earlier passage)")
}

role_library_tool <- function(ctx, record) {
  ellmer::tool(
    function(query) {
      role_tool_run({
        if (is.null(ctx$store)) {
          "The library is not available."
        } else {
          found <- store_search(ctx$store, query, store_design_facts(ctx$decl), k = ROLE_PASSAGES,
                                log_dir = ctx$log_dir, role = record,
                                clean = function(x) role_clean_one(x, ctx, "model"))
          ctx[[record]] <- union(ctx[[record]], found$passage_id)
          refs <- role_note_passages(ctx, found)
          if (!nrow(found)) {
            "No passage was found."
          } else {
            kind <- ctx$passages$kind[match(refs, ctx$passages$ref)]
            paste(sprintf("passage id: %s\n%s | %s | %s%s\n%s", refs, kind, found$heading_path,
                          found$pages,
                          ifelse(found$show_text, "", paste0("\n", ROLE_BOOK_MARK)), found$text),
                  collapse = "\n\n")
          }
        }
      }, "search_library")
    },
    name = "search_library",
    description = paste("Search the survey methodology library by keywords.",
                        "Returns passages with their passage ids."),
    arguments = list(query = ellmer::type_string("What to look for, in words.")))
}

role_chunk_text <- function(chunks) {
  paste(sprintf("chunk id: %s | %s%s\n%s", chunks$chunk_id, chunks$heading,
                ifelse(is.na(chunks$page), "", paste(" | page", chunks$page)), chunks$text),
        collapse = "\n\n")
}

role_report_tool <- function(ctx) {
  ellmer::tool(
    function(query) {
      role_tool_run({
        if (is.null(ctx$chunks) || !nrow(ctx$chunks)) {
          "No technical report was uploaded."
        } else {
          found <- doc_search(ctx$chunks, query, k = ROLE_CHUNKS)
          if (nrow(found)) role_chunk_text(found) else "Nothing in the report shares a word with that."
        }
      }, "search_report")
    },
    name = "search_report",
    description = paste("Search this survey's technical report by keywords.",
                        "Returns chunks with their chunk ids."),
    arguments = list(query = ellmer::type_string("What to look for, in words.")))
}

# The dictionary's column descriptions, where the file itself has no label.
role_descriptions <- function(ctx) {
  path <- ctx$dictionary
  if (!is.character(path) || length(path) != 1L || !file.exists(path) ||
      has_metric_definitions(path)) {
    return(character())
  }
  columns <- unlist(purrr::map(unname(dictionary_load(path)$tables), "columns"), recursive = FALSE)
  columns <- purrr::keep(columns, function(x) !is.null(x$name) && !is.null(x$description))
  stats::setNames(as.character(purrr::map(columns, "description")),
                  as.character(purrr::map(columns, "name")))
}

role_columns_tool <- function(ctx) {
  ellmer::tool(
    function() {
      role_tool_run({
        columns <- gate_columns(ctx$data)
        described <- unname(role_descriptions(ctx)[columns$name])
        fill <- !nzchar(columns$label) & !is.na(described)
        columns$label[fill] <- role_clean(described[fill], ctx, "user")
        role_json(columns)
      }, "list_columns")
    },
    name = "list_columns",
    description = paste("The data file's columns: name, type, label, number missing and number of",
                        "distinct values. No values."),
    arguments = list())
}

role_design_check_tool <- function(ctx) {
  ellmer::tool(
    function(declaration) {
      role_tool_run({
        decl <- role_declaration(declaration, ctx)
        found <- design_checks(ctx$data, decl)
        counts <- intersect(decl$dropped, DECL_COUNTS)
        others <- setdiff(decl$dropped, DECL_COUNTS)
        paste(c(
          if (nrow(found)) paste(found$action, found$chat) else "The checks found nothing.",
          if (length(counts)) {
            paste0("The tool could not find these documented counts in the cited chunk, and set them ",
                   "aside: ", paste(counts, collapse = ", "), ".")
          },
          if (length(others)) {
            paste0("Set aside for lack of acceptable evidence: ", paste(others, collapse = ", "), ".")
          }), collapse = "\n")
      }, "design_check")
    },
    name = "design_check",
    description = paste("Run the tool's checks on a trial declaration. Returns messages only, never an",
                        "estimate or a standard error."),
    arguments = list(declaration = role_declaration_type(questions = FALSE)),
    convert = FALSE)
}

role_tools <- function(ctx, role) {
  own <- if (role == "postdoc") {
    list(role_library_tool(ctx, "retrieved"), role_report_tool(ctx), role_columns_tool(ctx),
         role_design_check_tool(ctx))
  } else {
    list(role_library_tool(ctx, "retrieved_faculty"), role_report_tool(ctx))
  }
  c(own, unname(do.call(btw::btw_tools, as.list(ROLE_BTW_TOOLS[[role]]))))
}

# A new chat with the role's tools. A call beyond the limit, or for another role's skill, is refused.
role_chat <- function(ctx, role, make_chat) {
  chat <- make_chat(role, role_system(role))
  chat$register_tools(role_tools(ctx, role))
  used <- new.env(parent = emptyenv())
  used$calls <- 0L
  chat$on_tool_request(function(request) {
    used$calls <- used$calls + 1L
    if (used$calls > ROLE_MAX_TOOL_CALLS) {
      ellmer::tool_reject("The limit on tool calls is reached. Answer with what you have.")
    }
    if (request@name == "btw_tool_skill" &&
        !isTRUE(request@arguments$name %in% ROLE_SKILLS[[role]])) {
      ellmer::tool_reject("That skill is not one of yours. Load one listed in your instructions.")
    }
  })
  chat
}

# Why a call failed, from the error's class and HTTP status only, never its message. NULL when the
# error is not one of the connection's.
role_call_failure <- function(e) {
  if (inherits(e, "httr2_http")) {
    status <- as.integer(httr2::resp_status(e$resp))
    if (status %in% c(401L, 403L)) {
      sprintf("The key was rejected (HTTP %d).", status)
    } else if (status == 429L) {
      "The endpoint is refusing more requests for now (HTTP 429)."
    } else {
      sprintf("The call to the model failed (HTTP %d).", status)
    }
  } else if (inherits(e, "httr2_failure")) {
    "The endpoint could not be reached, or it timed out."
  }
}

# chat() with tools, then the typed reply. Returns list(reply, failure): reply is NULL when there is
# none to use, and failure then says why if the call itself failed.
role_converse <- function(chat, task, ask, type) {
  old <- options(btw.skills.paths = normalizePath(ROLE_SKILL_DIR, winslash = "/", mustWork = FALSE))
  on.exit(options(old), add = TRUE)
  step <- function(code, otherwise) {
    tryCatch(list(reply = suppressWarnings(code), failure = NULL),
             error = function(e) list(reply = NULL, failure = role_call_failure(e) %||% otherwise))
  }
  searched <- step(chat$chat(task, echo = "none"), "The call to the model failed.")
  if (!is.null(searched$failure)) return(list(reply = NULL, failure = searched$failure))
  # An error here that is not the connection's is a reply that could not be read.
  step(chat$chat_structured(ask, type = type, echo = "none", convert = FALSE), NULL)
}

# --- the declaration ----------------------------------------------------------

# Every entry is required, with "" or an empty list for "not said": the structured output of some
# endpoints limits the number of optional entries.
role_declaration_type <- function(questions = TRUE) {
  words <- function(description) ellmer::type_array(ellmer::type_string(), description)
  counted <- function(description) {
    ellmer::type_string(paste(description, "In digits, or empty when the document does not say."))
  }
  choice <- function(description) ellmer::type_enum(DECL_ANSWER, description)
  cited <- function() words("Report chunk ids that support the value; empty when it is not filled.")
  fields <- list(
    .description = "A survey design declaration.",
    sampling = ellmer::type_enum(DECL_SAMPLING),
    weight = ellmer::type_string("The weight column, or empty."),
    weight_sums_to = ellmer::type_enum(DECL_SUMS_TO),
    strata = words("Stratum columns, stage by stage."),
    cluster = words("Cluster columns in stage order."),
    nest = ellmer::type_boolean("Do cluster codes start again inside each stratum?"),
    fpc = words("Population size columns, one per stage."),
    replicate_weights = ellmer::type_boolean(),
    variance_method = ellmer::type_enum(DECL_VARIANCE),
    documented = ellmer::type_object(
      n_cases = counted("Cases the document states."),
      n_strata = counted("Strata the document states."),
      n_clusters = counted("First-stage clusters the document states.")),
    answers = ellmer::type_object(
      all_taken = choice("Was everyone in each last-stage cluster taken?"),
      no_design_documented = choice("Does the document positively describe no strata or clusters?"),
      weight_only_reason = ellmer::type_string("Why only a weight is declared, or empty.")),
    evidence = ellmer::type_object(
      n_cases = cited(), n_strata = cited(), n_clusters = cited(), all_taken = cited(),
      no_design_documented = cited(), weight_only_reason = cited()),
    passages = words("Library passage ids relied on."),
    report_chunks = words("Report chunk ids relied on."),
    reasons = words("One short sentence per choice, naming its ids."))
  if (questions) {
    fields$questions <- ellmer::type_array(
      ellmer::type_object(id = ellmer::type_string(), explain = ellmer::type_string(),
                          ask = ellmer::type_string()),
      "What only the user can settle; empty when nothing is open.")
  }
  do.call(ellmer::type_object, fields)
}

role_questions <- function(raw, ctx) {
  asked <- purrr::map(raw, function(q) {
    q <- as.list(q)
    parts <- purrr::map(purrr::set_names(c("id", "explain", "ask")), function(n) role_string(q[[n]]))
    if (length(purrr::compact(parts)) == 3L) {
      purrr::map(parts, role_clean_one, ctx = ctx, origin = "model")
    }
  })
  unname(purrr::compact(asked))
}

# The proposer's fields as R accepts them: "user" as evidence and a reason for a count difference
# are taken from ctx$answers only, then decl_verify() looks each count up in its chunk.
role_declaration <- function(raw, ctx) {
  raw <- as.list(raw)
  ids <- role_passage_ids(decl_names(raw$passages), ctx)
  raw$passages <- ids[!is.na(ids)]
  given <- as.list(ctx$answers)
  documented <- as.list(raw$documented)
  answers <- as.list(raw$answers)
  evidence <- purrr::map(as.list(raw$evidence), function(x) setdiff(decl_names(x), "user"))
  stripped <- if (!is.null(role_string(answers$count_difference_reason))) "count_difference_reason"
  answers$count_difference_reason <- NULL
  evidence$count_difference_reason <- NULL
  reason <- role_string(answers$weight_only_reason)
  answers$weight_only_reason <- if (!is.null(reason)) role_clean_one(reason, ctx, "model")

  counts <- purrr::keep(DECL_COUNTS, function(n) !is.na(decl_count(given[[n]])))
  choices <- purrr::keep(DECL_CHOICES, function(n) {
    isTRUE(tolower(role_string(given[[n]])) %in% c("yes", "no"))
  })
  reasons <- purrr::keep(DECL_REASONS, function(n) !is.null(role_string(given[[n]])))
  documented[counts] <- given[counts]
  answers[choices] <- purrr::map(given[choices], function(x) tolower(role_string(x)))
  answers[reasons] <- purrr::map(given[reasons], role_string)
  evidence[c(counts, choices, reasons)] <- rep(list("user"), length(c(counts, choices, reasons)))

  # Entries the reply left out keep decl_new()'s defaults.
  plain <- purrr::compact(raw[c("sampling", "weight", "weight_sums_to", "strata", "cluster", "nest",
                                "fpc", "replicate_weights", "variance_method", "passages",
                                "report_chunks")])
  decl <- do.call(decl_new, c(plain, list(
    documented = documented[intersect(names(documented), DECL_COUNTS)],
    answers = answers[intersect(names(answers), c(DECL_CHOICES, DECL_REASONS))],
    evidence = evidence[intersect(names(evidence), c(DECL_COUNTS, DECL_CHOICES, DECL_REASONS))],
    reasons = role_clean(raw$reasons, ctx, "model"),
    questions = role_questions(raw$questions, ctx))))
  decl <- decl_verify(decl, ctx$chunks)
  decl$dropped <- union(decl$dropped, stripped)
  decl
}

# NULL, or why the proposal's citations are not accepted.
role_citation_problem <- function(raw, ctx) {
  passages <- decl_names(raw$passages)
  chunks <- unique(c(decl_names(raw$report_chunks),
                     setdiff(decl_names(unlist(raw$evidence)), "user")))
  if (!length(passages) && !length(chunks)) {
    return("The proposal was rejected: it cites no library passage and no report chunk.")
  }
  ids <- role_passage_ids(passages, ctx)
  if (anyNA(ids) || !all(ids %in% ctx$retrieved)) {
    return("The proposal was rejected: it cites a library passage that no search returned.")
  }
  if (!all(chunks %in% ctx$chunks$chunk_id)) {
    return("The proposal was rejected: it cites a report chunk that does not exist.")
  }
  NULL
}

# An answer settles its matter: a model otherwise asks the same thing again under another id.
ROLE_ANSWERED <- paste("An answer settles its matter. Keep to it, and do not ask about the same matter again,",
                       "under that id or another. A doubt that remains goes in reasons, starting \"For faculty:\".")

# What is known of the survey (the file's name, the description and the analyst's words, cleaned
# when the run was made) and R's candidate columns.
role_survey <- function(ctx) {
  c("", "ABOUT THE SURVEY", if (length(ctx$about)) ctx$about else "(nothing is said)",
    "Search the library for this survey by name.",
    if (is.null(ctx$chunks) || !nrow(ctx$chunks)) {
      "There is no technical report: search the library also for what to do when the design is not documented."
    },
    "", "CANDIDATE COLUMNS FOUND IN THE FILE", design_find_text(ctx$data),
    # R's own comparison of the report with the file: the file's name is in ctx$about, cleaned
    report_against_file(ctx$data, ctx$chunks, paste(grep("^File:", ctx$about, value = TRUE), collapse = " ")))
}

# A declaration (decl_new, passed through decl_verify), or an "est_refusal".
role_postdoc <- function(ctx, make_chat) {
  task <- paste(c(
    "Propose the survey design declaration for these estimates.",
    "", "Requests:", role_requests(ctx),
    "", "The user's answers so far, by question id:", role_answers(ctx),
    ROLE_ANSWERED,
    role_issues_text(ctx),
    role_survey(ctx),
    "", "Load your skill, search the report and the library, and run design_check before you finish."),
    collapse = "\n")
  chat <- tryCatch(role_chat(ctx, "postdoc", make_chat), error = function(e) NULL)
  if (is.null(chat)) return(role_refusal(paste(ROLE_NO_PROPOSAL, ROLE_NO_CHAT)))
  said <- role_converse(chat, task, "Now give the declaration in the fields asked for.",
                        role_declaration_type())
  raw <- said$reply
  if (!is.list(raw) || is.null(raw$sampling)) {
    return(role_refusal(paste(c(ROLE_NO_PROPOSAL, said$failure), collapse = " ")))
  }
  tryCatch({
    problem <- role_citation_problem(raw, ctx)
    if (is.null(problem)) role_declaration(raw, ctx) else role_refusal(problem)
  }, error = function(e) role_refusal(ROLE_NO_PROPOSAL))
}

# --- the faculty --------------------------------------------------------------

role_verdict_type <- function() {
  ellmer::type_object(
    "The reviewer's verdict.",
    decision = ellmer::type_enum(ROLE_DECISIONS),
    bias = ellmer::type_string("What the choices do to bias."),
    variance = ellmer::type_string("What they do to variance, and whether the margin is honest."),
    weight_only = ellmer::type_enum(ROLE_WEIGHT_ONLY),
    issues = ellmer::type_array(
      ellmer::type_object(field = ellmer::type_string(), problem = ellmer::type_string(),
                          consequence = ellmer::type_enum(ROLE_CONSEQUENCES)),
      "One entry per problem; empty when there is none."),
    cited = ellmer::type_array(ellmer::type_string(), "Chunk and passage ids relied on."))
}

role_declaration_shown <- function(ctx) {
  decl <- ctx$decl
  answers <- decl$answers
  for_user <- function(n) "user" %in% decl$evidence[[n]]
  texts <- intersect(DECL_REASONS, names(answers))
  answers[texts] <- purrr::map(texts, function(n) {
    role_clean_one(answers[[n]], ctx, if (for_user(n)) "user" else "model")
  })
  decl$answers <- answers
  decl$reasons <- as.list(role_clean(decl$reasons, ctx, "model"))
  decl$passages <- role_passage_refs(decl$passages, ctx)
  role_json(decl[setdiff(names(decl), "questions")])
}

role_findings <- function(ctx) {
  found <- design_checks(ctx$data, ctx$decl)
  basis <- purrr::map2_chr(found$check, found$action, function(check, action) {
    if (action != "CLEARED") return("")
    cited <- ctx$decl$evidence[[ROLE_CLEARED_BY[[check]]]]
    if ("user" %in% cited) return(" Cleared on the user's answer.")
    paste0(" Cleared on the postdoc's citation of report chunk ",
           paste(intersect(cited, ctx$chunks$chunk_id), collapse = ", "),
           "; the tool has not checked that the chunk supports it.")
  })
  c(if (nrow(found)) paste0(found$action, " ", found$chat, basis) else "The checks found nothing.",
    if (length(ctx$decl$dropped)) {
      paste0("Set aside because no acceptable evidence held them: ",
             paste(ctx$decl$dropped, collapse = ", "), ".")
    })
}

role_document <- function(ctx) {
  chunks <- ctx$chunks
  if (is.null(chunks) || !nrow(chunks)) return("No technical report was uploaded.")
  if (sum(nchar(chunks$text)) <= ROLE_MAX_REPORT_CHARS) return(role_chunk_text(chunks))
  cited <- c(ctx$decl$report_chunks, unlist(ctx$decl$evidence))
  listed <- sprintf("%s | %s%s", chunks$chunk_id, chunks$heading,
                    ifelse(is.na(chunks$page), "", paste(" | page", chunks$page)))
  c("The report is long. Every chunk is listed first: id, heading, page.",
    paste(listed, collapse = "\n"),
    "", "The text of the chunks the proposal cites follows. Search for the rest.",
    role_chunk_text(chunks[chunks$chunk_id %in% cited, ]))
}

role_estimates <- function(ctx) {
  with_domain <- purrr::keep(ctx$requests, function(r) length(r$domain) > 0)
  shown <- gate_estimates(ctx$estimates, as.character(purrr::map(with_domain, "id")))
  shown$label <- role_clean(shown$label, ctx, "user")
  role_json(shown)
}

# A published figure as typed, only when it reads as a number: match_figures() keeps free text. A
# run of 7 or more digits is withheld too, as gate_text() does.
role_printed <- function(x) {
  if (!length(x)) return(character())
  x <- as.character(x)
  number <- !is.na(match_parse(x)$value) & !grepl("[0-9]{7,}", x)
  x[!number & !is.na(x) & nzchar(x)] <- "(not a number)"
  x
}

# Match as a model may see it: the status, page 19's sentence, the published figures, the group each
# one is about and whether it was reproduced. None of our own values are passed, so none the report
# rules hold back can get out.
role_match <- function(ctx) {
  if (is.null(ctx$match)) return("No Match was run.")
  table <- as.data.frame(ctx$match)
  table <- table[intersect(ROLE_MATCH_COLUMNS, names(table))]
  free <- intersect(c("figure_id", "source", "page"), names(table))
  table[free] <- purrr::map(table[free], role_clean, ctx = ctx, origin = "user")
  printed <- intersect(c("published_estimate", "published_se"), names(table))
  table[printed] <- purrr::map(table[printed], role_printed)
  # One row per typed figure, in the same order.
  requests <- attr(ctx$match, "figures")$request
  if (nrow(table) && length(requests) == nrow(table)) {
    table$event <- purrr::map(requests, function(r) {
      if (length(r$event)) role_condition(r$event, ctx)
    })
    table$domain <- purrr::map(requests, function(r) {
      purrr::map(as.list(r$domain), role_condition, ctx = ctx)
    })
  }
  sentence <- tryCatch(match_sentence(ctx$match, ctx$attempts), error = function(e) NULL)
  c(paste("status:", attr(ctx$match, "status") %||% "not stated"), sentence, role_json(table))
}

# design_contrast() keeps df on a held row, and df gives away the size of a small group, so every
# number of a held group is removed here.
role_contrast_gate <- function(contrast, ctx, id) {
  estimates <- ctx$estimates
  held <- c(contrast$group[grepl("held back", contrast$note, fixed = TRUE)],
            estimates$group[estimates$request_id == id &
                              !estimates$status %in% c("shown", "review")])
  numbers <- intersect(c("estimate", "se", "df", "se_ratio"), names(contrast))
  contrast[numbers] <- purrr::map(contrast[numbers], function(x) replace(x, contrast$group %in% held, NA))
  contrast
}

role_contrast <- function(ctx) {
  tables <- purrr::map(unname(ctx$requests), function(request) {
    out <- gate_try(design_contrast(ctx$data, ctx$decl, request), "design_contrast")
    c(paste("request", request$id),
      if (inherits(out, "est_refusal")) {
        out$message
      } else {
        role_json(role_contrast_gate(out, ctx, as.character(unlist(request$id))))
      })
  })
  c(CONTRAST_WARNING, "DESIGN CONTRAST TABLE", unlist(tables))
}

# TRUE when the estimates and the Match are those of the design, data, requests and figures that
# the verdict will be stamped with.
role_results_current <- function(ctx, stamp) {
  estimates <- ctx$estimates
  ids <- purrr::map_chr(unname(ctx$requests), function(r) as.character(unlist(r$id))[1])
  isTRUE(NROW(estimates) > 0 &&
           identical(unique(as.character(estimates$design_id)), stamp$design_id) &&
           identical(unique(as.character(estimates$data_id)), stamp$data_id) &&
           setequal(estimates$request_id, ids) &&
           !is.null(ctx$match) &&
           identical(attr(ctx$match, "design_id"), stamp$design_id) &&
           identical(attr(ctx$match, "data_id"), stamp$data_id) &&
           identical(attr(ctx$match, "match_id"), stamp$match_id))
}

role_review_task <- function(ctx, stage) {
  paste(c(
    paste0("Review at stage \"", stage, "\"."),
    "", "REQUESTS", role_requests(ctx),
    "", paste("DECLARATION. For a count citing a report chunk, the tool checked that the chunk holds the",
              "number; for the other answers, only that the cited chunk exists. Evidence",
              "\"user\" is the user's own word."),
    role_declaration_shown(ctx),
    "", "FINDINGS OF THE CHECKS", role_findings(ctx),
    role_survey(ctx),
    "", "TECHNICAL REPORT", role_document(ctx),
    if (stage == "results") {
      c("", "ESTIMATES", role_estimates(ctx),
        "", "MATCH WITH PUBLISHED FIGURES", role_match(ctx),
        "", role_contrast(ctx))
    },
    "", "Load your skill, check claims with your searches, then decide."), collapse = "\n")
}

# NULL unless the reply has every field in its allowed form.
role_verdict_read <- function(raw, ctx) {
  if (!is.list(raw)) return(NULL)
  decision <- role_string(raw$decision)
  weight_only <- role_string(raw$weight_only)
  bias <- role_string(raw$bias)
  variance <- role_string(raw$variance)
  issue_ok <- function(x) {
    is.list(x) && !is.null(role_string(x$field)) && !is.null(role_string(x$problem)) &&
      isTRUE(role_string(x$consequence) %in% ROLE_CONSEQUENCES)
  }
  if (!isTRUE(decision %in% ROLE_DECISIONS) || !isTRUE(weight_only %in% ROLE_WEIGHT_ONLY) ||
      is.null(bias) || is.null(variance) || !all(c("issues", "cited") %in% names(raw)) ||
      !(is.list(raw$issues) || !length(raw$issues)) ||
      !all(purrr::map_lgl(raw$issues, issue_ok))) {
    return(NULL)
  }
  text <- function(name) {
    role_clean(purrr::map_chr(raw$issues, function(x) role_string(x[[name]])), ctx, "model")
  }
  cited <- decl_names(raw$cited)
  # A passage is cited by its ref and kept by its real id.
  real <- role_passage_ids(cited, ctx)
  passage <- !is.na(real) & real %in% c(ctx$retrieved, ctx$retrieved_faculty)
  known <- cited %in% ctx$chunks$chunk_id | passage
  list(decision = decision, bias = role_clean_one(bias, ctx, "model"),
       variance = role_clean_one(variance, ctx, "model"), weight_only = weight_only,
       issues = tibble::tibble(field = text("field"), problem = text("problem"),
                               consequence = text("consequence")),
       cited = dplyr::if_else(passage, real, cited)[known], cited_unverified = sum(!known))
}

role_no_verdict <- function(why = NULL) {
  list(decision = "no_verdict", bias = "", variance = "", weight_only = "not_applicable",
       issues = tibble::tibble(field = character(), problem = character(),
                               consequence = character()),
       cited = character(), cited_unverified = 0L,
       note = paste(c(ROLE_NO_VERDICT, why), collapse = " "))
}

# The verdict, stamped by R with what it was given to judge. A missing or malformed reply, a
# stamp R cannot make, or results that do not belong to that stamp give decision "no_verdict"; in
# the last case the model is not called.
role_faculty <- function(ctx, stage, make_chat) {
  stage <- match.arg(stage, ROLE_STAGES)
  results <- stage == "results"
  stamp <- tryCatch({
    list(design_id = ctx$decl$design_id, data_id = data_id(ctx$data),
         request_hash = if (results) request_hash(ctx$requests) else NA_character_,
         match_id = if (results) {
           match_id(ctx$figures, ctx$figures_choice %||% "did_not_look")
         } else {
           NA_character_
         })
  }, error = function(e) NULL)
  chat <- tryCatch(role_chat(ctx, "faculty", make_chat), error = function(e) NULL)
  reviewer <- if (is.null(chat)) NA_character_ else chat$get_model()
  stale <- results && !isTRUE(tryCatch(role_results_current(ctx, stamp), error = function(e) FALSE))
  ready <- !is.null(chat) && !is.null(stamp$design_id) && !stale
  task <- if (ready) tryCatch(role_review_task(ctx, stage), error = function(e) NULL)
  said <- if (!is.null(task)) {
    role_converse(chat, task, "Now give the verdict in the fields asked for.", role_verdict_type())
  }
  why <- if (is.null(chat)) ROLE_NO_CHAT else if (stale) ROLE_STALE else said$failure
  verdict <- tryCatch(role_verdict_read(said$reply, ctx), error = function(e) NULL) %||%
    role_no_verdict(why)
  c(verdict, list(stage = stage),
    stamp %||% list(design_id = NA_character_, data_id = NA_character_,
                    request_hash = NA_character_, match_id = NA_character_),
    list(reviewer = reviewer, at = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")))
}

# --- the goal -------------------------------------------------------------------
# What the analyst said they want, mapped to columns of the file. The reader only picks and
# explains: R sets the statistic and the event unless the words ask otherwise, and the analyst
# approves. It runs on the postdoc's model.

ROLE_GOAL_COLUMNS <- 10L       # columns read_categories() reads at once
ROLE_GOAL_CATEGORIES <- 30L    # more answers than this are not a codebook

# The codebook labels of one column. Never an identifier, a design column or a text value.
role_codebook <- function(data, name) {
  x <- data[[name]]
  if (is.null(x)) return("there is no such column")
  said <- tolower(c(name, find_label(x)))
  if (any(grepl(paste(FIND_PATTERNS, collapse = "|"), said, perl = TRUE))) {
    return("a design column, not read")
  }
  labels <- if (inherits(x, "haven_labelled")) {
    names(attr(x, "labels", exact = TRUE))
  } else if (is.factor(x)) {
    levels(x)
  }
  if (gate_is_identifier(x) || (is.factor(x) && nlevels(x) > length(x) / 2)) {
    return("an identifier, not read")
  }
  if (!length(labels)) return("no category labels")
  if (length(labels) > ROLE_GOAL_CATEGORIES) return("too many answers to read")
  paste(labels, collapse = " | ")
}

role_categories_tool <- function(ctx) {
  ellmer::tool(
    function(columns) {
      role_tool_run({
        asked <- utils::head(as.character(unlist(columns)), ROLE_GOAL_COLUMNS)
        paste(paste0(asked, ": ", purrr::map_chr(asked, role_codebook, data = ctx$data)), collapse = "\n")
      }, "read_categories")
    },
    name = "read_categories",
    description = paste("The codebook's category labels of up to ten columns. No values, and nothing of",
                        "identifier or design columns."),
    arguments = list(columns = ellmer::type_array(ellmer::type_string(), "Column names.")))
}

role_goal_type <- function() {
  words <- function(description) ellmer::type_array(ellmer::type_string(), description)
  ellmer::type_object(
    columns = words("Names of the columns to estimate, as list_columns gives them."),
    stat = ellmer::type_enum(c(FLD_STATS, ""), "Empty unless the words ask for a mean or a proportion."),
    event = ellmer::type_string("Empty unless the words name the answer that counts."),
    by = ellmer::type_string("The column to break the estimates down by, or empty."),
    domain = words("Who the estimate is about, as 'column operator value'; empty for everyone."),
    reasons = words("One short sentence for each column, in the same order: why it matches the words."),
    question = ellmer::type_string("Empty unless the words cannot be mapped to columns."))
}

# list(columns, stat, event, by, domain, reasons, question), list(columns, none = TRUE) when the words
# name nothing to estimate, or NULL when there is none to use.
role_goal <- function(data, words, make_chat) {
  ctx <- list(data = data, dictionary = NULL, decl = NULL, requests = NULL)
  tryCatch({
    prompt <- readLines(file.path(ROLE_PROMPT_DIR, "goal.md"), encoding = "UTF-8", warn = FALSE)
    chat <- make_chat("postdoc", paste(prompt, collapse = "\n"))
    chat$register_tools(list(role_columns_tool(ctx), role_categories_tool(ctx)))
    used <- new.env(parent = emptyenv())
    used$calls <- 0L
    chat$on_tool_request(function(request) {
      used$calls <- used$calls + 1L
      if (used$calls > ROLE_MAX_TOOL_CALLS) {
        ellmer::tool_reject("The limit on tool calls is reached. Answer with what you have.")
      }
    })
    task <- paste(c("Map the analyst's words to columns of the data file.", "", "THE ANALYST'S WORDS", words),
                  collapse = "\n")
    role_goal_read(role_converse(chat, task, "Now give the answer in the fields asked for.",
                                 role_goal_type())$reply, ctx)
  }, error = function(e) NULL)
}

# The reply, kept to what the file holds; a model's words are cleaned.
role_goal_read <- function(raw, ctx) {
  if (!is.list(raw)) return(NULL)
  named <- as.character(unlist(raw$columns))
  reasons <- as.character(unlist(raw$reasons))
  keep <- which(named %in% names(ctx$data) & !duplicated(named))
  # A text column that identifies records is dropped, as the field's own check refuses it. A whole
  # number with many values (a score, an age) is kept.
  keep <- keep[!purrr::map_lgl(named[keep], function(name) {
    gate_is_text(ctx$data[[name]]) && gate_is_identifier(ctx$data[[name]])
  })]
  by <- setdiff(role_string(raw$by), named[keep])
  by <- if (length(by)) by
  question <- role_string(raw$question)
  # A reply that names no column and asks nothing: the words were not about estimating.
  if (!length(named) && is.null(question)) return(list(columns = character(), none = TRUE))
  if (!length(keep) && is.null(question)) return(NULL)
  list(columns = named[keep],
       stat = role_string(raw$stat), event = role_string(raw$event),
       by = if (!is.null(by) && by %in% names(ctx$data)) by,
       domain = as.character(unlist(raw$domain)),
       reasons = purrr::map_chr(keep, function(i) {
         if (i > length(reasons)) "" else role_clean_one(reasons[i], ctx, "model")
       }),
       question = if (!length(keep)) role_clean_one(question, ctx, "model"))
}
