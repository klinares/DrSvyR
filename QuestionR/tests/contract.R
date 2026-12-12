# contract.R: the DrSvyR contract test (template/manager/DESIGN.md, section 6).
#   A shared file: the same bytes in template/ and in every tool. Tests are not
#   deployed, so template/ is always beside the tool when this runs.
#   source("tests/contract.R"); contract_run(".")   from inside a tool's folder.
#   contract_check() returns one row per rule: rule, ok, detail. No model is
#   called: the chat is driven with a stub.
#
# ITS ONE LIMIT. The test cannot prove that a tool's computing code uses only
#   applied values: a tool could keep its own copy of an input and compute from
#   it. Rule 6 catches state$fields being read or written outside the shared
#   files, and drives the shared path; no more. So at every conversion of a tool
#   the manager reads the tool's computing code for this.

CONTRACT_SHARED <- c("R/shell.R", "R/fields.R", "R/chat.R", "R/llm.R", "R/report.R",
                     "www/drsvyr.css", "www/reflexes/interviewer.md", "tests/contract.R")
CONTRACT_RULES <- c(
  "1" = "the shared files are the template's, byte for byte",
  "2" = "the page is app_shell() with three pages: Start here, the tool's own tab, Methodology",
  "3" = "Start here is start_page(), with the tool's text inside its limits",
  "4" = "no page_navbar() and no Confirm button outside the shared files",
  "5" = "the tool's own styles are one file, www/<tool>.css, scoped to its own tab",
  "6" = "every field has ask, check and gated, and a gated field is not applied without Confirm",
  "7" = "a chat set whose value fails its check, or is not the analyst's own words on a verbatim field, is not applied",
  "8" = "Methodology is the last page and is method_ui()",
  "9" = "the chat is mod_chat_ui() from the shared file, with one append behind md_text(), and no tool file draws or appends to a chat",
  "10" = "a message the tool's own turn takes is not sent to the interviewer, and one it leaves is, once; with no own turn the interviewer answers",
  "11" = "what a tool's R says through chat_tell(), and its suggestions, reach the chat escaped, through the one append",
  "12" = "text sent by pressing a suggestion, or by chat_send(), is not the analyst's own words, trimmed or not: the verbatim check does not count it",
  "13" = "on a gated field, a proposal over a confirmed value leaves the confirmed value applied until Confirm, and a refused Confirm leaves it too; on one with holds = FALSE, the proposal takes it out of use until Confirm")

# ---- reading a tool --------------------------------------------------------------------

# The name of a call's function, without a pkg:: prefix.
call_name <- function(x) {
  if (!is.call(x)) return("")
  f = x[[1]]
  if (is.call(f) && is.symbol(f[[1]]) && as.character(f[[1]]) %in% c("::", ":::")) return(as.character(f[[3]]))
  if (is.symbol(f)) as.character(f) else ""
}

# Every call in an expression, depth first.
all_calls <- function(x) {
  if (is.call(x)) c(list(x), unlist(purrr::map(as.list(x)[-1], all_calls), recursive = FALSE))
  else if (is.expression(x) || is.list(x)) unlist(purrr::map(as.list(x), all_calls), recursive = FALSE)
  else list()
}

find_calls <- function(x, name) purrr::keep(all_calls(x), function(cl) call_name(cl) %in% name)

# An argument of a call, by name or else by position among the unnamed ones.
call_arg <- function(cl, name, pos) {
  a = as.list(cl)[-1]
  nm = names(a) %||% rep("", length(a))
  if (nzchar(name) && name %in% nm) return(a[[which(nm == name)[1]]])
  un = a[!nzchar(nm)]
  if (length(un) >= pos) un[[pos]]
}

# The tool's code in an environment of its own: R/ sourced in, and app.R's
#   top-level assignments (settings and new_state) evaluated, except ui and
#   server. The packages app.R attaches with library() are attached first, as
#   the app has them. The working directory is the tool's while it loads.
contract_load <- function(dir) {
  dir = normalizePath(dir, winslash = "/")
  env = new.env(parent = globalenv())
  old = setwd(dir)
  on.exit(setwd(old), add = TRUE)
  purrr::walk(sort(list.files("R", "[.]R$", full.names = TRUE)), function(f) sys.source(f, envir = env))
  app = parse("app.R", keep.source = FALSE)
  purrr::walk(purrr::keep(as.list(app), function(e) call_name(e) == "library"), function(e)
    suppressPackageStartupMessages(eval(e, globalenv())))
  purrr::walk(as.list(app), function(e)
    if (call_name(e) %in% c("<-", "=") && is.symbol(e[[2]]) && !as.character(e[[2]]) %in% c("ui", "server"))
      eval(e, env))
  # The drivers below run inside the tool's environment, so they use the tool's
  #   own copies of field_set() and the rest, not whatever is loaded globally.
  purrr::walk(c("passing_value", "fill_needs", "other_passing_value"), function(nm) {
    fn = get(nm, mode = "function")
    environment(fn) = env
    assign(nm, fn, envir = env)
  })
  list(env = env, app = app, dir = dir)
}

# The tool's own code files: app.R and every R/ file that is not shared.
tool_files <- function(dir)
  c(file.path(dir, "app.R"),
    setdiff(list.files(file.path(dir, "R"), "[.]R$", full.names = TRUE), file.path(dir, CONTRACT_SHARED)))

# The pages handed to app_shell() in app.R's ui, or a reason there are none.
contract_pages <- function(app) {
  ui = purrr::detect(as.list(app), function(e) call_name(e) %in% c("<-", "=") && identical(as.character(e[[2]]), "ui"))
  if (is.null(ui)) return("app.R has no ui.")
  shell = find_calls(ui[[3]], "app_shell")
  if (!length(shell)) return("ui is not built by app_shell().")
  pages = call_arg(shell[[1]], "pages", 7)
  if (!identical(call_name(pages), "list")) return("app_shell()'s pages is not a list(...) of nav_panel()s.")
  p = as.list(pages)[-1]
  if (!all(purrr::map_chr(p, call_name) == "nav_panel")) return("A page is not a nav_panel().")
  p
}

page_title <- function(p, env) as.character(eval(call_arg(p, "title", 1), env))[1]

# ---- the rules ---------------------------------------------------------------------------

rule_1 <- function(dir, template_dir) {
  bad = purrr::keep(CONTRACT_SHARED, function(f) {
    a = file.path(dir, f); b = file.path(template_dir, f)
    !file.exists(a) || !file.exists(b) || !identical(unname(tools::md5sum(a)), unname(tools::md5sum(b)))
  })
  if (length(bad)) paste("Differs from template/ or is missing:", paste(bad, collapse = ", "))
}

rule_2 <- function(t) {
  p = contract_pages(t$app)
  if (is.character(p)) return(p)
  titles = purrr::map_chr(p, page_title, env = t$env)
  if (length(p) != 3L) return(paste0("There are ", length(p), " pages (", paste(titles, collapse = ", "), "); there must be three."))
  if (!identical(titles[1], "Start here") || titles[2] %in% c("Start here", "Methodology") || !identical(titles[3], "Methodology"))
    return(paste("The pages are", paste(titles, collapse = ", "), "- not Start here, the tool's own tab, Methodology."))
}

rule_3 <- function(t) {
  p = contract_pages(t$app)
  if (is.character(p)) return(p)
  sp = call_arg(p[[1]], "", 2)
  if (!identical(call_name(sp), "start_page")) return("Start here is not start_page().")
  what = eval(call_arg(sp, "what", 1), t$env)
  steps = eval(call_arg(sp, "steps", 2), t$env)
  sentences = purrr::map_int(steps, function(s) sum(gregexpr("[.!?](\\s|$)", s)[[1]] > 0))
  c(if (t$env$start_words(what) > t$env$START_WHAT_MAX_WORDS)
      paste0("'What this tool does' is ", t$env$start_words(what), " words; the limit is ", t$env$START_WHAT_MAX_WORDS, "."),
    if (length(steps) != t$env$START_STEPS) paste0("'Using the tool' has ", length(steps), " steps; it must have ", t$env$START_STEPS, "."),
    if (any(sentences != 1L)) "Each step of 'Using the tool' must be one sentence.")
}

rule_4 <- function(t) {
  draws = c("actionButton", "actionLink", "button", "input_task_button")
  found = purrr::map(tool_files(t$dir), function(f) {
    calls = all_calls(parse(f, keep.source = FALSE))
    nav = purrr::keep(calls, function(cl) call_name(cl) == "page_navbar")
    conf = purrr::keep(calls, function(cl)
      call_name(cl) == "confirm_button" ||
        (call_name(cl) %in% draws && any(grepl("confirm", unlist(purrr::keep(as.list(cl)[-1], is.character)), ignore.case = TRUE))))
    c(if (length(nav)) paste0(basename(f), " calls page_navbar()"),
      if (length(conf)) paste0(basename(f), " draws a Confirm button"))
  })
  unlist(found)
}

rule_5 <- function(t) {
  tool = t$env$APP_TOOL %||% basename(t$dir)
  css = setdiff(list.files(file.path(t$dir, "www"), "[.]css$", recursive = TRUE), "drsvyr.css")
  own = paste0(tool, ".css")
  scope = paste0(".app-tool-", tool)
  shared = "app-banner|navbar|app-chat|sidebar|ws-chat|ws-msg|app-start|app-method|app-name|app-tagline"
  sel_problems = if (own %in% css) local({
    txt = gsub("(?s)/\\*.*?\\*/", "", paste(readLines(file.path(t$dir, "www", own), warn = FALSE), collapse = "\n"), perl = TRUE)
    sels = trimws(unlist(strsplit(regmatches(txt, gregexpr("[^{}]+(?=\\{)", txt, perl = TRUE))[[1]], ",")))
    sels = sels[nzchar(sels) & !startsWith(sels, "@")]
    c(paste0("Not scoped under ", scope, ": ", sels[!grepl(paste0("^\\", scope, "($|[ .:>\\[])"), sels)], recycle0 = TRUE),
      paste0("Restyles a shared part: ", sels[grepl(shared, sels)], recycle0 = TRUE))
  })
  inline = purrr::keep(tool_files(t$dir), function(f)
    length(find_calls(parse(f, keep.source = FALSE), c("style", "includeCSS"))) > 0)
  c(paste0("A stylesheet other than ", own, ": ", setdiff(css, own), recycle0 = TRUE),
    sel_problems,
    paste0(basename(inline), " adds styles in R (tags$style or includeCSS)", recycle0 = TRUE))
}

# A value that passes a field's check, if one can be found: the field's own
#   example, else each allowed value in turn, or a short text or a number. NULL
#   if none passes. A field's prepare runs first: it computes what its check
#   needs from the values already applied.
passing_value <- function(f, state) {
  if (is.function(f$prepare)) f$prepare(state)
  if (is.function(f$example)) {
    v = f$example(state)
    return(if (!is.null(v) && !length(field_check(f, v, state))) v)
  }
  cand = switch(f$type, text = list("A test value of several words."), number = list(1),
                map = list(), columns = purrr::map(field_choices(f, state), function(x) x),
                purrr::map(field_choices(f, state), function(x) x))
  purrr::detect(cand, function(v) !length(field_check(f, v, state)))
}

# Applies every field a field needs, recursively, with passing values.
fill_needs <- function(f, fields, state) purrr::walk(unlist(f$needs), function(n) {
  g = field_by_id(fields, n)
  fill_needs(g, fields, state)
  if (is.null(field_value(state, n))) {
    v = passing_value(g, state)
    if (!is.null(v)) { field_set(state, fields, n, v, by = "analyst"); field_confirm(state, fields, n) }
  }
})

rule_6 <- function(t) {
  e = t$env
  fields = e$APP_FIELDS
  if (is.null(fields)) return("There is no APP_FIELDS.")
  p = e$fields_problems(fields)
  if (length(p)) return(p)
  direct = purrr::keep(setdiff(tool_files(t$dir), file.path(t$dir, "app.R")), function(f)
    any(grepl("state\\$fields", readLines(f, warn = FALSE))))
  gated = purrr::keep(fields, function(f) isTRUE(f$gated))
  drive = NULL
  shiny::testServer(e$mod_fields_server, args = list(state = e$new_state(), fields = fields), {
    drive <<- purrr::map(gated, function(g) {
      e$fill_needs(g, fields, state)
      v = e$passing_value(g, state)
      if (is.null(v)) return(paste0("No value passes '", g$id, "''s check, so its gate could not be driven."))
      # Proposed as the chat, unless the field has a chat_check (what the chat may
      #   not fill unasked) or holds the analyst's own words (the chat cannot set
      #   words nobody typed): the gate is the same for either, and is what is driven.
      e$field_set(state, fields, g$id, v, by = if (is.function(g$chat_check) || e$field_verbatim(g)) "analyst" else "chat")
      before = e$field_value(state, g$id)
      do.call(session$setInputs, rlang::set_names(list(1), paste0("confirm_", g$id)))
      c(if (!is.null(before)) paste0("'", g$id, "' is gated but was applied before Confirm."),
        if (is.null(e$field_value(state, g$id))) paste0("Pressing Confirm did not apply '", g$id, "'."))
    })
  })
  c(paste0(basename(direct), " reads or writes state$fields directly; use field_value() and field_set()", recycle0 = TRUE),
    unlist(drive))
}

# Drives the chat with a stub that always sets value on field f, after the
#   analyst writes message. Returns what is wrong, or NULL.
chat_set_refused <- function(e, fields, f, value, message, why) {
  calls = 0L
  stub = function(prompt, system_prompt) {
    calls <<- calls + 1L
    list(type = "set", text = "Setting it.", field = f$id, value = value)
  }
  out = NULL
  shiny::testServer(e$mod_chat_server,
                    args = list(state = e$new_state(), fields = fields, facts = function(s) "", ask = stub), {
    e$fill_needs(f, fields, state)
    before = e$field_slot(state, f$id)
    session$setInputs(chat_user_input = message)
    after = e$field_slot(state, f$id)
    out <<- c(if (!identical(before$value, after$value) || !identical(before$status, after$status))
                paste0("A set ", why, " on '", f$id, "' was written."),
              if (calls != 2L) paste0("A refused set should go back to the model once; it was asked ", calls, " times."))
  })
  out
}

rule_7 <- function(t) {
  e = t$env
  fields = e$APP_FIELDS
  f = purrr::detect(fields, function(f) f$type %in% c("choice", "column", "columns"))
  v = purrr::detect(fields, function(f) e$field_verbatim(f))
  c(if (!is.null(f)) chat_set_refused(e, fields, f, "__not_an_allowed_value__", "Please set it.", "of a value that fails its check"),
    if (!is.null(v)) local({
      words = "Words the analyst never typed, of several kinds."
      s = shiny::isolate(e$new_state())
      shiny::isolate(e$fill_needs(v, fields, s))
      if (length(shiny::isolate(e$field_check(v, words, s, by = "analyst"))))
        return(paste0("The verbatim field '", v$id, "' refuses a plain sentence even by hand, so its verbatim check could not be driven."))
      chat_set_refused(e, fields, v, words, "Please fill it in.", "of words the analyst did not type")
    }))
}

rule_8 <- function(t) {
  p = contract_pages(t$app)
  if (is.character(p)) return(p)
  last = p[[length(p)]]
  if (!identical(page_title(last, t$env), "Methodology")) return("Methodology is not the last page.")
  content = call_arg(last, "", 2)
  nm = call_name(content)
  ok = nm == "method_ui" || (nzchar(nm) && is.function(t$env[[nm]]) && length(find_calls(body(t$env[[nm]]), "method_ui")) > 0)
  if (!ok) "The Methodology page is not built by method_ui()."
}

# One row per rule. A rule that errors fails, with the error as its detail.
# shinychat's own functions, as a tool might call them, with or without shinychat::.
CHAT_DRAWS <- c("chat_ui", "chat_mod_ui", "chat_mod_server", "chat_app", "chat_append", "chat_append_message",
                "chat_clear", "chat_restore", "chat_set_greeting", "markdown_stream", "output_markdown_stream",
                "update_chat_user_input")

rule_9 <- function(t) {
  ui = purrr::detect(as.list(t$app), function(e) call_name(e) %in% c("<-", "=") && identical(as.character(e[[2]]), "ui"))
  shell = if (!is.null(ui)) find_calls(ui[[3]], "app_shell")
  chat = if (length(shell)) call_arg(shell[[1]], "chat", 99)
  code = as.list(parse(file.path(t$dir, "R/chat.R"), keep.source = FALSE))
  shared = all_calls(code)
  appends = purrr::keep(shared, function(cl) call_name(cl) %in% c("chat_append", "chat_append_message"))
  show = purrr::detect(code, function(e) call_name(e) %in% c("<-", "=") && identical(as.character(e[[2]]), "chat_show"))
  shown_by = purrr::keep(shared, function(cl) call_name(cl) == "chat_show")
  c(if (is.null(chat) || !identical(call_name(chat), "mod_chat_ui")) "app_shell()'s chat is not mod_chat_ui().",
    if (length(appends) != 1L || is.null(show) || !length(find_calls(show[[3]], c("chat_append", "chat_append_message"))))
      "R/chat.R does not append in exactly one place, chat_show().",
    if (!length(shown_by) || !all(purrr::map_lgl(shown_by, function(cl) {
      a = call_arg(cl, "content", 1)
      is.symbol(a) || call_name(a) %in% c("chat_markdown", "md_text")
    }))) "R/chat.R sends chat_show() something that is not from chat_markdown() or md_text().",
    unlist(purrr::map(tool_files(t$dir), function(f) {
      exprs = as.list(parse(f, keep.source = FALSE))
      defs = purrr::keep(exprs, function(e)
        call_name(e) %in% c("<-", "=") && is.symbol(e[[2]]) && as.character(e[[2]]) %in% c("mod_chat_ui", "mod_chat_server", "chat_show", "md_text"))
      used = unique(purrr::map_chr(purrr::keep(all_calls(exprs), function(cl) call_name(cl) %in% CHAT_DRAWS), call_name))
      c(if (length(used)) paste0(basename(f), " calls shinychat's ", paste(used, collapse = ", ")),
        if (length(defs)) paste0(basename(f), " defines its own ", paste(purrr::map_chr(defs, function(e) as.character(e[[2]])), collapse = ", ")))
    })))
}

# ---- the tool's own turn, R's words, suggestions (T5) -------------------------------------------

# The chat driven with a stub interviewer (always an ask, counted) and, unless
#   own is FALSE, a stub own turn that takes only messages starting "OWN:" and
#   answers with one suggestion. body(state, session, calls) runs the test;
#   calls() is how often the interviewer was asked.
chat_drive <- function(e, fields, body, own = TRUE, ask = NULL) {
  n = 0L
  stub = function(prompt, system_prompt) {
    n <<- n + 1L
    if (is.function(ask)) ask(prompt, system_prompt) else list(type = "ask", text = "Which one?", field = fields[[1]]$id)
  }
  own_turn = if (isTRUE(own)) function(message, state, who)
    if (startsWith(message, "OWN:")) list(text = "The tool answered.", suggestions = paste0("  ", CONTRACT_SUGGESTION, " "))
  out = NULL
  shiny::testServer(e$mod_chat_server, args = list(state = e$new_state(), fields = fields, facts = function(s) "",
                                                    ask = stub, own = own_turn), {
    out <<- body(state, session, function() n)
  })
  out
}
CONTRACT_SUGGESTION <- "Words a model wrote for the analyst to press."
CONTRACT_SENT <- "A question a tool sent for the analyst."
CONTRACT_HOSTILE <- c("<b>bold</b> <img src=x onerror=alert(1)>", "[a link](javascript:alert(1))", "*not emphasis*")

rule_10 <- function(t) {
  e = t$env
  fields = e$APP_FIELDS
  last = function(state) utils::tail(shiny::isolate(state$chat_log), 1L)[[1]]
  c(chat_drive(e, fields, function(state, session, calls) {
      session$setInputs(chat_user_input = "OWN: draw it")
      a = calls()
      session$setInputs(chat_user_input = "A question for the interviewer.")
      c(if (a != 0L) paste0("A message the tool's own turn took was also sent to the interviewer (", a, " calls)."),
        if (!identical(last(state)$who, "chat") || calls() != 1L)
          paste0("A message the tool's own turn left was not sent to the interviewer once (", calls() - a, " calls)."))
    }),
    chat_drive(e, fields, own = FALSE, function(state, session, calls) {
      session$setInputs(chat_user_input = "OWN: draw it")
      if (calls() != 1L) paste0("With no own turn, the interviewer was asked ", calls(), " times for one message.")
    }))
}

rule_11 <- function(t) {
  e = t$env
  chat_drive(e, e$APP_FIELDS, function(state, session, calls) {
    session$flushReact()
    before = length(shiny::isolate(state$chat_log))
    e$chat_tell(state, list(CONTRACT_HOSTILE[1], CONTRACT_HOSTILE[2:3]), note = CONTRACT_HOSTILE[1],
                suggestions = paste0(CONTRACT_HOSTILE[1], "\" onclick=\"alert(1)"))
    session$flushReact()
    log = shiny::isolate(state$chat_log)
    shown = paste(purrr::map_chr(log[seq_along(log) > before], function(m) m$shown %||% ""), collapse = "\n")
    c(if (length(log) != before + 1L) paste0("One chat_tell() gave ", length(log) - before, " messages in the chat; it must give one."),
      if (grepl("<(b|img|script)\\b|\\]\\(javascript|(^|[^\\\\])\\*not|onclick=\"", shown, perl = TRUE))
        "What chat_tell() was given reached the chat unescaped.",
      if (!grepl("class=\"suggestion submit\"", shown, fixed = TRUE)) "chat_tell()'s suggestion was not drawn as a suggestion.")
  })
}

rule_12 <- function(t) {
  e = t$env
  fields = e$APP_FIELDS
  v = purrr::detect(fields, function(f) e$field_verbatim(f))
  set_v = if (!is.null(v)) function(prompt, system_prompt) list(type = "set", text = "Setting it.", field = v$id, value = CONTRACT_SUGGESTION)
  chat_drive(e, fields, ask = set_v, function(state, session, calls) {
    if (!is.null(v)) e$fill_needs(v, fields, state)
    session$setInputs(chat_user_input = "OWN: suggest something")
    before = if (!is.null(v)) e$field_slot(state, v$id)
    session$setInputs(chat_user_input = CONTRACT_SUGGESTION)
    after = if (!is.null(v)) e$field_slot(state, v$id)
    who = utils::tail(purrr::keep(shiny::isolate(state$chat_log), function(m) identical(m$text, CONTRACT_SUGGESTION)), 1L)
    e$chat_send(state, CONTRACT_SENT)
    session$flushReact()
    session$setInputs(chat_user_input = CONTRACT_SENT)
    sent = utils::tail(purrr::keep(shiny::isolate(state$chat_log), function(m) identical(m$text, CONTRACT_SENT)), 1L)
    c(if (!length(who) || !identical(who[[1]]$who, "suggestion")) "A pressed suggestion (offered with spaces at its ends) was logged as the analyst's own message.",
      if (!length(sent) || !identical(sent[[1]]$who, "suggestion")) "A text sent by chat_send() was logged as the analyst's own message.",
      if (CONTRACT_SENT %in% shiny::isolate(e$analyst_words(state))) "A text sent by chat_send() counts as the analyst's own words.",
      if (CONTRACT_SUGGESTION %in% shiny::isolate(e$analyst_words(state))) "A pressed suggestion counts as the analyst's own words.",
      if (!is.null(v) && (!identical(before$value, after$value) || !identical(before$status, after$status)))
        paste0("The chat set the verbatim field '", v$id, "' to the words of a suggestion the analyst pressed."))
  })
}

# A second value that passes a field's check and differs from v, or NULL.
other_passing_value <- function(f, v, state) {
  cand = c(purrr::map(field_choices(f, state), function(x) x),
           switch(f$type, number = list(as.numeric(v) + 1, as.numeric(v) * 2),
                  text = list(paste(format_value(v), "And a second sentence.")), list()))
  purrr::detect(cand, function(x) !identical(format_value(x), format_value(v)) && !length(field_check(f, x, state)))
}

# For each gated field with two passing values: confirm one, propose the other,
#   press a Confirm that is refused (the field's check made to refuse for that
#   one press), then a Confirm that is not. A field with holds = FALSE must have
#   no value in use while the proposal waits.
rule_13 <- function(t) {
  e = t$env
  refuse = FALSE
  fields = purrr::map(e$APP_FIELDS, function(f) {
    own = f$check
    if (isTRUE(f$gated)) f$check = function(value, state) if (refuse) "Refused for the contract test." else own(value, state)
    f
  })
  gated = purrr::keep(fields, function(f) isTRUE(f$gated))
  drive = NULL
  shiny::testServer(e$mod_fields_server, args = list(state = e$new_state(), fields = fields), {
    press = function(id) do.call(session$setInputs, rlang::set_names(list(stats::runif(1)), paste0("confirm_", id)))
    drive <<- purrr::map(gated, function(g) {
      e$fill_needs(g, fields, state)
      v = e$passing_value(g, state)
      if (is.null(v)) return(NULL)
      e$field_set(state, fields, g$id, v, by = "analyst")
      press(g$id)
      w = e$other_passing_value(g, v, state)
      if (is.null(e$field_value(state, g$id)) || is.null(w)) return(NULL)
      e$field_set(state, fields, g$id, w, by = "analyst")
      waiting = e$field_value(state, g$id)
      if (!e$field_holds(g)) {
        press(g$id)
        return(c(if (!is.null(waiting)) paste0("'", g$id, "' has holds = FALSE, but a proposal over its confirmed value left it applied."),
                 if (!identical(e$format_value(e$field_value(state, g$id)), e$format_value(w))) paste0("'", g$id, "': Confirm did not apply the proposal."),
                 "driven"))
      }
      refuse <<- TRUE
      press(g$id)
      refuse <<- FALSE
      refused = e$field_value(state, g$id)
      press(g$id)
      c(if (!identical(e$format_value(waiting), e$format_value(v))) paste0("'", g$id, "': a proposal over a confirmed value did not leave it applied."),
        if (!identical(e$format_value(refused), e$format_value(v))) paste0("'", g$id, "': a refused Confirm did not leave the confirmed value applied."),
        if (!identical(e$format_value(e$field_value(state, g$id)), e$format_value(w))) paste0("'", g$id, "': Confirm did not apply the proposal."),
        "driven")
    })
  })
  out = unlist(drive)
  if (!"driven" %in% out && length(gated)) return("No gated field has two values that pass its check, so rule 13 could not be driven.")
  setdiff(out, "driven")
}

contract_check <- function(dir = ".", template_dir = file.path(dirname(normalizePath(dir, winslash = "/")), "template")) {
  suppressPackageStartupMessages({ library(shiny); library(bslib) })
  t = tryCatch(contract_load(dir), error = function(e) e)
  run = function(k, f) {
    d = if (inherits(t, "error") && k != "1") paste("The tool did not load:", conditionMessage(t))
        else tryCatch(suppressWarnings(f()), error = function(e) paste("The check stopped:", conditionMessage(e)))
    tibble::tibble(rule = k, what = CONTRACT_RULES[[k]], ok = !length(d), detail = paste(d, collapse = " | "))
  }
  purrr::list_rbind(list(
    run("1", function() rule_1(dir, template_dir)), run("2", function() rule_2(t)), run("3", function() rule_3(t)),
    run("4", function() rule_4(t)), run("5", function() rule_5(t)), run("6", function() rule_6(t)),
    run("7", function() rule_7(t)), run("8", function() rule_8(t)), run("9", function() rule_9(t)),
    run("10", function() rule_10(t)), run("11", function() rule_11(t)), run("12", function() rule_12(t)),
    run("13", function() rule_13(t))))
}

# Prints each rule and stops if any fails.
contract_run <- function(dir = ".", ...) {
  res = contract_check(dir, ...)
  purrr::pwalk(res, function(rule, what, ok, detail)
    cat(if (ok) "ok  " else "FAIL", " contract ", rule, ": ", what, if (!ok) paste0("\n      ", detail), "\n", sep = ""))
  if (!all(res$ok)) stop("The contract test failed.", call. = FALSE)
  invisible(res)
}
