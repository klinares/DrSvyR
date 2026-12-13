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
  "4" = "no page_navbar(), and no Confirm, Approve, Change something or Start over button, outside the shared files",
  "5" = "the tool's own styles are one file, www/<tool>.css, scoped to its own tab",
  "6" = "every field has ask, check and gated, and a gated field is not applied without Confirm (with the interview on, without Approve, pressed on the strip; a gated own_box field that another field of its stage needs is confirmed by the analyst's own material, not by Approve, and is not driven)",
  "7" = "a chat set whose value fails its check, or is not the analyst's own words on a verbatim field, is not applied",
  "8" = "Methodology is the last page and is method_ui()",
  "9" = "the chat is mod_chat_ui() from the shared file, with one append behind md_text(), and no tool file draws or appends to a chat",
  "10" = "a message the tool's own turn takes is not sent to the interviewer, and one it leaves is, once; with no own turn the interviewer answers",
  "11" = "what a tool's R says through chat_tell(), and its suggestions, reach the chat escaped, through the one append",
  "12" = "text sent by pressing a suggestion, or by chat_send(), is not the analyst's own words, trimmed or not: the verbatim check does not count it",
  "13" = "on a gated field, a proposal over a confirmed value leaves the confirmed value applied until Confirm, and a refused Confirm leaves it too; on one with holds = FALSE, the proposal takes it out of use until Confirm (with the interview on, Approve on the strip stands for Confirm, and a gated own_box field that another field of its stage needs is not driven, as in rule 6)",
  "14" = "with the interview on, the approval is the analyst's: one summary per ready stage, from R, with no model call and every value escaped; no reply, chat_send() or chat_tell() approves; Approve confirms each proposal shown; a later change ends the approval, a waiting proposal on a field that holds does not; an old Approve is refused; a later stage waits for an earlier one",
  "15" = "with the interview on, start over is R's: the button and the phrases bring R's question with no model call; Keep going changes nothing; Start over empties every field and approval, raises restarts, is logged, and leaves out of LAST and of the verbatim check everything said before; chat_send() cannot reset",
  "16" = "with the interview on, the tool's tab, with a key and the hand route closed, holds no field input except own_box fields, before or after the analyst's own material is given; with no key it says so (the shared line or the tool's own) before the Fill in by hand link",
  "17" = "APP_LLM is assigned only in R/llm.R and at most once in app.R, with the same parts, and no value looks like a key")
# Rules 14 to 17 are checked only for a tool with the interview on (contract_interview()), so a tool
#   not yet moved onto it keeps the thirteen rules of phase T7 until it moves (phase T8).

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
        (call_name(cl) %in% draws && any(grepl("confirm|approve|change something|start over", unlist(purrr::keep(as.list(cl)[-1], is.character)), ignore.case = TRUE))))
    c(if (length(nav)) paste0(basename(f), " calls page_navbar()"),
      if (length(conf)) paste0(basename(f), " draws a Confirm, Approve, Change something or Start over button"))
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
  if (contract_interview(t))
    return(c(paste0(basename(direct), " reads or writes state$fields directly; use field_value() and field_set()", recycle0 = TRUE),
             unlist(rule_6_interview(e, fields))))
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
  if (contract_interview(t)) return(rule_13_interview(e, fields, gated, function(x) refuse <<- x))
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

# ---- the interview: Approve, start over, interview first, the endpoint (T8) ----------------------

# Whether the tool has the interview on: app_shell()'s chat is mod_chat_ui(..., interview = TRUE).
#   Rules 14 to 16 apply only then, and rules 6 and 13 press Approve on the strip instead of Confirm.
contract_interview <- function(t) {
  ui = purrr::detect(as.list(t$app), function(e) call_name(e) %in% c("<-", "=") && identical(as.character(e[[2]]), "ui"))
  shell = if (!is.null(ui)) find_calls(ui[[3]], "app_shell")
  chat = if (length(shell)) call_arg(shell[[1]], "chat", 99)
  if (is.null(chat) || !identical(call_name(chat), "mod_chat_ui")) return(FALSE)
  iv = call_arg(chat, "interview", 2)
  !is.null(iv) && isTRUE(tryCatch(eval(iv, t$env), error = function(e) FALSE))
}

# The chat driven with the interview on: a stub interviewer (counted, its last prompt kept; an ask
#   unless ask says otherwise) and a stub own turn that takes nothing (counted). fields may be the
#   tool's with something changed. body(state, session, calls, own_calls, prompt) runs the test.
interview_drive <- function(e, fields, body, ask = NULL) {
  n = 0L
  own_n = 0L
  last = ""
  stub = function(prompt, system_prompt) {
    n <<- n + 1L
    last <<- prompt
    if (is.function(ask)) ask(prompt, system_prompt) else list(type = "ask", text = "Which one?", field = fields[[1]]$id)
  }
  own_turn = function(message, state, who) { own_n <<- own_n + 1L; NULL }
  out = NULL
  shiny::testServer(e$mod_chat_server, args = list(state = e$new_state(), fields = fields, facts = function(s) "",
                                                    ask = stub, own = own_turn, interview = TRUE), {
    session$flushReact()
    out <<- body(state, session, function() n, function() own_n, function() last)
  })
  out
}

# Fills every required field of a stage that applies and is empty with a passing value, as the
#   analyst, its needs first. A gated one is confirmed too unless confirm is FALSE (then it waits for
#   Approve). Fields in skip are left alone.
stage_fill <- function(e, fields, state, stage, skip = character(0), confirm = TRUE) purrr::walk(fields, function(f) {
  if (!identical(e$field_stage(f), stage) || f$id %in% skip || !isTRUE(f$required) || !e$field_applies(f, state) ||
      !is.null(e$field_value(state, f$id)) || e$field_waiting(state, f$id)) return(invisible())
  e$fill_needs(f, fields, state)
  v = e$passing_value(f, state)
  if (is.null(v)) return(invisible())
  e$field_set(state, fields, f$id, v, by = "analyst")
  if (confirm && isTRUE(f$gated)) e$field_confirm(state, fields, f$id)
})

# Presses Approve on the strip, with a value it has not had before.
press_approve <- function(session) session$setInputs(approve = stats::runif(1))

# Fills and approves each stage in stages, in order.
approve_stages <- function(e, fields, state, session, stages) purrr::walk(stages, function(st) {
  stage_fill(e, fields, state, st)
  session$flushReact()
  press_approve(session)
})

# R's summaries in the chat so far.
chat_summaries <- function(e, state)
  purrr::keep(shiny::isolate(state$chat_log), function(m) identical(m$who, "tool") && startsWith(m$text %||% "", e$SUMMARY_HEAD))

# The tool files that call one of the shared functions only the analyst's click may call.
calls_reserved <- function(t, names)
  unlist(purrr::map(tool_files(t$dir), function(f) {
    used = unique(purrr::map_chr(find_calls(parse(f, keep.source = FALSE), names), call_name))
    if (length(used)) paste0(basename(f), " calls ", paste0(used, "()", collapse = ", "))
  }))

rule_14 <- function(t) {
  e = t$env
  # Every label carries markup, so the summary shows whether it is escaped.
  fields = purrr::map(e$APP_FIELDS, function(f) { f$label = paste(f$label, CONTRACT_HOSTILE[1]); f })
  stages = e$fields_stages(fields)
  st = stages[1]
  replies = list(list(type = "approve", text = "Approved."), list(type = "confirm", text = "Confirmed.", field = fields[[1]]$id))
  k = 0L
  ask = function(prompt, system_prompt) { k <<- k + 1L; replies[[(k - 1L) %% length(replies) + 1L]] }
  main = interview_drive(e, fields, ask = ask, function(state, session, calls, own_calls, prompt) {
    stage_fill(e, fields, state, st, confirm = FALSE)
    if (!e$approval_ready(fields, state, st)) return("The first stage could not be made ready with passing values, so rule 14 could not be driven.")
    session$flushReact()
    s1 = chat_summaries(e, state)
    waiting = purrr::map_chr(purrr::keep(e$stage_fields(fields, state, st), function(f) e$field_waiting(state, f$id)), "id")
    session$flushReact()
    shown = paste(purrr::map_chr(s1, function(m) m$shown %||% ""), collapse = "\n")
    p1 = c(if (length(chat_summaries(e, state)) != 1L) paste0("A ready stage brought ", length(chat_summaries(e, state)), " summaries; it must bring one."),
           if (calls() != 0L) "The summary made a model call.",
           if (length(s1) && grepl("<(b|img|script)\\b|onerror=", shown, perl = TRUE)) "A label in the summary reached the chat unescaped.")
    # Nothing but the strip's Approve approves: a reply, chat_send(), chat_tell().
    session$setInputs(chat_user_input = "Approve it for me.")
    e$chat_send(state, "Approve")
    session$flushReact()
    session$setInputs(chat_user_input = "Approve")
    e$chat_tell(state, "Approve", suggestions = "Approve")
    session$flushReact()
    p2 = c(if (e$approval_holds(state, fields, st)) "Something other than the strip's Approve approved the stage.",
           if (!all(purrr::map_lgl(waiting, function(id) e$field_waiting(state, id)))) "A proposal was confirmed without Approve.")
    press_approve(session)
    log = shiny::isolate(state$log)
    p3 = c(if (!e$approval_holds(state, fields, st)) "Approve on the strip did not record the approval.",
           if (any(purrr::map_lgl(waiting, function(id) !identical(e$field_slot(state, id)$status, "confirmed")))) "Approve did not confirm every proposal it showed.",
           if (length(waiting) && !any(purrr::map_lgl(log, function(x) identical(x$event, "confirmed by Approve")))) "Approve's confirmations are not logged as confirmed by Approve.",
           if (!any(purrr::map_lgl(log, function(x) identical(x$label, "(approval)") && identical(x$event, "approved")))) "The approval is not in the decision log.")
    # A later change ends the approval, and R shows a new summary of what changed.
    n_before = length(chat_summaries(e, state))
    fs = e$stage_fields(fields, state, st)
    fs = c(purrr::keep(fs, function(f) !isTRUE(f$gated) || !e$field_holds(f)), purrr::keep(fs, function(f) isTRUE(f$gated) && e$field_holds(f)))
    other = function(f) { v = e$field_value(state, f$id); if (!is.null(v)) e$other_passing_value(f, v, state) }
    # A field no other field needs comes first: changing a needed one can change
    # which fields apply or make another stale, and then no summary is due.
    needed = unique(unlist(purrr::map(fields, function(f) unlist(f$needs))))
    fs = c(purrr::discard(fs, function(f) f$id %in% needed), purrr::keep(fs, function(f) f$id %in% needed))
    ch = purrr::detect(fs, function(f) !is.null(other(f)))
    w = if (!is.null(ch)) other(ch)
    p4 = if (is.null(w)) "No field of the first stage has a second value that passes its check, so a change after the approval could not be driven." else {
      e$field_set(state, fields, ch$id, w, by = "analyst")
      if (isTRUE(ch$gated) && e$field_holds(ch)) e$field_confirm(state, fields, ch$id)
      ended = !e$approval_holds(state, fields, st)
      session$flushReact()
      new = chat_summaries(e, state)
      c(if (!ended) paste0("Changing '", ch$id, "' after the approval did not end it."),
        if (length(new) != n_before + 1L) "After a change ended the approval, R did not show one new summary.",
        if (length(new) > n_before && !grepl(": was ", utils::tail(new, 1L)[[1]]$text, fixed = TRUE)) "The new summary does not say what changed.")
    }
    # A proposal waiting on a field that holds leaves the approval in force, and R shows it.
    press_approve(session)
    g = purrr::detect(e$stage_fields(fields, state, st), function(f) isTRUE(f$gated) && e$field_holds(f) && !is.null(e$field_value(state, f$id)))
    gw = if (!is.null(g)) e$other_passing_value(g, e$field_value(state, g$id), state)
    p5 = if (!is.null(gw)) {
      n0 = length(chat_summaries(e, state))
      e$field_set(state, fields, g$id, gw, by = "analyst")
      held = e$approval_holds(state, fields, st)
      session$flushReact()
      c(if (!held) paste0("A proposal waiting on '", g$id, "', a field that holds, ended the approval."),
        if (length(chat_summaries(e, state)) != n0 + 1L) "R did not show a new summary with the proposal waiting.")
    }
    # An old Approve: a value changes after the summary was shown, before the click.
    x = purrr::detect(e$stage_fields(fields, state, st), function(f) !is.null(e$field_value(state, f$id)) && !e$field_waiting(state, f$id) &&
                        !is.null(e$other_passing_value(f, e$field_value(state, f$id), state)))
    p6 = if (!is.null(x)) {
      e$field_set(state, fields, x$id, e$other_passing_value(x, e$field_value(state, x$id), state), by = "analyst")
      if (!length(e$field_approve(state, fields, st))) "An Approve given for values that changed after the summary was shown was accepted."
    }
    c(p1, p2, p3, p4, p5, p6)
  })
  # A later stage cannot be approved before an earlier one.
  later = if (length(stages) > 1L) interview_drive(e, fields, function(state, session, calls, own_calls, prompt) {
    stage_fill(e, fields, state, stages[1], confirm = FALSE)
    stage_fill(e, fields, state, stages[2], confirm = FALSE)
    session$flushReact()
    c(if (e$approval_ready(fields, state, stages[2])) paste0("Stage '", stages[2], "' is ready before '", stages[1], "' is approved."),
      if (!length(e$field_approve(state, fields, stages[2]))) paste0("Stage '", stages[2], "' was approved before '", stages[1], "'."))
  })
  c(calls_reserved(t, c("field_approve", "approval_shown", "approval_keep")), main, later)
}

CONTRACT_EARLY <- "Words typed before the start over, xyzzy."

rule_15 <- function(t) {
  e = t$env
  fields = e$APP_FIELDS
  st = e$fields_stages(fields)[1]
  main = interview_drive(e, fields, function(state, session, calls, own_calls, prompt) {
    stage_fill(e, fields, state, st, confirm = FALSE)
    session$flushReact()
    press_approve(session)
    fields_before = shiny::isolate(state$fields)
    approvals_before = shiny::isolate(state$approvals)
    restarts = shiny::isolate(state$restarts) %||% 0L
    same = function() identical(shiny::isolate(state$fields), fields_before) && identical(shiny::isolate(state$approvals), approvals_before) &&
      identical(shiny::isolate(state$restarts) %||% 0L, restarts)
    last_text = function() utils::tail(shiny::isolate(state$chat_log), 1L)[[1]]$text
    c0 = calls(); o0 = own_calls()
    session$setInputs(restart = 1)
    p1 = c(if (!identical(last_text(), e$RESTART_ASK)) "The Start over button did not bring R's question.",
           if (calls() != c0) "The Start over button made a model call.",
           if (!same()) "The Start over button changed something before it was confirmed.")
    session$setInputs(restart_no = 1)
    p2 = if (!same()) "Keep going changed something."
    session$setInputs(restart_yes = 1)
    p3 = if (!same()) "The strip's Start over reset without R's question being asked."
    p4 = unlist(purrr::map(c("Please start over.", "START   AGAIN", "Can we restart?", "Go back to the beginning", "Let us begin again"), function(m) {
      c1 = calls(); o1 = own_calls()
      session$setInputs(chat_user_input = m)
      r = c(if (!identical(last_text(), e$RESTART_ASK)) paste0("'", m, "' did not bring R's question."),
            if (calls() != c1 || own_calls() != o1) paste0("'", m, "' went to a model or to the tool's own turn."),
            if (!same()) paste0("'", m, "' changed something before it was confirmed."))
      session$setInputs(restart_no = stats::runif(1))
      r
    }))
    c2 = calls()
    session$setInputs(chat_user_input = "The restarted panel wave.")
    p5 = if (calls() != c2 + 1L) "A message holding 'restarted' (not the whole word) was taken as a start over."
    e$chat_send(state, "start over")
    session$flushReact()
    session$setInputs(chat_user_input = "start over")
    e$chat_tell(state, "Start over", suggestions = "Start over")
    session$flushReact()
    p6 = if (!same()) "chat_send() or chat_tell() reset the fields."
    session$setInputs(restart_no = stats::runif(1))
    session$setInputs(chat_user_input = CONTRACT_EARLY)
    session$setInputs(chat_user_input = "And a second message.")
    p0 = if (!grepl(CONTRACT_EARLY, prompt(), fixed = TRUE) || !CONTRACT_EARLY %in% e$analyst_words(state))
      "Before a start over, LAST or the verbatim check does not hold the earlier message, so the check would prove nothing."
    session$setInputs(restart = 2)
    session$setInputs(restart_yes = 2)
    log = shiny::isolate(state$log)
    p7 = c(if (!all(purrr::map_lgl(shiny::isolate(state$fields), function(s) identical(s$status, "empty")))) "Start over left a field filled.",
           if (length(shiny::isolate(state$approvals)) || any(purrr::map_lgl(e$fields_stages(fields), function(s) e$approval_holds(state, fields, s))))
             "Start over left an approval.",
           if (!identical(shiny::isolate(state$restarts), restarts + 1L)) "Start over did not raise restarts by one.",
           if (!any(purrr::map_lgl(log, function(x) identical(x$label, "(start over)")))) "Start over is not in the decision log.",
           if (CONTRACT_EARLY %in% e$analyst_words(state)) "After a start over the verbatim check still counts words typed before it.")
    session$setInputs(chat_user_input = "A message after it.")
    p8 = if (grepl(CONTRACT_EARLY, prompt(), fixed = TRUE)) "After a start over, LAST still holds what was said before it."
    c(p0, p1, p2, p3, p4, p5, p6, p7, p8)
  })
  c(calls_reserved(t, "fields_restart"), main)
}

# The tool's tab as drawn: page 2's UI, with every uiOutput in it replaced by what the server
#   renders there, a few levels deep.
tab_html <- function(static, output) purrr::reduce(1:4, function(h, i) {
  ids = sub('^id="([^"]+)".*$', "\\1", regmatches(h, gregexpr('id="[^"]+" class="shiny-html-output', h))[[1]])
  purrr::reduce(unique(ids), function(acc, id) {
    pat = paste0('id="', id, '" class="shiny-html-output')
    at = regexpr(pat, acc, fixed = TRUE)[1]
    if (at < 0) return(acc)
    close = at + regexpr(">", substr(acc, at, nchar(acc)), fixed = TRUE)[1] - 1L
    got = tryCatch(paste(as.character(output[[id]]$html), collapse = ""), error = function(e) "")
    paste0(substr(acc, 1L, at - 1L), 'id="', id, '" class="drawn-output', substr(acc, at + nchar(pat), close), got,
           substr(acc, close + 1L, nchar(acc)))
  }, .init = h)
}, .init = static)

rule_16 <- function(t) {
  e = t$env
  p = contract_pages(t$app)
  if (is.character(p)) return(p)
  srv = purrr::detect(as.list(t$app), function(x) call_name(x) %in% c("<-", "=") && identical(as.character(x[[2]]), "server"))
  if (is.null(srv)) return("app.R has no server.")
  server = eval(srv[[3]], e)
  static = paste(as.character(eval(call_arg(p[[2]], "", 2), e)), collapse = "")
  own = purrr::map_chr(purrr::keep(e$APP_FIELDS, function(f) isTRUE(f$own_box)), "id")
  drawn = function(h) unique(sub('^data-field="([^"]+)"$', "\\1", regmatches(h, gregexpr('data-field="[^"]+"', h))[[1]]))
  # No key reaches the drive: the server's key check would call the endpoint.
  var = e$APP_LLM$key_var
  old = Sys.getenv(var, unset = NA)
  Sys.unsetenv(var)
  on.exit(if (!is.na(old)) do.call(Sys.setenv, rlang::set_names(list(old), var)), add = TRUE)
  out = NULL
  shiny::testServer(server, {
    session$flushReact()
    state$key_ok <- TRUE
    session$flushReact()
    keyed = tab_html(static, output)
    state$key_ok <- FALSE
    session$flushReact()
    nokey = tab_html(static, output)
    # The analyst's own material is given (a passing value, by the analyst, confirmed if gated), so
    #   that cards which wait for it (chaRt's, for the file) draw their fields once opened. The tab
    #   is looked at closed again first: own material given must not bring a field input out.
    purrr::walk(purrr::keep(e$APP_FIELDS, function(f) isTRUE(f$own_box)), function(f) {
      v = e$passing_value(f, state)
      if (!is.null(v)) {
        e$field_set(state, e$APP_FIELDS, f$id, v, by = "analyst")
        if (isTRUE(f$gated)) e$field_confirm(state, e$APP_FIELDS, f$id)
      }
    })
    session$flushReact()
    given = tab_html(static, output)
    state$hand_open <- TRUE
    session$flushReact()
    opened = tab_html(static, output)
    not_own = function(h) setdiff(drawn(h), own)
    at = function(h, x) regexpr(x, h, fixed = TRUE)[1]
    # The no-key line: the shared one, or the tool's own (hand_route(no_key =)), not empty.
    said = function(h) regexpr('class="app-hand-nokey">[^<[:space:]]', h)[1]
    out <<- c(
      if (length(not_own(keyed))) paste0("With a key and the hand route closed, the tab draws the field input of: ", paste(not_own(keyed), collapse = ", "), "."),
      if (at(keyed, "app-hand-link") < 0) "With a key, the tab has no Fill in by hand link.",
      if (length(not_own(nokey))) paste0("With no key and the hand route closed, the tab draws the field input of: ", paste(not_own(nokey), collapse = ", "), "."),
      if (said(nokey) < 0 || at(nokey, "app-hand-link") < said(nokey))
        "With no key, the tab does not say so before its Fill in by hand link.",
      if (length(not_own(given))) paste0("With the analyst's own material given and the hand route closed, the tab draws the field input of: ",
                                         paste(not_own(given), collapse = ", "), "."),
      if (!length(not_own(opened)) && length(setdiff(purrr::map_chr(e$APP_FIELDS, "id"), own)))
        "With the hand route open, the tab draws no field input, so the check would prove nothing.")
  })
  out
}

# The parts APP_LLM has, in R/llm.R and in any replacement in app.R.
LLM_PARTS <- c("format", "base_url", "key_var", "model", "max_tokens", "timeout", "cache")
# What a key looks like: a provider's prefix, or a long run of key characters with nothing else.
KEY_LOOK <- "(^|[^A-Za-z0-9])sk-[A-Za-z0-9_-]{8,}|^[A-Za-z0-9_+=-]{32,}$"

# Every assignment to APP_LLM in an expression: x <- / = / <<-, APP_LLM$part <- and assign("APP_LLM", ...).
#   Each is returned as the value assigned (NULL for a change of one part).
llm_assignments <- function(exprs) {
  target = function(lhs) if (is.symbol(lhs)) as.character(lhs) else if (is.call(lhs)) target(lhs[[2]]) else ""
  cl = all_calls(exprs)
  a = purrr::keep(cl, function(x) call_name(x) %in% c("<-", "=", "<<-") && identical(target(x[[2]]), "APP_LLM"))
  b = purrr::keep(cl, function(x) call_name(x) == "assign" && identical(call_arg(x, "x", 1), "APP_LLM"))
  c(purrr::map(a, function(x) if (is.symbol(x[[2]])) x[[3]] else quote(NULL)),
    purrr::map(b, function(x) call_arg(x, "value", 2)))
}

# The endpoint the tool uses, in one line: APP_LLM from app.R when it replaces it, else R/llm.R's.
contract_endpoint <- function(t) {
  app = llm_assignments(t$app)
  cfg = if (length(app)) tryCatch(eval(app[[1]], t$env), error = function(e) e) else t$env$APP_LLM
  if (inherits(cfg, "error")) return(paste("app.R replaces APP_LLM; it could not be read here:", conditionMessage(cfg)))
  paste0(cfg$format, " at ", cfg$base_url, ", model ", cfg$model, ", key from ", cfg$key_var,
         if (length(app)) " (set in app.R)" else " (R/llm.R)")
}

rule_17 <- function(t) {
  e = t$env
  llm = as.list(parse(file.path(t$dir, "R/llm.R"), keep.source = FALSE))
  top = purrr::keep(llm, function(x) call_name(x) %in% c("<-", "=") && identical(x[[2]], as.name("APP_LLM")))
  app = llm_assignments(t$app)
  own = unlist(purrr::map(setdiff(tool_files(t$dir), file.path(t$dir, "app.R")), function(f)
    if (length(llm_assignments(parse(f, keep.source = FALSE)))) paste0(basename(f), " assigns APP_LLM")))
  parts = function(cfg, where) {
    if (inherits(cfg, "error")) return(paste0("APP_LLM in ", where, " could not be evaluated: ", conditionMessage(cfg)))
    if (!is.list(cfg)) return(paste0("APP_LLM in ", where, " is not a list."))
    vals = as.character(unlist(cfg[c("format", "base_url", "key_var", "model", "cache")]))
    c(if (!setequal(names(cfg), LLM_PARTS)) paste0("APP_LLM in ", where, " has the parts ", paste(names(cfg), collapse = ", "),
                                                 "; it must have ", paste(LLM_PARTS, collapse = ", "), "."),
      if (!isTRUE(grepl("^[A-Z][A-Z0-9_]*$", cfg$key_var))) paste0("APP_LLM$key_var in ", where, " does not name an environment variable."),
      if (any(grepl(KEY_LOOK, vals, perl = TRUE))) paste0("A value of APP_LLM in ", where, " looks like a key."))
  }
  c(if (length(top) != 1L) paste0("R/llm.R assigns APP_LLM at its top level ", length(top), " times; it must be once."),
    if (length(llm_assignments(llm)) != length(top)) "R/llm.R changes APP_LLM somewhere other than its one assignment.",
    if (length(app) > 1L) paste0("app.R assigns APP_LLM ", length(app), " times; at most once."),
    own,
    if (length(top)) parts(tryCatch(eval(top[[1]][[3]], e), error = function(x) x), "R/llm.R"),
    if (length(app) == 1L) parts(tryCatch(eval(app[[1]], e), error = function(x) x), "app.R"))
}

# The one exception to rules 6 and 13 (phase T8): a gated own_box field that another field of its
#   stage needs. Its value is the analyst's own material (chaRt's file, confirmed by the analyst's
#   own upload, as before T8), and the stage cannot be filled without it, so Approve can never be
#   what confirms it. Every other gated field is driven.
own_box_needed <- function(e, fields, f)
  isTRUE(f$gated) && isTRUE(f$own_box) &&
    any(purrr::map_lgl(fields, function(g) identical(e$field_stage(g), e$field_stage(f)) && f$id %in% unlist(g$needs)))

# Rule 6 with the interview on: for each gated field, the stages before its own are approved, the
#   other required fields of its stage are filled, its value is proposed, and Approve on the strip
#   is pressed. It must not be applied before, and must be after. A gated own box that another
#   field of its stage needs is skipped (own_box_needed()).
rule_6_interview <- function(e, fields) {
  stages = e$fields_stages(fields)
  purrr::map(purrr::keep(fields, function(f) isTRUE(f$gated) && !own_box_needed(e, fields, f)), function(g)
    interview_drive(e, fields, function(state, session, calls, own_calls, prompt) {
      st = e$field_stage(g)
      approve_stages(e, fields, state, session, stages[seq_len(match(st, stages) - 1L)])
      e$fill_needs(g, fields, state)
      stage_fill(e, fields, state, st, skip = g$id)
      v = e$passing_value(g, state)
      if (is.null(v)) return(paste0("No value passes '", g$id, "''s check, so its gate could not be driven."))
      e$field_set(state, fields, g$id, v, by = if (is.function(g$chat_check) || e$field_verbatim(g)) "analyst" else "chat")
      before = e$field_value(state, g$id)
      session$flushReact()
      if (!e$approval_ready(fields, state, st))
        return(paste0("The stage of '", g$id, "' could not be made ready with passing values, so its gate could not be driven through Approve."))
      press_approve(session)
      c(if (!is.null(before)) paste0("'", g$id, "' is gated but was applied before Approve."),
        if (is.null(e$field_value(state, g$id))) paste0("Pressing Approve did not apply '", g$id, "'."))
    }))
}

# Rule 13 with the interview on: as rule 13, with Approve on the strip pressed where Confirm was.
#   set_refuse(TRUE) makes every gated field's check refuse, for one press. A gated own box that
#   another field of its stage needs is skipped, as in rule 6 (own_box_needed()).
rule_13_interview <- function(e, fields, gated, set_refuse) {
  stages = e$fields_stages(fields)
  gated = purrr::discard(gated, function(g) own_box_needed(e, fields, g))
  out = unlist(purrr::map(gated, function(g) interview_drive(e, fields, function(state, session, calls, own_calls, prompt) {
    st = e$field_stage(g)
    approve_stages(e, fields, state, session, stages[seq_len(match(st, stages) - 1L)])
    e$fill_needs(g, fields, state)
    stage_fill(e, fields, state, st, skip = g$id)
    v = e$passing_value(g, state)
    if (is.null(v)) return(NULL)
    e$field_set(state, fields, g$id, v, by = "analyst")
    session$flushReact()
    press_approve(session)
    w = e$other_passing_value(g, v, state)
    if (is.null(e$field_value(state, g$id)) || is.null(w)) return(NULL)
    e$field_set(state, fields, g$id, w, by = "analyst")
    waiting = e$field_value(state, g$id)
    session$flushReact()
    if (!e$field_holds(g)) {
      press_approve(session)
      return(c(if (!is.null(waiting)) paste0("'", g$id, "' has holds = FALSE, but a proposal over its confirmed value left it applied."),
               if (!identical(e$format_value(e$field_value(state, g$id)), e$format_value(w))) paste0("'", g$id, "': Approve did not apply the proposal."),
               "driven"))
    }
    set_refuse(TRUE)
    press_approve(session)
    set_refuse(FALSE)
    refused = e$field_value(state, g$id)
    session$flushReact()
    press_approve(session)
    c(if (!identical(e$format_value(waiting), e$format_value(v))) paste0("'", g$id, "': a proposal over a confirmed value did not leave it applied."),
      if (!identical(e$format_value(refused), e$format_value(v))) paste0("'", g$id, "': a refused Approve did not leave the confirmed value applied."),
      if (!identical(e$format_value(e$field_value(state, g$id)), e$format_value(w))) paste0("'", g$id, "': Approve did not apply the proposal."),
      "driven")
  })))
  if (!"driven" %in% out && length(gated)) return("No gated field has two values that pass its check, so rule 13 could not be driven.")
  setdiff(out, "driven")
}

contract_check <- function(dir = ".", template_dir = file.path(dirname(normalizePath(dir, winslash = "/")), "template")) {
  suppressPackageStartupMessages({ library(shiny); library(bslib) })
  t = tryCatch(contract_load(dir), error = function(e) e)
  iv = !inherits(t, "error") && isTRUE(tryCatch(contract_interview(t), error = function(e) FALSE))
  if (!inherits(t, "error"))
    cat("     endpoint: ", tryCatch(contract_endpoint(t), error = function(e) paste("not read:", conditionMessage(e))),
        if (iv) " | interview on" else " | interview off", "\n", sep = "")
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
    run("13", function() rule_13(t)),
    if (iv) purrr::list_rbind(list(run("14", function() rule_14(t)), run("15", function() rule_15(t)),
                                   run("16", function() rule_16(t)), run("17", function() rule_17(t))))))
}

# Prints each rule and stops if any fails.
contract_run <- function(dir = ".", ...) {
  res = contract_check(dir, ...)
  purrr::pwalk(res, function(rule, what, ok, detail)
    cat(if (ok) "ok  " else "FAIL", " contract ", rule, ": ", what, if (!ok) paste0("\n      ", detail), "\n", sep = ""))
  if (!all(res$ok)) stop("The contract test failed.", call. = FALSE)
  invisible(res)
}
