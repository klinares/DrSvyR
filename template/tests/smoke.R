# smoke.R: the template's tests, with no model call. Run from inside template/:
#   Rscript --no-init-file tests/smoke.R
# 1. The app loads as Connect loads it (shiny::shinyAppDir()).
# 2. The contract test passes on the template.
# 3. Each rule of the contract test fails when it is broken in a temporary copy,
#    so no check is counted that cannot fail.
# 4. The engine: fields, the chat with a stubbed model, Approve, the report, the
#    key box, the JSON reading and the number check.

stopifnot("Run from inside template/" = file.exists("app.R") && file.exists("tests/contract.R"))
suppressPackageStartupMessages({ library(shiny); library(bslib) })
ok = function(label, cond) {
  if (!isTRUE(cond)) stop("FAILED: ", label, call. = FALSE)
  cat("ok  ", label, "\n")
}

# ---- 1. the app loads --------------------------------------------------------------------

app = shiny::shinyAppDir(".")
ok("the app loads through shinyAppDir()", inherits(app, "shiny.appobj"))
ok("no for, while or repeat loop in app.R, R/ or tests/", !any(purrr::map_lgl(
  c("app.R", list.files("R", "[.]R$", full.names = TRUE), list.files("tests", "[.]R$", full.names = TRUE)),
  function(f) any(utils::getParseData(parse(f, keep.source = TRUE))$token %in% c("FOR", "WHILE", "REPEAT")))))
ok("R/ holds only definitions and constants: every top-level expression is an assignment",
   all(purrr::map_lgl(list.files("R", "[.]R$", full.names = TRUE), function(f)
     all(purrr::map_lgl(as.list(parse(f, keep.source = FALSE)), function(e) is.call(e) && as.character(e[[1]]) %in% c("<-", "="))))))
ok("no two files in R/ define the same name", !anyDuplicated(unlist(purrr::map(list.files("R", "[.]R$", full.names = TRUE), function(f)
  purrr::map_chr(as.list(parse(f, keep.source = FALSE)), function(e) as.character(e[[2]]))))))
# The page as app.R builds it: its top-level assignments, ui included.
appenv = new.env()
purrr::walk(as.list(parse("app.R", keep.source = FALSE)), function(e)
  if (is.call(e) && deparse(e[[1]])[1] %in% c("<-", "=")) eval(e, appenv))
html = paste(as.character(appenv$ui), collapse = "")
ok("the bar has three pages, in order: Start here, the tool's own tab, Methodology",
   identical(regmatches(html, gregexpr('data-value="[^"]+"', html))[[1]][1:3],
             c('data-value="Start here"', paste0('data-value="', APP_TAB, '"'), 'data-value="Methodology"')))
ok("Start here has the four cards in their fixed order",
   identical(unlist(regmatches(html, gregexpr(paste(START_HEADINGS, collapse = "|"), html))),
             START_HEADINGS))
ok("no classification banner, and the tool's stylesheet follows the shared one",
   !grepl('app-banner', html) && !grepl("UNCLASSIFIED", html) && local({
     head = htmltools::renderTags(appenv$ui)$head
     regexpr("drsvyr.css", head) > 0 && regexpr("drsvyr.css", head) < regexpr("template.css", head)
   }))

# ---- 2. the contract test passes on the template -----------------------------------------

source("tests/contract.R")
res = contract_run(".")
ok("the contract test passes on the template: all seventeen rules", nrow(res) == 17L && all(res$ok))

# ---- 3. each rule fails when it is broken ---------------------------------------------------

TEMPLATE = normalizePath(".", winslash = "/")
# A copy of the template with one file changed by edit(text) -> text.
broken = function(file, edit, add = NULL) {
  root = tempfile("tool")
  dir.create(root)
  file.copy(TEMPLATE, root, recursive = TRUE)
  dir = file.path(root, basename(TEMPLATE))
  unlink(file.path(dir, "manager"), recursive = TRUE)
  if (!is.null(file)) {
    p = file.path(dir, file)
    txt = paste(readLines(p, warn = FALSE), collapse = "\n")
    new = edit(txt)
    if (identical(new, txt)) stop("The edit to ", file, " changed nothing, so the test would prove nothing.", call. = FALSE)
    writeLines(new, p)
  }
  if (!is.null(add)) writeLines(add$text, file.path(dir, add$file))
  dir
}
fails = function(dir, rule) {
  r = contract_check(dir, template_dir = TEMPLATE)
  d = r$detail[r$rule == rule]
  # A check that stopped or a copy that did not load is not the rule failing.
  isTRUE(!r$ok[r$rule == rule]) && nzchar(d) && !grepl("^(The check stopped|The tool did not load)", d)
}
sub1 = function(from, to) function(txt) sub(from, to, txt, fixed = TRUE)

ok("rule 1 fails when a shared file differs from the template's",
   fails(broken("R/shell.R", function(t) paste0(t, "\n# a local change\n")), "1"))
ok("rule 2 fails when there is a fourth page",
   fails(broken("app.R", sub1('nav_panel("Methodology", method_page())',
                             'nav_panel("Extra", tags$p("x")),\n    nav_panel("Methodology", method_page())')), "2"))
ok("rule 2 fails when the page is not built by app_shell()",
   fails(broken("app.R", sub1("ui <- app_shell(", "ui <- tagList(")), "2"))
ok("rule 3 fails when 'What this tool does' is over its limit",
   fails(broken("R/fields_template.R", sub1('START_WHAT <- paste(',
                                            paste0('START_WHAT <- paste("', strrep("word ", 80), '",'))), "3"))
ok("rule 3 fails when 'Using the tool' has four steps",
   fails(broken("R/fields_template.R", sub1('"Read the weighted count and download the report.")',
                                            '"Read the weighted count.", "Download the report.")')), "3"))
ok("rule 4 fails when the tool calls page_navbar()",
   fails(broken("R/tool_template.R", function(t) paste0(t, '\nother_page <- function() bslib::page_navbar(title = "x")\n')), "4"))
ok("rule 4 fails when the tool draws its own Confirm button",
   fails(broken("R/tool_template.R", function(t) paste0(t, '\nmy_button <- function() actionButton("ok", "Confirm")\n')), "4"))
ok("rule 5 fails when the tool's stylesheet restyles the bar",
   fails(broken("www/template.css", function(t) paste0(t, "\n.navbar { background: red; }\n")), "5"))
ok("rule 5 fails when a rule is not scoped to the tool's tab",
   fails(broken("www/template.css", function(t) paste0(t, "\n.card { border: 0; }\n")), "5"))
ok("rule 5 fails when the tool adds a second stylesheet",
   fails(broken(NULL, NULL, add = list(file = "www/extra.css", text = ".app-tool-template p { margin: 0; }")), "5"))
ok("rule 6 fails when a field lacks its ask",
   fails(broken("R/fields_template.R", sub1('ask = "Which column holds the survey weight?",', "")), "6"))
ok("rule 6 fails when a gated field is applied without Approve",
   fails(broken("R/fields.R", sub1('status = if (isTRUE(f$gated)) "proposed" else "confirmed"', 'status = "confirmed"')), "6"))
ok("rule 6 fails when the tool writes state$fields itself",
   fails(broken("R/tool_template.R", function(t) paste0(t, "\nforce_weight <- function(state) state$fields$weight$status <- 'confirmed'\n")), "6"))
ok("rule 7 fails when a refused set is written anyway",
   fails(broken("R/chat.R", function(t) {
     t = sub('if (length(p)) return(list(problem = paste0("The tool refused the value', 'if (FALSE) return(list(problem = paste0("The tool refused the value', t, fixed = TRUE)
     sub('p = field_set(state, fields, f$id, v, by = "chat")',
         'p = character(0); slots = state$fields; slots[[f$id]] = list(value = v, status = "confirmed", by = "chat", basis = NULL); state$fields <- slots',
         t, fixed = TRUE)
   }), "7"))
ok("rule 7 fails when the chat may set a verbatim field in words the analyst did not type",
   fails(broken("R/fields.R", sub1('if (identical(by, "chat") && field_verbatim(f)', 'if (FALSE && field_verbatim(f)')), "7"))
ok("rule 8 fails when Methodology is not built by method_ui()",
   fails(broken("app.R", sub1('nav_panel("Methodology", method_page())', 'nav_panel("Methodology", tags$p("x"))')), "8"))
ok("rule 9 fails when a tool file appends to the chat itself",
   fails(broken("R/tool_template.R", function(t) paste0(t, '\nmy_note <- function(x) shinychat::chat_append_message("chat", list(role = "assistant", content = x), chunk = FALSE)\n')), "9"))
ok("rule 9 fails when a tool draws its own chat",
   fails(broken("app.R", sub1('chat = mod_chat_ui("chat")', 'chat = shinychat::chat_ui("chat")')), "9"))
ok("rule 9 fails when the shared chat sends a reply without escaping it",
   fails(broken("R/chat.R", sub1('if (!is.null(shown)) chat_show(shown, session)',
                                 'if (!is.null(shown)) chat_show(paste(entry$text, entry$note), session)')), "9"))
ok("rule 9 fails when the shared chat appends in a second place",
   fails(broken("R/chat.R", sub1('      changed = !identical(msg, typed)\n',
                                 '      changed = !identical(msg, typed)\n      shinychat::chat_append("chat", msg)\n')), "9"))
# The one exception to rule 9 (APP_OWN_CHAT): a copy with a chat of its own in R/tool_ask.R. Each case
#   after the first changes one thing in that copy.
own_chat = function(declared = '"tool_ask.R"', second = "") broken("R/tool_template.R",
  function(t) paste0(t, "\n# a chat of its own\n", if (!is.null(declared)) paste0("APP_OWN_CHAT <- ", declared, "\n"), second),
  add = list(file = "R/tool_ask.R", text = 'ask_ui <- function(id) shinychat::chat_ui(NS(id)("chat"))'))
ok("every rule passes on a copy whose one declared file draws a chat of its own",
   local({ r = contract_check(own_chat(), template_dir = TEMPLATE); nrow(r) == 17L && all(r$ok) }))
ok("rule 9 fails when that file is not declared", fails(own_chat(declared = NULL), "9"))
ok("rule 9 fails when a second file calls shinychat beside the declared one",
   fails(own_chat(second = 'ask_clear <- function() shinychat::chat_clear("ask")'), "9"))
ok("rule 9 fails when the declaration names a missing file", fails(own_chat(declared = '"tool_nowhere.R"'), "9"))
ok("rule 9 fails when the declaration names app.R, a shared file or two files",
   all(purrr::map_lgl(c('"app.R"', '"chat.R"', 'c("tool_ask.R", "tool_template.R")'), function(d) fails(own_chat(declared = d), "9"))))
ok("the element www/drsvyr.css looks for, to hide the side chat, is the one this shinychat draws",
   any(grepl(":has(> .main shiny-chat-container", readLines("www/drsvyr.css", warn = FALSE), fixed = TRUE)) &&
     grepl("<shiny-chat-container", as.character(shinychat::chat_ui("x")), fixed = TRUE))
ok("rule 10 fails when the tool's own turn is passed over and its message goes to the interviewer",
   fails(broken("R/chat.R", sub1("if (is.function(own) && is.null(state$change_pending)) {", "if (FALSE) {")), "10"))
ok("rule 10 fails when a message the tool's own turn took goes to the interviewer as well",
   fails(broken("R/chat.R", sub1("if (!is.null(mine)) return(", "if (FALSE) return(")), "10"))
ok("rule 11 fails when chat_tell()'s words are not escaped",
   fails(broken("R/chat.R", sub1('paste0("- ", md_text(p), collapse = "\\n") else md_text(p)', 'paste0("- ", p, collapse = "\\n") else p')), "11"))
ok("rule 11 fails when a suggestion is drawn without escaping",
   fails(broken("R/chat.R", sub1('htmltools::htmlEscape(texts, attribute = TRUE)', 'texts')), "11"))
ok("rule 12 fails when a pressed suggestion is logged as the analyst's own message",
   fails(broken("R/chat.R", sub1('"suggestion" else "you"', '"you" else "you"')), "12"))
ok("rule 9 fails when a tool file submits text into the chat's box",
   fails(broken("R/tool_template.R", function(t) paste0(t, '\nask_for <- function(x) shinychat::update_chat_user_input("chat", value = x, submit = TRUE)\n')), "9"))
ok("rule 12 fails when offered texts are compared untrimmed",
   fails(broken("R/chat.R", sub1('union(shiny::isolate(state$chat_offered), trimws(texts))', 'union(shiny::isolate(state$chat_offered), texts)')), "12"))
ok("rule 12 fails when a text chat_send() sends is not recorded as offered",
   fails(broken("R/chat.R", sub1('      offer(pending)', '      invisible(pending)')), "12"))
ok("rule 12 fails when the verbatim check counts a pressed suggestion as the analyst's words",
   fails(broken("R/fields.R", sub1('if (!identical(m$who, "you")) return(NULL)', 'if (!m$who %in% c("you", "suggestion")) return(NULL)')), "12"))
ok("rule 13 fails when a proposal over a confirmed value takes it out of use",
   fails(broken("R/fields.R", sub1(' else if (identical(s$status, "proposed")) s$applied', '')), "13"))
# T6 Part B: the weight with holds = FALSE, in a copy only (no field of the real template has it).
unheld = sub1('gated = TRUE, needs = "data", required = TRUE))', 'gated = TRUE, needs = "data", required = TRUE, holds = FALSE))')
unheld_dir = function(dir) {
  p = file.path(dir, "R", "fields_template.R")
  writeLines(unheld(paste(readLines(p, warn = FALSE), collapse = "\n")), p)
  dir
}
ok("rule 13 passes on a copy whose gated weight has holds = FALSE",
   local({ r = contract_check(broken("R/fields_template.R", unheld), template_dir = TEMPLATE); isTRUE(r$ok[r$rule == "13"]) }))
ok("rule 13 fails when a field with holds = FALSE keeps its confirmed value beside a proposal",
   fails(unheld_dir(broken("R/fields.R", sub1(' && field_holds(f)', ''))), "13"))
ok("rule 13 fails when a refused Approve drops the confirmed value",
   fails(broken("R/fields.R", sub1('  if (length(bad)) return(paste("Nothing was approved.", bad))',
                                   '  if (length(bad)) { purrr::walk(waiting, function(f) { slots = state$fields; slots[[f$id]]$applied = NULL; state$fields <- slots }); return(paste("Nothing was approved.", bad)) }')), "13"))

# ---- 4. the engine --------------------------------------------------------------------------

st_new = function() isolate(appenv$new_state())

isolate({
  s = st_new()
  ok("the first field to ask about is the data file", identical(field_next(APP_FIELDS, s)$id, "data"))
  ok("a field whose needs are not applied is refused", length(field_set(s, APP_FIELDS, "weight", "wt")) == 1L)
  field_set(s, APP_FIELDS, "data", "example.csv")
  ok("a value not among the allowed ones is refused, naming them",
     grepl("not one of the allowed values", field_set(s, APP_FIELDS, "weight", "nonesuch")))
  ok("a text column cannot be the weight", grepl("not numeric", field_set(s, APP_FIELDS, "weight", "region")))
  ok("a weight with zeros or negatives is refused", grepl("zero or negative", field_set(s, APP_FIELDS, "weight", "wt_raw")))
  ok("a passing gated value is proposed, not applied, and the card shows it proposed",
     !length(field_set(s, APP_FIELDS, "weight", "wt")) && identical(field_slot(s, "weight")$status, "proposed") &&
       is.null(field_value(s, "weight")) && is.null(weighted_count(s)) &&
       identical(card_state("weight", APP_FIELDS, s), "proposed"))
  ok("field_confirm() applies it; the weighted count still waits for the analyst's Approve (T8)",
     !length(field_confirm(s, APP_FIELDS, "weight")) && identical(field_value(s, "weight"), "wt") &&
       is.null(weighted_count(s)) && identical(card_state("weight", APP_FIELDS, s), "confirmed"))
  s$files <- c(s$files, list(other.csv = example_data(40L)))
  field_set(s, APP_FIELDS, "data", "other.csv")
  ok("changing the data file makes the weight stale: not used, and its card says so",
     is.null(field_value(s, "weight")) && is.null(weighted_count(s)) &&
       identical(card_state("weight", APP_FIELDS, s), "stale") && identical(field_next(APP_FIELDS, s)$id, "context"))
  ok("every step is in the decision log, refusals included",
     nrow(log_table(s$log)) == 8L && sum(grepl("^refused", log_table(s$log)$Event)) == 4L &&
       any(log_table(s$log)$Event == "confirmed"))
})

ok("the declaration check names a field without ask, check or gated",
   identical(fields_problems(list(list(id = "x", card = "c", label = "X", type = "text", needs = character(0), required = TRUE))),
             c("Field 'x' lacks ask", "Field 'x' lacks check", "Field 'x' lacks gated")))

# The chat, driven with a stub that replays replies in order.
replay = function(replies) {
  i = 0L
  structure(function(prompt, system_prompt) {
    i <<- i + 1L
    assign("last_prompt", prompt, envir = globalenv())
    replies[[min(i, length(replies))]]
  }, count = function() i)
}
chat_drive = function(replies, setup = function(s) NULL, messages = "Hello", evidence = NULL, server = mod_chat_server) {
  out = NULL
  ask = replay(replies)
  testServer(server, args = list(state = st_new(), fields = APP_FIELDS, facts = tool_facts, ask = ask, evidence = evidence), {
    setup(state)
    session$flushReact()
    purrr::walk(messages, function(m) session$setInputs(chat_user_input = m))
    out <<- list(state = state, log = state$chat_log, calls = attr(ask, "count")(), last = state$chat_last)
  })
  out
}

d = chat_drive(list(list(type = "ask", text = "Which file?", field = "data")))
ok("the chat opens with the first field's question, before any message",
   identical(d$log[[1]]$who, "chat") && identical(d$log[[1]]$text, APP_FIELDS[[1]]$ask))
ok("the reply format says a map is a JSON object, not a string", grepl("For a map the value is a JSON object", CHAT_FORMAT, fixed = TRUE))
ok("an ask is shown as it came", identical(d$log[[3]]$text, "Which file?") && d$calls == 1L)
ok("every message of the chat's is sent to shinychat through md_text(): the opening question and the reply",
   identical(d$log[[1]]$shown, md_text(APP_FIELDS[[1]]$ask)) && identical(d$log[[3]]$shown, md_text("Which file?")) &&
     is.null(d$log[[2]]$shown))

# md_text(), as chaRt's smoke test checks it, and the cases a reply or a label can bring.
ok("md_text() keeps a '<' or '&' from starting a tag", identical(md_text("a <b> & c"), "a &lt;b&gt; &amp; c"))
ok("md_text() keeps markdown from starting: a link, an image, emphasis, code, a heading",
   identical(md_text("[x](javascript:alert)"), "\\[x\\]\\(javascript\\:alert\\)") &&
     identical(md_text("# *b* `c` ![i](u)"), "\\# \\*b\\* \\`c\\` \\!\\[i\\]\\(u\\)"))
ok("md_text() keeps an address from becoming a link",
   identical(md_text("http://x.org"), "http<span>\\:</span>\\/\\/x\\.org") && identical(md_text("www.x.org"), "www<span>\\.</span>x\\.org") &&
     identical(md_text("a@b"), "a<span>@</span>b"))
evil_label = "Weight <img src=x onerror=alert(1)> [see](javascript:alert(1)) **now**"
evil_fields = purrr::map(APP_FIELDS, function(f) if (identical(f$id, "weight")) utils::modifyList(f, list(label = evil_label)) else f)
evil = NULL
testServer(mod_chat_server, args = list(state = st_new(), fields = evil_fields, facts = tool_facts,
                                        ask = replay(list(list(type = "set", text = "<script>alert(1)</script> See [here](http://x.org).",
                                                               field = "weight", value = "wt")))), {
  field_set(state, evil_fields, "data", "example.csv")
  session$flushReact()
  session$setInputs(chat_user_input = "wt is the weight.")
  evil <<- utils::tail(purrr::keep(state$chat_log, function(m) identical(m$who, "chat")), 1)[[1]]$shown
})
ok("a reply holding HTML and markdown links, and a note holding a label with them, are shown as text",
   startsWith(evil, md_text("<script>alert(1)</script> See [here](http://x.org).")) &&
     grepl(paste0("\n\n*", md_text(paste0("Proposed for ", evil_label, "."))), evil, fixed = TRUE) &&
     !grepl("<(script|img)", evil) && !grepl("](", evil, fixed = TRUE) && !grepl("http:", evil, fixed = TRUE) && grepl("&lt;img", evil, fixed = TRUE))
ok("the prompt carries the fields, the facts and the next field, and no respondent row",
   grepl("FIELDS", last_prompt) && grepl("NEXT FIELD: context", last_prompt) && grepl("example.csv", last_prompt) &&
     !grepl("North,", last_prompt, fixed = TRUE))

d = chat_drive(list(list(type = "set", text = "The example file.", field = "data", value = "example.csv")))
ok("a set that passes is applied to a field that is not gated, marked as the chat's, with no note, and the reply ends with the next question",
   identical(isolate(field_value(d$state, "data")), "example.csv") && identical(isolate(field_slot(d$state, "data")$by), "chat") &&
     is.null(d$log[[3]]$note) && identical(d$log[[3]]$text, paste("The example file.", APP_FIELDS[[2]]$ask)))
d = chat_drive(list(list(type = "set", text = "Right. Shall I go on?", field = "data", value = "example.csv")))
ok("a set reply that asks its own question gets no second one", identical(d$log[[3]]$text, "Right. Shall I go on?"))

d = chat_drive(list(list(type = "set", text = "wt is the weight.", field = "weight", value = "wt")),
               setup = function(s) field_set(s, APP_FIELDS, "data", "example.csv"))
ok("a set on the gated field is proposed, not applied, and the chat's note points to Approve under R's summary",
   identical(isolate(field_slot(d$state, "weight")$status), "proposed") && is.null(isolate(field_value(d$state, "weight"))) &&
     is.null(isolate(weighted_count(d$state))) && grepl("It waits for your Approve, under the summary in the chat.", d$log[[3]]$note, fixed = TRUE))

d = chat_drive(list(list(type = "set", text = "region.", field = "weight", value = "region"),
                    list(type = "set", text = "wt then.", field = "weight", value = "wt")),
               setup = function(s) field_set(s, APP_FIELDS, "data", "example.csv"))
ok("a set that fails its check goes back to the model once with the reason, and the second, passing, is proposed",
   d$calls == 2L && grepl("not numeric", last_prompt) && grepl("YOUR LAST REPLY COULD NOT BE USED", last_prompt) &&
     identical(isolate(field_slot(d$state, "weight")$value), "wt") && grepl("not numeric", d$last$sent_back))

d = chat_drive(list(list(type = "set", text = "region.", field = "weight", value = "region")),
               setup = function(s) field_set(s, APP_FIELDS, "data", "example.csv"))
ok("a set that fails twice is shown as 'could not fill' and nothing is written",
   d$calls == 2L && identical(d$last$could_not, "weight") && grepl("^I could not fill Weight column", d$log[[3]]$text) &&
     identical(isolate(field_slot(d$state, "weight")$status), "empty"))

d = chat_drive(list(list(type = "explain", text = "The file has 999 rows."), list(type = "explain", text = "Still 999.")))
ok("a number not in the fields or facts is refused, and a second such reply becomes cannot",
   d$calls == 2L && identical(d$last$type, "cannot") && grepl("999", d$last$text))

# mod_chat_server(evidence =), T7. With evidence NULL a reply's numbers are checked
#   against the prompt, FIELDS, FACTS and the messages, as before: a count from
#   FACTS and a number the analyst typed pass, 999 does not. The same check is run
#   on a copy of chat.R whose default leaves FACTS out, and it must fail there.
T7_ROWS = nrow(isolate(st_new()$files$example.csv))
t7_default_ok = function(server) {
  with_data = function(s) field_set(s, APP_FIELDS, "data", "example.csv")
  a = chat_drive(list(list(type = "explain", text = paste("The file has", T7_ROWS, "rows."))), setup = with_data, server = server)
  b = chat_drive(list(list(type = "explain", text = "4321 is not a column.")), messages = "Is 4321 a column?", server = server)
  c = chat_drive(list(list(type = "explain", text = "The file has 999 rows."), list(type = "explain", text = "Still 999.")), server = server)
  a$calls == 1L && identical(a$last$type, "explain") && b$calls == 1L && identical(b$last$type, "explain") &&
    c$calls == 2L && identical(c$last$type, "cannot") && grepl("not in FIELDS or FACTS: 999", c$last$text, fixed = TRUE)
}
ok("with evidence NULL, a count from FACTS and a number the analyst typed pass, and 999 is refused, as before T7",
   t7_default_ok(mod_chat_server))
t7_broken = local({
  e = new.env(parent = globalenv())
  txt = paste(readLines("R/chat.R", warn = FALSE), collapse = "\n")
  new = sub("else paste(system, ftxt, ftext, last, msg)", "else paste(system, ftxt, last, msg)", txt, fixed = TRUE)
  if (identical(new, txt)) stop("The edit to chat.R changed nothing, so the test would prove nothing.", call. = FALSE)
  eval(parse(text = new), envir = e)
  e$mod_chat_server
})
ok("that check fails on a copy of chat.R whose default evidence leaves FACTS out", !t7_default_ok(t7_broken))
d = chat_drive(list(list(type = "explain", text = paste("The file has", T7_ROWS, "rows."))),
               setup = function(s) field_set(s, APP_FIELDS, "data", "example.csv"), evidence = function(s) character(0))
ok("with an evidence function, a count only in FACTS is sent back once naming the fault, then becomes 'No usable reply'",
   d$calls == 2L && identical(d$last$type, "cannot") && grepl("^No usable reply", d$last$text) &&
     grepl(CHAT_UNKNOWN_OWN, last_prompt, fixed = TRUE) && grepl(CHAT_UNKNOWN_OWN, d$last$text, fixed = TRUE))
d = chat_drive(list(list(type = "explain", text = "Use 4321.")), evidence = function(s) list("x", 4321))
ok("with an evidence function, a number it returns passes", d$calls == 1L && identical(d$last$type, "explain"))

d = chat_drive(list(list(type = "confirm", text = "Confirmed for you.", field = "weight")))
ok("there is no reply type that confirms: a 'confirm' reply becomes cannot",
   identical(d$last$type, "cannot") && grepl("not one of the reply types", d$last$text))

d = chat_drive(list(list(type = "set", text = "x", field = "nonesuch", value = "1")))
ok("a set for a field that does not exist is refused", identical(d$last$type, "cannot"))

# A value identical to the applied one changes nothing (T2b ruling 3).
isolate({
  s = st_new()
  field_set(s, APP_FIELDS, "data", "example.csv"); field_set(s, APP_FIELDS, "weight", "wt"); field_confirm(s, APP_FIELDS, "weight")
  n = length(s$log)
  p = field_set(s, APP_FIELDS, "weight", "wt", by = "chat")
  ok("setting the value already applied writes, withdraws and logs nothing, and says so",
     !length(p) && identical(attr(p, "note"), ALREADY_APPLIED) && identical(field_value(s, "weight"), "wt") &&
       identical(field_slot(s, "weight")$by, "analyst") && length(s$log) == n)
})
d = chat_drive(list(list(type = "set", text = "wt again.", field = "weight", value = "wt")),
               setup = function(s) { field_set(s, APP_FIELDS, "data", "example.csv"); field_set(s, APP_FIELDS, "weight", "wt")
                                     field_confirm(s, APP_FIELDS, "weight") })
ok("the chat's note on a value already applied says nothing was changed",
   identical(d$log[[3]]$note, paste(ALREADY_APPLIED, "Nothing was changed.")) && identical(isolate(field_value(d$state, "weight")), "wt"))

# A field's chat_check runs only on a value the chat sets (T2b, the quota ruling).
isolate({
  cf = purrr::map(APP_FIELDS, function(f) if (identical(f$id, "weight"))
    utils::modifyList(f, list(chat_check = function(value, state) if (!any(grepl("weight", analyst_words(state)))) "Ask them.")) else f)
  s = st_new()
  field_set(s, cf, "data", "example.csv")
  ok("a chat_check refuses a value the chat sets, and not one the analyst sets",
     identical(field_set(s, cf, "weight", "wt", by = "chat"), "Ask them.") && !length(field_set(s, cf, "weight", "wt", by = "analyst")) &&
       !length(fields_problems(cf)) &&
       identical(fields_problems(list(utils::modifyList(cf[[1]], list(chat_check = "x")))), "Field 'data' has a chat_check that is not a function"))
})

# A field asked only when another field has a given value (T3, QuestionR's job).
isolate({
  af = purrr::map(APP_FIELDS, function(f) if (identical(f$id, "context"))
    utils::modifyList(f, list(applies = function(state) identical(field_value(state, "data"), "other.csv"))) else f)
  s = st_new()
  before = field_next(af, s)$id
  field_set(s, af, "data", "example.csv")
  nx = field_next(af, s)$id
  refused = field_set(s, af, "context", "A survey of adults.", by = "analyst")
  ok("a field whose applies is FALSE is not asked, cannot be set, does not count on its card, and the chat is told",
     identical(before, "data") && identical(nx, "weight") && identical(refused, "'Survey context' does not apply now.") &&
       identical(card_state("data", af, s), "confirmed") &&
       grepl("context: Survey context .*does not apply now", fields_block(af, s)) &&
       !grepl("weight: .*does not apply now", fields_block(af, s)) && !length(fields_problems(af)) &&
       identical(fields_problems(list(utils::modifyList(af[[1]], list(applies = TRUE)))), "Field 'data' has an applies that is not a function"))
})

# R as a setter, with its reason (T2b ruling 4).
isolate({
  s = st_new()
  field_set(s, APP_FIELDS, "data", "example.csv")
  field_set(s, APP_FIELDS, "weight", "wt", by = "R", why = "a test reason")
  field_confirm(s, APP_FIELDS, "weight", by = "R", why = "a test reason")
  last = utils::tail(s$log, 1)[[1]]
  ok("a value R sets and confirms is logged as set by R, with why, and the card says so",
     identical(field_slot(s, "weight")$by, "R") && identical(last$by, "R") &&
       identical(last$event, "confirmed; set by the tool: a test reason") &&
       grepl("set by the tool: a test reason", utils::tail(s$log, 2)[[1]]$event, fixed = TRUE) &&
       grepl("(set by the tool: a test reason)", as.character(field_ui(NS("x"), field_by_id(APP_FIELDS, "weight"), s)), fixed = TRUE))
})

# An R error in the chat's handler ends in one message (T2b ruling 5).
err_log = NULL
testServer(mod_chat_server, args = list(state = st_new(), fields = APP_FIELDS, ask = replay(list()),
                                        facts = function(s) stop("R <failed> here\nsecond line")), {
  session$flushReact()
  session$setInputs(chat_user_input = "Hello")
  err_log <<- state$chat_log
})
ok("an R error in the chat's handler ends in one message, escaped, with the error's first line",
   length(err_log) == 3L && identical(err_log[[3]]$text, paste0(CHAT_R_ERROR, "R <failed> here")) &&
     identical(err_log[[3]]$shown, md_text(paste0(CHAT_R_ERROR, "R <failed> here"))))

# The fields module: a value filled by hand, and no Confirm on any card (Approve, in the chat, confirms).
testServer(mod_fields_server, args = list(state = st_new(), fields = APP_FIELDS), {
  field_set(state, APP_FIELDS, "data", "example.csv", by = "chat")
  field_set(state, APP_FIELDS, "weight", "wt", by = "chat")
  ok("before Approve the weight is not applied", is.null(field_value(state, "weight")))
  session$setInputs(confirm_weight = 1)
  ok("the fields module has no Confirm: an input named for one applies nothing", is.null(field_value(state, "weight")) &&
       identical(field_slot(state, "weight")$status, "proposed"))
  session$setInputs(in_context = "A made-up phone survey of adults, drawn at random.", use_context = 1)
  ok("a field filled by hand is applied and logged as the analyst's",
     identical(field_slot(state, "context")$by, "analyst") && identical(utils::tail(state$log, 1)[[1]]$event, "applied (not gated)"))
})

# The analyst's Approve, as the chat's strip gives it: the summary shown, then Approve (T8).
CONTEXT_TEXT = "A made-up phone survey of adults, drawn at random."
approve_all = function(s) {
  approval_shown(s, "all", approval_rows(APP_FIELDS, s, "all", template_summary))
  field_approve(s, APP_FIELDS, "all", template_summary)
}
fill_all = function(s) {
  field_set(s, APP_FIELDS, "data", "example.csv"); field_set(s, APP_FIELDS, "context", CONTEXT_TEXT)
  field_set(s, APP_FIELDS, "weight", "wt")
}
isolate({
  s = st_new(); fill_all(s)
  ok("Approve confirms the weight and R computes the weighted count from it",
     !length(approve_all(s)) && identical(field_value(s, "weight"), "wt") &&
       isTRUE(all.equal(weighted_count(s)$total, sum(example_data()$wt))))
})

# The report.
isolate({
  s = st_new()
  fill_all(s); approve_all(s)
  f = tempfile(fileext = ".html")
  report_html(f, "Test report", list(list(title = "The weighted count", body = result_body(weighted_count(s)))),
              s$log, METHOD_LIMITS)
  h = paste(readLines(f, warn = FALSE), collapse = "\n")
  ok("the report carries no classification band, and has the result, the decision log and the limits",
     !grepl("UNCLASSIFIED", h) && !grepl("#b40404", h, fixed = TRUE) &&
       grepl("Decision log", h) && grepl("confirmed", h) && grepl("Limits", h) && grepl("sum to", h))
  ok("without tabs the report is the one long page: no dashboard styles or script",
     !grepl("const TABS", h, fixed = TRUE) && !grepl("nav.tabs", h, fixed = TRUE))
  template_report(f, s)
  h = paste(readLines(f, warn = FALSE), collapse = "\n")
  h2 = gsub("</?h2>", "", regmatches(h, gregexpr("<h2>[^<]*</h2>", h))[[1]])
  go = gsub("data-go=\"|\"", "", regmatches(h, gregexpr("data-go=\"[^\"]*\"", h))[[1]])
  ok("the template's own report is a dashboard: tiles, briefs, every section under a tab, every link to a tab",
     lengths(regmatches(h, gregexpr("class=\"tile\"", h, fixed = TRUE))) == 3 &&
       lengths(regmatches(h, gregexpr("class=\"brief\"", h, fixed = TRUE))) == 3 &&
       grepl("const TABS = {\"Summary\":[\"Summary\"]", h, fixed = TRUE) &&
       setequal(h2, unlist(TEMPLATE_TABS)) && length(go) == 3 && all(go %in% names(TEMPLATE_TABS)) && grepl("sum to", h))
})

# The key box, the JSON reading, one call with a stubbed endpoint.
fake_models = function(ids) function(base_url, api_key) data.frame(id = ids)
ok("the connection check names the model when it is listed",
   isTRUE(check_connection("k", list_models = fake_models("claude-sonnet-5-5"))$ok))
ok("the connection check says so when the model is not listed",
   !check_connection("k", list_models = fake_models("other"))$ok)
ok("with the server's key the key box takes no key, says so, and the session uses the server's key",
   local({
     ui = as.character(mod_key_ui("key", server_key = TRUE))
     old = Sys.getenv(APP_LLM$key_var, unset = NA)
     on.exit(if (is.na(old)) Sys.unsetenv(APP_LLM$key_var) else do.call(Sys.setenv, rlang::set_names(list(old), APP_LLM$key_var)))
     do.call(Sys.setenv, rlang::set_names(list("server-key-not-real"), APP_LLM$key_var))
     ok("a key in the environment is not used by a copy with a key box: only a pasted key",
        identical(key_in_force("no-such-session"), ""))
     assign("SERVER_KEY", TRUE, envir = globalenv())
     on.exit(rm("SERVER_KEY", envir = globalenv()), add = TRUE)
     used = NULL
     shiny::testServer(mod_key_server, args = list(state = reactiveValues(key_ok = FALSE), server_key = TRUE,
                                                   check = function(k) { used <<- k; list(ok = TRUE, message = "Connected.") }), {
       session$setInputs(key = "visitor-key", save = 1)
       used <<- c(used, key_in_force(session$token))
     })
     !grepl("password|Paste your key", ui) && grepl("server's own key", ui) && identical(unique(used), "server-key-not-real")
   }))
ok("a copy open to anyone: the banner is the AI label, and an empty logo name draws no logo",
   local({
     h = as.character(app_shell("T", "t", "", "", "https://x", list(nav_panel("A", "a")), ai_label = "AI assistant. It can be wrong."))
     grepl('class="app-banner ai" role="note">AI assistant. It can be wrong.', h, fixed = TRUE) && !grepl("app-logo", h)
   }))
ok("a reply wrapped in prose, with a stray quote and no closing brace, is still read",
   identical(parse_json_block('Here: {"type": "ask", "text": "Is "wt" right?", "field": "weight"')$field, "weight"))
n = 0L
flaky = function(system_prompt, user, key) { n <<- n + 1L; if (n == 1L) "no json at all" else '{"type": "ask", "text": "ok", "field": "data"}' }
ok("llm_json() asks once more after a reply with no JSON", identical(llm_json("p", "s", "k", complete = flaky)$field, "data") && n == 2L)
n = 0L
refused = function(system_prompt, user, key) { n <<- n + 1L; rlang::abort("HTTP 401", class = "llm_client_error") }
# A failed call's error gives the status and none of the reply's words, which can quote the prompt.
llm_failed = function(status, body) {
  httr2::local_mocked_responses(function(req)
    httr2::response(status_code = status, headers = list("content-type" = "application/json"), body = charToRaw(body)))
  tryCatch({ llm_complete("s", "RESPONDENT 123-45-6789", "k"); "no error" }, error = conditionMessage)
}
local({
  quoted = "{\"type\": \"error\", \"error\": {\"type\": \"x\", \"message\": \"cannot parse RESPONDENT 123-45-6789\"}}"
  said = purrr::map_chr(c(400L, 401L, 404L, 529L), llm_failed, body = quoted)
  said = c(said, llm_failed(200L, "RESPONDENT 123-45-6789"))
  ok("a failed call's error has the status and none of the endpoint's words",
     !any(grepl("RESPONDENT|123-45|cannot parse|no error", said)) &&
       all(purrr::map2_lgl(c("HTTP 400", "HTTP 401", "HTTP 404", "HTTP 529"), said[1:4], grepl, fixed = TRUE)) &&
       identical(said[5], "The call to the model failed."))
})
ok("a refused request is not sent again", inherits(tryCatch(llm_json("p", "s", "k", complete = refused), error = function(e) e), "error") && n == 1L)
ok("the number check accepts a figure given, or as a percentage, and nothing else",
   !length(unknown_numbers("207.0 and 31%", "sum 207.04, share 0.312")) && identical(unknown_numbers("208", "207.04"), "208"))
ok("the reflexes are read (the interviewer's first, then the tool's), hold DESIGN section 8, items 1, 2 and 4, and send no digit and no source",
   local({
     rx = read_reflexes()
     ids = purrr::map_chr(rx$reflexes, "id")
     p = chat_system_prompt(rx)
     identical(ids[1], "one_field_at_a_time") && "weights" %in% ids &&
       all(c("confirm_is_the_analysts", "design_comes_from_the_producer", "hypotheses_come_first") %in% ids) &&
       !grepl("[0-9]", p) && !grepl("DESIGN section|Source", p)
   }))

# ---- T1b: the analyst's own words, "not known", the order of events ------------------------

# Item 3: a text field holds the analyst's own words.
ok("a text field is verbatim by default, and the chat is told to set exactly what was typed",
   field_verbatim(field_by_id(APP_FIELDS, "context")) && !field_verbatim(field_by_id(APP_FIELDS, "data")) &&
     grepl("own words", isolate(fields_block(APP_FIELDS, st_new()))))
said = "It is a made-up phone survey of adults in one city, selected by random digit dialling."
d = chat_drive(list(list(type = "set", text = "Recorded.", field = "context",
                         value = "Made-up phone survey of adults in one city, selected by RDD."),
                    list(type = "set", text = "Recorded in your words.", field = "context", value = said)),
               messages = said)
ok("a chat set that rewords the analyst is sent back with the reason, and their exact words are applied",
   d$calls == 2L && grepl(VERBATIM_REASON, last_prompt, fixed = TRUE) &&
     identical(isolate(field_value(d$state, "context")), said) && identical(isolate(field_slot(d$state, "context")$by), "chat"))
d = chat_drive(list(list(type = "set", text = "Recorded.", field = "context",
                         value = "it is a made-up   PHONE survey of adults in one city")),
               messages = said)
ok("word for word ignores case and runs of white space, and a part of what was typed is accepted",
   d$calls == 1L && !is.null(isolate(field_value(d$state, "context"))))
d = chat_drive(list(list(type = "set", text = "x", field = "context", value = "A survey of adults chosen at random."),
                    list(type = "set", text = "x", field = "context", value = "A survey of adults chosen at random.")),
               messages = said)
ok("words the analyst did not type, sent twice, are not written and the field is left for the analyst",
   identical(d$last$could_not, "context") && identical(isolate(field_slot(d$state, "context")$status), "empty"))
isolate({
  s = st_new()
  ok("a value typed by hand on the card is the analyst's and is not checked for verbatim",
     !length(field_set(s, APP_FIELDS, "context", "Reworded by hand, not in any chat message.", by = "analyst")))
})

# Item 4: "not known" is an answer.
UF = list(
  list(id = "mode", card = "c", label = "Mode", ask = "How were people interviewed?", type = "choice",
       choices = function(state) c("Phone", "Web", "Not known"), check = function(value, state) NULL,
       gated = FALSE, needs = character(0), required = TRUE, unknown = "Not known"),
  list(id = "deff", card = "c", label = "Design effect", ask = "Is a design effect documented?", type = "number",
       check = function(value, state) if (value < 1) "A design effect is at least one.",
       gated = FALSE, needs = character(0), required = TRUE, unknown = "Not known"),
  list(id = "why", card = "c", label = "Reason", ask = "Why?", type = "text",
       check = function(value, state) NULL, gated = FALSE, needs = character(0), required = TRUE, unknown = NULL))
isolate({
  s = reactiveValues(fields = fields_init(UF), log = list(), chat_log = list())
  ok("a field's not-known value is stored, for a choice (one of its values) and for a number", 
     !length(fields_problems(UF)) && !length(field_set(s, UF, "mode", "Not known")) &&
       !length(field_set(s, UF, "deff", "Not known")) && identical(field_value(s, "deff"), "Not known"))
  UF0 = list(modifyList(UF[[2]], list(unknown = NULL)))
  s0 = reactiveValues(fields = fields_init(UF0), log = list(), chat_log = list())
  ok("a field with unknown = NULL does not take not known as a pass: its type and check still apply",
     length(field_set(s0, UF0, "deff", "Not known")) == 1L && is.null(field_value(s0, "deff")))
  b = fields_block(UF, s)
  ok("fields_block() tells the model which fields accept not known, and which cannot go on without an answer",
     grepl("Mode.*accepts not known as: Not known", b) && grepl("Reason.*cannot go on without an answer", b))
  ok("the chat may set a verbatim field to its not-known value though the analyst did not type it",
     !length(field_check(UF[[2]], "Not known", s, by = "chat")) &&
       !length(field_check(modifyList(UF[[3]], list(unknown = "Not known")), "Not known", s, by = "chat")))
})
ok("the declaration check names an unknown that is not one piece of text, and a verbatim that is not TRUE or FALSE",
   identical(fields_problems(list(modifyList(UF[[1]], list(unknown = c("a", "b"), verbatim = "yes")))),
             c("Field 'mode' has a verbatim that is not TRUE or FALSE", "Field 'mode' has an unknown that is not one piece of text or NULL")))
ok("the template's context field cannot go on without an answer (unknown = NULL)",
   is.null(field_by_id(APP_FIELDS, "context")$unknown) && "unknown" %in% names(field_by_id(APP_FIELDS, "context")))

# Item 6: the log records whether a result had been shown.
testServer(mod_tool_server, args = list(state = st_new()), {
  fill_all(state); approve_all(state)
  ok("before a result is drawn, the log says no value was set after results",
     !isTRUE(state$results_shown) && all(log_table(state$log)$`After results` == "no"))
  invisible(output$cards)
  ok("drawing the result marks results as shown", isTRUE(state$results_shown))
  # (Setting "wt" again would change nothing and log nothing, so a value R refuses is set: it is logged.)
  field_set(state, APP_FIELDS, "weight", "region")
  lt = log_table(state$log)
  ok("a value set after a result was shown is logged with After results = yes, and earlier ones keep no",
     identical(utils::tail(lt$`After results`, 1), "yes") && identical(lt$`After results`[1], "no"))
  f = tempfile(fileext = ".html")
  report_html(f, "T", list(), state$log, METHOD_LIMITS)
  ok("the report's log table has the column After results", grepl("After results", paste(readLines(f, warn = FALSE), collapse = "")))
})

# T2a: maps with several values, a tool's own controls, an example for the contract test.
ok("a map entry with several values is written as one entry",
   identical(format_value(list(items = c("a", "b"), complete = "yes")), "items = a, b; complete = yes"))
isolate({
  s = st_new(); field_set(s, APP_FIELDS, "data", "example.csv"); field_set(s, APP_FIELDS, "weight", "wt")
  h = as.character(field_ui(NS("fields"), field_by_id(APP_FIELDS, "weight"), s, control = tags$p("OWN CONTROL")))
  ok("field_ui() with the tool's own control draws it instead of the input and its button, with no Confirm",
     grepl("OWN CONTROL", h) && !grepl("fields-use_weight", h) && !grepl("fields-in_weight", h) &&
       !grepl("confirm_weight", h) && grepl(FIELD_WAITS_APPROVE, h, fixed = TRUE))
})
ok("the declaration check names an example that is not a function",
   identical(fields_problems(list(modifyList(UF[[3]], list(example = "x")))), "Field 'why' has an example that is not a function"))

# T2b: field_clear(), and a prepare that runs before the example.
isolate({
  s = st_new(); field_set(s, APP_FIELDS, "data", "example.csv")
  n0 = length(s$log)
  cleared = field_clear(s, APP_FIELDS, "data", "a test")
  ok("field_clear() empties a field and logs why; an empty field is left alone",
     isTRUE(cleared) && is.null(field_value(s, "data")) && identical(field_slot(s, "data")$status, "empty") &&
       identical(utils::tail(s$log, 1)[[1]]$event, "cleared: a test") && length(s$log) == n0 + 1L &&
       !isTRUE(field_clear(s, APP_FIELDS, "data", "again")) && length(s$log) == n0 + 1L)
  ran = FALSE
  g = modifyList(UF[[3]], list(prepare = function(state) ran <<- TRUE))
  passing_value(g, s)
  ok("the contract test runs a field's prepare before looking for a passing value; the declaration check names one that is not a function",
     ran && identical(fields_problems(list(modifyList(UF[[3]], list(prepare = 1)))), "Field 'why' has a prepare that is not a function"))
})

ok("call_name() reads a call whose function is itself a call, such as purrr::map(...)(...)",
   identical(call_name(quote(purrr::partial(f)(x))), "") && identical(call_name(quote(bslib::page_navbar(x))), "page_navbar"))

# T6: a confirmed value stays applied while a proposal over it waits.
T6F = list(
  list(id = "a", card = "c", label = "A", ask = "A?", type = "choice", choices = function(state) c("a1", "a2"),
       check = function(value, state) NULL, gated = TRUE, needs = character(0), required = TRUE),
  list(id = "b", card = "c", label = "B", ask = "B?", type = "choice", choices = function(state) c("b1", "b2"),
       check = function(value, state) if (isTRUE(state$refuse_b)) "Refused for the test.", gated = TRUE, needs = "a", required = TRUE))
isolate({
  s = reactiveValues(fields = fields_init(T6F), log = list(), chat_log = list(), refuse_b = FALSE)
  field_set(s, T6F, "a", "a1"); field_confirm(s, T6F, "a")
  field_set(s, T6F, "b", "b1"); field_confirm(s, T6F, "b")
  field_set(s, T6F, "b", "b2")
  ok("T6: a proposal over a confirmed value leaves it applied; the field counts as applied and is not next",
     identical(field_value(s, "b"), "b1") && identical(field_slot(s, "b")$status, "proposed") &&
       is.null(field_next(T6F, s)) && identical(card_state("c", T6F, s), "proposed"))
  h = as.character(field_ui(NS("f"), T6F[[2]], s))
  ok("T6: the card says the value in use and the value waiting for Approve",
     grepl("In use (set by you): b1. Waiting for your Approve, proposed by you: b2.", h, fixed = TRUE) && !grepl("f-confirm_b", h))
  ok("T6: the chat's fields block names the applied value and says a proposal waits",
     grepl("b: B .*applied: b1; a proposal by analyst waits for Approve: b2", fields_block(T6F, s)))
  s$refuse_b <- TRUE
  ok("T6 item 2: a refused Confirm leaves the confirmed value applied", length(field_confirm(s, T6F, "b")) == 1L &&
       identical(field_value(s, "b"), "b1") && identical(field_slot(s, "b")$status, "proposed"))
  s$refuse_b <- FALSE
  ok("T6 item 2: Confirm makes the proposal the applied value and drops the old one",
     !length(field_confirm(s, T6F, "b")) && identical(field_value(s, "b"), "b2") && is.null(field_slot(s, "b")$applied))
  field_set(s, T6F, "a", "a2")
  ok("T6 item 4: a proposal waiting on a need does not make the field that needs it stale",
     identical(field_value(s, "a"), "a1") && identical(field_value(s, "b"), "b2") && !field_stale(T6F[[2]], s) &&
       identical(field_basis(T6F[[2]], s), list(a = "a1")))
  field_confirm(s, T6F, "a")
  ok("T6 item 4: the need's Confirm does: the dependent goes stale and is not used",
     identical(field_value(s, "a"), "a2") && field_stale(T6F[[2]], s) && is.null(field_value(s, "b")) &&
       identical(field_next(T6F, s)$id, "b"))
  field_set(s, T6F, "b", "b1")
  ok("T6: a stale confirmed value is not used beside a new proposal", is.null(field_value(s, "b")))
  field_set(s, T6F, "a", "a1")
  n0 = length(s$log)
  p = field_set(s, T6F, "a", "a2")
  ok("T6 item 5: setting the applied value again withdraws the proposal; the applied value stays; it is logged as withdrawn",
     !length(p) && identical(attr(p, "note"), PROPOSAL_WITHDRAWN) && identical(field_slot(s, "a")$status, "confirmed") &&
       identical(field_value(s, "a"), "a2") && is.null(field_slot(s, "a")$applied) && length(s$log) == n0 + 1L &&
       startsWith(utils::tail(s$log, 1)[[1]]$event, "withdrawn") && identical(utils::tail(s$log, 1)[[1]]$value, "a1"))
  ok("T6 item 5: with nothing waiting, the same value again is still only already applied",
     identical(attr(field_set(s, T6F, "a", "a2"), "note"), ALREADY_APPLIED) && length(s$log) == n0 + 1L)
  field_set(s, T6F, "a", "a1")
  ok("T6 item 3: field_clear() empties both the proposal and the value in use",
     isTRUE(field_clear(s, T6F, "a", "a test")) && is.null(field_value(s, "a")) && is.null(field_slot(s, "a")$applied) &&
       identical(field_slot(s, "a")$status, "empty"))
})

# T6 Part B: holds = FALSE, on a field built here.
isolate({
  T6H = list(modifyList(T6F[[1]], list(holds = FALSE)))
  s = reactiveValues(fields = fields_init(T6H), log = list(), chat_log = list())
  field_set(s, T6H, "a", "a1"); field_confirm(s, T6H, "a")
  field_set(s, T6H, "a", "a2")
  ok("T6 Part B: with holds = FALSE, a proposal over a confirmed value takes it out of use until it is confirmed, as before T6; waiting, it is not asked again",
     is.null(field_value(s, "a")) && is.null(field_slot(s, "a")$applied) && is.null(field_next(T6H, s)) &&
       grepl("Proposed by you: a2. It is not applied until you press Approve, in the chat.", as.character(field_ui(NS("f"), T6H[[1]], s)), fixed = TRUE))
  n0 = length(s$log)
  p = field_set(s, T6H, "a", "a1")
  ok("T6 Part B: with holds = FALSE, setting the old value again proposes it: nothing to withdraw to",
     !length(p) && is.null(attr(p, "note")) && identical(field_slot(s, "a")$status, "proposed") && is.null(field_value(s, "a")) &&
       identical(utils::tail(s$log, 1)[[1]]$event, "proposed, awaiting confirm") && length(s$log) == n0 + 1L)
  ok("T6 Part B: Confirm applies it",
     !length(field_confirm(s, T6H, "a")) && identical(field_value(s, "a"), "a1"))
  ok("the declaration check names a holds that is not TRUE or FALSE",
     identical(fields_problems(list(modifyList(T6F[[1]], list(holds = "no")))), "Field 'a' has a holds that is not TRUE or FALSE") &&
       !length(fields_problems(T6H)))
})

# ---- T8: the interview, one Approve, start over ----------------------------------------------

# 5a. Each new rule, and the changed ones, fail when broken in a copy.
# Section 4 defined its own chat_drive(), over the contract's: the contract is read again.
source("tests/contract.R")
ok("rule 4 fails when the tool draws its own Approve button",
   fails(broken("R/tool_template.R", function(t) paste0(t, '\nmy_ok <- function() actionButton("ok2", "Approve")\n')), "4"))
ok("rule 4 fails when the tool draws its own Start over link",
   fails(broken("R/tool_template.R", function(t) paste0(t, '\nmy_again <- function() actionLink("again", "Start over")\n')), "4"))
ok("rule 6 fails when Approve confirms nothing (the gate driven through the strip)",
   fails(broken("R/fields.R", sub1('refused(f, field_confirm(state, fields, f$id, event = "confirmed by Approve"))', 'refused(f, character(0))')), "6"))
ok("rule 14 fails when a model reply approves",
   fails(broken("R/chat.R", sub1("      state$chat_last <- rep\n", "      state$chat_last <- rep\n      field_approve(state, fields, fields_stages(fields)[1], summary_extra)\n")), "14"))
ok("rule 14 fails when an Approve for values changed after the summary is accepted",
   fails(broken("R/fields.R", sub1("  if (is.null(shown) || !identical(shown, approval_rows(fields, state, stage, summary_extra))) return(APPROVE_CHANGED)\n", "")), "14"))
ok("rule 14 fails when a later change does not end the approval",
   fails(broken("R/fields.R", sub1("!is.null(a) && identical(a$snapshot, approval_snapshot(fields, state, stage)) &&", "!is.null(a) &&")), "14"))
ok("rule 14 fails when a proposal waiting on a field that holds ends the approval",
   fails(broken("R/fields.R", sub1("purrr::map(fs, function(f) field_value(state, f$id))", "purrr::map(fs, function(f) field_slot(state, f$id)$value)")), "14"))
ok("rule 14 fails when R posts more than one summary for a ready stage",
   fails(broken("R/chat.R", sub1("      r_tell(summary_text(st, rows), SUMMARY_NOTE)", "      r_tell(summary_text(st, rows), SUMMARY_NOTE); r_tell(summary_text(st, rows))")), "14"))
ok("rule 14 fails when R's summary asks the model",
   fails(broken("R/chat.R", sub1("      approval_shown(state, st, rows)\n", "      approval_shown(state, st, rows)\n      try(ask(\"summary\", \"\"), silent = TRUE)\n")), "14"))
ok("rule 14 fails when the summary's labels are not escaped",
   fails(broken("R/chat.R", sub1("      r_tell(summary_text(st, rows), SUMMARY_NOTE)", "      log_show(list(who = \"tool\", text = paste(unlist(summary_text(st, rows)), collapse = \" \")), paste(unlist(summary_text(st, rows)), collapse = \" \")); approval_shown(state, st, rows)")), "14"))
ok("rule 14 fails when a tool file calls field_approve()",
   fails(broken("R/tool_template.R", function(t) paste0(t, '\nauto_ok <- function(state) field_approve(state, APP_FIELDS, "all")\n')), "14"))
two_stage = sub1('gated = TRUE, needs = "data", required = TRUE))', 'gated = TRUE, needs = "data", required = TRUE, stage = "weight"))')
ok("rule 14 passes on a copy with two stages (the weight a stage of its own)",
   local({ r = contract_check(broken("R/fields_template.R", two_stage), template_dir = TEMPLATE); isTRUE(r$ok[r$rule == "14"]) }))
ok("rule 14 fails on that copy when a later stage is ready before an earlier one is approved",
   fails(local({
     d = broken("R/fields.R", sub1("    all(purrr::map_lgl(stages_before(fields, stage), function(b) approval_holds(state, fields, b))) &&\n    !any(", "    !any("))
     p = file.path(d, "R", "fields_template.R"); writeLines(two_stage(paste(readLines(p, warn = FALSE), collapse = "\n")), p); d
   }), "14"))
ok("rule 15 fails when a start-over phrase goes to the model",
   fails(broken("R/chat.R", sub1("      if (restart_said(msg)) return(ask_restart())\n", "")), "15"))
ok("rule 15 fails when the strip's Start over resets without R's question",
   fails(broken("R/chat.R", sub1("observeEvent(input$restart_yes, {\n      if (!isTRUE(state$restart_asked)) return()\n", "observeEvent(input$restart_yes, {\n")), "15"))
ok("rule 15 fails when Keep going resets",
   fails(broken("R/chat.R", sub1("      r_tell(KEPT_GOING)", "      fields_restart(state, fields); r_tell(KEPT_GOING)")), "15"))
ok("rule 15 fails when LAST still holds what was said before a start over",
   fails(broken("R/chat.R", sub1("log_all[seq_along(log_all) >= (state$chat_from %||% 1L)]", "log_all")), "15"))
ok("rule 15 fails when the verbatim check counts words typed before a start over",
   fails(broken("R/fields.R", sub1("since = log[seq_along(log) >= (state$chat_from %||% 1L)]", "since = log")), "15"))
ok("rule 15 fails when start over does not raise restarts",
   fails(broken("R/fields.R", sub1("  state$restarts <- (state$restarts %||% 0L) + 1L\n", "")), "15"))
ok("rule 15 fails when a tool file calls fields_restart()",
   fails(broken("R/tool_template.R", function(t) paste0(t, '\nauto_again <- function(state) fields_restart(state, APP_FIELDS)\n')), "15"))
ok("rule 16 fails when the tab draws a card outside the hand route",
   fails(broken("R/tool_template.R", sub1("hand_route(fns, state, has_key = isTRUE(state$key_ok), cards = tagList(",
                                          "tagList(hand_route(fns, state, has_key = isTRUE(state$key_ok), cards = NULL), tagList(")), "16"))
ok("rule 16 fails when, with no key, the hand route does not say so",
   fails(broken("R/fields.R", sub1('if (!isTRUE(has_key)) tags$p(class = "app-hand-nokey", no_key),', '')), "16"))
llm_app = function(code) function(t) sub("shinyApp(ui, server)", paste0(code, "\n\nshinyApp(ui, server)"), t, fixed = TRUE)
ok("rule 17 fails when app.R assigns APP_LLM twice",
   fails(broken("app.R", llm_app('APP_LLM <- APP_LLM\nassign("APP_LLM", APP_LLM, envir = globalenv())')), "17"))
ok("rule 17 fails when app.R's APP_LLM lacks a part",
   fails(broken("app.R", llm_app('APP_LLM <- list(format = "anthropic", base_url = "https://x.org", key_var = "A_KEY", model = "m")')), "17"))
ok("rule 17 fails when a value of APP_LLM looks like a key",
   fails(broken("app.R", llm_app('APP_LLM <- utils::modifyList(APP_LLM, list(model = "sk-ant-api03-abcdefghijklmnopqrstuvwxyz"))')), "17"))
ok("rule 17 fails when a tool file assigns APP_LLM",
   fails(broken("R/tool_template.R", function(t) paste0(t, '\nmy_llm <- function() assign("APP_LLM", list(), envir = globalenv())\n')), "17"))
ok("rule 17 passes when app.R replaces APP_LLM once with the same parts, and the contract names it as the endpoint",
   local({
     d = broken("app.R", llm_app('APP_LLM <- utils::modifyList(APP_LLM, list(model = "claude-other"))'))
     out = utils::capture.output(r <- contract_check(d, template_dir = TEMPLATE))
     isTRUE(r$ok[r$rule == "17"]) && any(grepl("endpoint: anthropic at https://api.anthropic.com/v1, model claude-other, key from ANTHROPIC_API_KEY (set in app.R)", out, fixed = TRUE))
   }))
# The T8 fixes the tool workers found: a tool's own no-key line, own material given, the own-box exception.
ok("rule 16 passes on a copy whose tab gives its own no-key line (hand_route(no_key =))",
   local({
     d = broken("R/tool_template.R", sub1("hand_route(fns, state, has_key = isTRUE(state$key_ok), cards = tagList(",
                                          "hand_route(fns, state, has_key = isTRUE(state$key_ok), no_key = \"The assistant is not available now.\", cards = tagList("))
     r = contract_check(d, template_dir = TEMPLATE)
     isTRUE(r$ok[r$rule == "16"])
   }))
ok("rule 16 fails when the no-key line is empty",
   fails(broken("R/tool_template.R", sub1("hand_route(fns, state, has_key = isTRUE(state$key_ok), cards = tagList(",
                                          "hand_route(fns, state, has_key = isTRUE(state$key_ok), no_key = \"\", cards = tagList(")), "16"))
ok("rule 16 fails when the tab draws a field input outside the hand route once the analyst's own material is given",
   fails(broken("R/tool_template.R", sub1("hand_route(fns, state, has_key = isTRUE(state$key_ok), cards = tagList(",
                                          "(if (!is.null(field_value(state, \"data\"))) function(x) x else function(x) hand_route(fns, state, has_key = isTRUE(state$key_ok), cards = x))(tagList(")), "16"))
own_weight = sub1('gated = TRUE, needs = "data", required = TRUE))', 'gated = TRUE, needs = "data", required = TRUE, own_box = TRUE))')
ok("rule 6 still fails when a gated field is applied without Approve on a copy whose weight is an own box no field needs: the exception is only for one another field needs",
   fails(local({
     d = broken("R/fields.R", sub1('status = if (isTRUE(f$gated)) "proposed" else "confirmed"', 'status = "confirmed"'))
     p = file.path(d, "R", "fields_template.R"); writeLines(own_weight(paste(readLines(p, warn = FALSE), collapse = "\n")), p); d
   }), "6"))
ok("own_box_needed() exempts only a gated own box another field of its stage needs",
   local({
     e = list(field_stage = field_stage)
     f = list(list(id = "a", gated = TRUE, own_box = TRUE, needs = character(0)), list(id = "b", gated = TRUE, needs = "a"),
              list(id = "c", gated = TRUE, own_box = TRUE, needs = character(0)), list(id = "d", gated = FALSE, own_box = TRUE, needs = character(0)),
              list(id = "x", gated = TRUE, own_box = TRUE, needs = character(0), stage = "two"), list(id = "y", gated = FALSE, needs = "x"))
     identical(purrr::map_lgl(f, function(g) own_box_needed(e, f, g)), c(TRUE, FALSE, FALSE, FALSE, FALSE, FALSE))
   }))
# 5b. The engine: the interview is the only flow.
ok("mod_chat_ui() has the Start over button and the strip",
   local({ on = as.character(mod_chat_ui("chat")); grepl('id="chat-restart"', on, fixed = TRUE) && grepl('id="chat-strip"', on, fixed = TRUE) }))
ok("the reply format names Approve, not a Confirm on the card",
   grepl(CHAT_APPROVE_LINE, CHAT_FORMAT, fixed = TRUE) && !grepl("Confirm", CHAT_FORMAT, fixed = TRUE) &&
     identical(chat_system_prompt(read_reflexes()), paste0(reflexes_prompt(read_reflexes()), "\n\n", CHAT_FORMAT)))
ok("the declaration check names an own_box that is not TRUE or FALSE and a stage that is not one text",
   identical(fields_problems(list(modifyList(UF[[3]], list(own_box = "yes", stage = c("a", "b"))))),
             c("Field 'why' has an own_box that is not TRUE or FALSE", "Field 'why' has a stage that is not one piece of text")))
isolate({
  s = st_new()
  field_set(s, APP_FIELDS, "data", "example.csv"); field_set(s, APP_FIELDS, "weight", "wt")
  h = as.character(field_ui(NS("fields"), field_by_id(APP_FIELDS, "weight"), s))
  ok("a gated field's card only proposes: no Confirm, and it waits for Approve in the chat",
     !grepl("confirm_weight", h) && grepl(FIELD_WAITS_APPROVE, h, fixed = TRUE) && grepl('data-field="weight"', h, fixed = TRUE) &&
       grepl("It is not applied until you press Approve, in the chat.", h, fixed = TRUE))
  b = fields_block(APP_FIELDS, s)
  ok("FIELDS names Approve, has an APPROVAL line, and says the data is in its box",
     grepl("gated (needs the analyst's Approve)", b, fixed = TRUE) && grepl("awaiting Approve: wt", b, fixed = TRUE) &&
       grepl("APPROVAL: not yet", b, fixed = TRUE) && grepl("data: .*pasted in its box on the page: point to it", b) &&
       !grepl("Confirm", b, fixed = TRUE))
  key = as.character(hand_route(NS("fields"), s, tags$p("CARDS"), has_key = TRUE))
  nokey = as.character(hand_route(NS("fields"), s, tags$p("CARDS"), has_key = FALSE))
  s$hand_open <- TRUE
  open = as.character(hand_route(NS("fields"), s, tags$p("CARDS"), has_key = FALSE))
  ok("hand_route(): closed it is one link, after the no-key line when there is no key; open, the cards under Back to the interview",
     grepl("fields-hand_open", key) && !grepl("CARDS", key) && !grepl(HAND_NO_KEY, key, fixed = TRUE) &&
       regexpr(HAND_NO_KEY, nokey, fixed = TRUE) > 0 && regexpr(HAND_NO_KEY, nokey, fixed = TRUE) < regexpr("Fill in by hand", nokey, fixed = TRUE) &&
       grepl("CARDS", open) && grepl("fields-hand_close", open) && grepl("Back to the interview", open))
})
testServer(mod_fields_server, args = list(state = st_new(), fields = APP_FIELDS), {
  session$setInputs(hand_open = 1)
  a = isTRUE(state$hand_open)
  session$setInputs(hand_close = 1)
  ok("the fields module keeps the hand route open or closed from its two links", a && isFALSE(state$hand_open))
})

# Stages and the approval, on fields built here: a (gated, holds), b (gated, needs a), c (text), d an own box.
T8F = list(
  modifyList(T6F[[1]], list(stage = "one")),
  modifyList(T6F[[2]], list(stage = "two")),
  list(id = "c", card = "c", label = "C", ask = "C?", type = "text", check = function(value, state) NULL,
       gated = FALSE, needs = character(0), required = FALSE, stage = "one", verbatim = FALSE),
  list(id = "d", card = "c", label = "D", ask = "D?", type = "text", check = function(value, state) NULL,
       gated = FALSE, needs = character(0), required = TRUE, stage = "one", own_box = TRUE, verbatim = FALSE))
isolate({
  s = reactiveValues(fields = fields_init(T8F), log = list(), chat_log = list(), refuse_b = FALSE)
  got = chat_also(list(list(field = "c", value = "from the same answer"), list(field = "d", value = "x"),
                       list(field = "a", value = "a1"), list(field = "nope", value = "y")), T8F, s)
  ok("an answer's other values: also sets an empty field that is not gated, never a gated field or an own box",
     identical(got, "C: from the same answer") && identical(field_value(s, "c"), "from the same answer") &&
       identical(field_slot(s, "d")$status, "empty") && identical(field_slot(s, "a")$status, "empty"))
  # An extra value R refuses: sent back once, and on a second refusal left out and logged.
  T8E = c(T8F, list(list(id = "e", card = "c", label = "E", ask = "E?", type = "choice", choices = function(state) c("telephone", "web"),
                         check = function(value, state) NULL, gated = FALSE, needs = character(0), required = FALSE, stage = "one")))
  se = reactiveValues(fields = fields_init(T8E), log = list(), chat_log = list(), refuse_b = FALSE)
  bad = list(type = "set", text = "Good.", field = "c", value = "x", also = list(list(field = "e", value = "phone")))
  good = list(type = "set", text = "Good.", field = "c", value = "x", also = list(list(field = "e", value = "telephone")))
  pr = chat_problems(bad, "", T8E, se)
  replies = list(bad, good)
  calls = 0L
  r1 = chat_reply("p", "", T8E, se, function(p, sys) { calls <<- calls + 1L; replies[[calls]] })
  calls_twice = 0L
  r2 = chat_reply("p", "", T8E, se, function(p, sys) { calls_twice <<- calls_twice + 1L; bad })
  left = chat_also(r2$also, T8E, se)
  ok("an extra value the tool refuses is sent back once; refused again, the reply is used without it and the log says so",
     isTRUE(pr$extra) && grepl("'e'", pr$problem, fixed = TRUE) && !length(chat_problems(good, "", T8E, se)) &&
       calls == 2L && identical(r1$also[[1]]$value, "telephone") &&
       calls_twice == 2L && identical(r2$type, "set") && !length(left) && identical(field_slot(se, "e")$status, "empty") &&
       sum(purrr::map_lgl(se$log, function(l) identical(l$field, "e") && grepl("^refused", l$event))) == 1L)
  ok("a shown value ends its sentence once: no second full stop, none after a cut value's dots",
     identical(ended("services."), "services.") && identical(ended("cut st..."), "cut st...") && identical(ended("web"), "web."))
  ok("the chat is told to use what an earlier message already answered",
     grepl("an earlier message of the analyst in LAST already answered", CHAT_FORMAT, fixed = TRUE))
  s$chat_log = list(list(who = "chat", text = "Is this the Example Survey of the year before last?"), list(who = "you", text = "Yes, it is."))
  s2 = reactiveValues(chat_log = list(list(who = "chat", text = "Is this the Example Survey?"), list(who = "you", text = "No.")))
  ok("a plain yes to the chat's question makes its words the analyst's; a no does not",
     verbatim_found("the Example Survey", s) && !verbatim_found("the Example Survey", s2))
  s3 = reactiveValues(chat_log = list(list(who = "tool", text = "Is this the Example Survey?"), list(who = "you", text = "ok")))
  s4 = reactiveValues(chat_log = list(list(who = "you", text = "Ecuador like I already said, adults."),
                                      list(who = "you", text = "I do not expect higher trust in towns.")))
  ok("a yes to R's own question counts too; the analyst's words in order may leave out filler, never a negation",
     verbatim_found("the Example Survey", s3) && verbatim_found("Ecuador, adults", s4) && !verbatim_found("adults, Ecuador", s4) &&
       verbatim_found("higher trust in towns", s4) && !verbatim_found("I do expect higher trust", s4))
  s5 = reactiveValues(chat_log = list(list(who = "chat", text = "Noted.", note = "Applied. Next: Shall the search fit from two to six segments?"),
                                      list(who = "you", text = "yes")))
  ok("a yes to the question in R's note under the chat's reply makes the note's words the analyst's",
     verbatim_found("from two to six segments", s5))
  s6 = reactiveValues(fields = fields_init(T8F), log = list(), chat_log = list())
  field_set(s6, T8F, "a", "a1"); field_confirm(s6, T8F, "a")
  ok("a later stage's question is held back while an earlier stage waits for its Approve",
     identical(field_next(T8F, s6)$id, "b") && is.null(field_ask_next(T8F, s6)) &&
       grepl("NEXT FIELD: none until the analyst approves", fields_block(T8F, s6), fixed = TRUE))
  fa = list(id = "q", label = "Q", ask = function(state) state$guess, ask_plain = "Plain?")
  ok("a field's question may be built from the state, and falls back to ask_plain when it cannot be",
     identical(field_ask(fa, reactiveValues(guess = "Built?")), "Built?") &&
       identical(field_ask(fa, reactiveValues(guess = NULL)), "Plain?") &&
       identical(field_ask(list(label = "L", ask = function(state) stop("x")), NULL), "L") &&
       !length(fields_problems(list(modifyList(T8F[[1]], list(ask = function(state) "A?"))))))
})
show_and_approve = function(s, st, extra = NULL) { approval_shown(s, st, approval_rows(T8F, s, st, extra)); field_approve(s, T8F, st, extra) }
isolate({
  s = reactiveValues(fields = fields_init(T8F), log = list(), chat_log = list(), refuse_b = FALSE)
  ok("the stages come in the order they first appear; a field with no stage is in 'all'",
     identical(fields_stages(T8F), c("one", "two")) && identical(fields_stages(APP_FIELDS), "all") && !length(fields_problems(T8F)))
  field_set(s, T8F, "a", "a1")
  long = paste(rep("word", 40), collapse = " ")
  field_set(s, T8F, "d", long)
  r = approval_rows(T8F, s, "one", function(state, stage) c("R checked a.", d = "Forty words."))
  ok("the summary's rows: each field that applies, an empty optional one left out, the proposal waiting last, R's words after; a named word replaces an own box's value",
     identical(r$id, c("d", "a", NA)) && identical(r$value[1], "Forty words.") &&
       identical(r$value[2], "waiting for your Approve: a1") && identical(r$waiting, c(FALSE, TRUE, FALSE)) &&
       identical(r$value[3], "R checked a.") && identical(r$by[2], "you"))
  ok("an own box's text is cut short in the summary when the tool says nothing about it",
     local({ v = approval_rows(T8F, s, "one")$value[1]; nchar(v) == OWN_BOX_SHOWN + 3L && endsWith(v, "...") && startsWith(long, substr(v, 1, OWN_BOX_SHOWN)) }))
  ok("stage one is ready and waiting; stage two is not ready before stage one is approved",
     approval_ready(T8F, s, "one") && approval_pending(T8F, s, "one") && !approval_holds(s, T8F, "one"))
  ok("an Approve with no summary shown, or for a later stage, is refused and confirms nothing",
     identical(field_approve(s, T8F, "one"), APPROVE_CHANGED) && identical(field_slot(s, "a")$status, "proposed") &&
       identical(field_approve(s, T8F, "two"), APPROVE_NOT_READY))
  ok("Approve confirms the proposal, logged confirmed by Approve, keeps the values in use, and logs the approval",
     !length(show_and_approve(s, "one")) && identical(field_value(s, "a"), "a1") && approval_holds(s, T8F, "one") &&
       !approval_pending(T8F, s, "one") && any(purrr::map_lgl(s$log, function(x) identical(x$event, "confirmed by Approve"))) &&
       identical(utils::tail(s$log, 1)[[1]]$label, "(approval)"))
  field_set(s, T8F, "b", "b1")
  ok("the next stage is ready once the earlier one is approved", approval_ready(T8F, s, "two") && !length(show_and_approve(s, "two")))
  field_set(s, T8F, "a", "a2")
  ok("a proposal waiting on a field that holds leaves the approval in force, and the stage waits for a new Approve",
     approval_holds(s, T8F, "one") && approval_pending(T8F, s, "one") && approval_holds(s, T8F, "two"))
  field_set(s, T8F, "c", "Some words.")
  ok("an applied change ends the approval, and every later stage's; approval_changes() says what was",
     !approval_holds(s, T8F, "one") && !approval_holds(s, T8F, "two") && identical(approval_changes(T8F, s, "one"), "Added: C."))
  approved_one = !length(show_and_approve(s, "one"))
  field_set(s, T8F, "b", "b2")
  s$refuse_b <- TRUE
  ok("an Approve whose proposal R refuses confirms nothing and says which value failed",
     approved_one && grepl("^Nothing was approved\\. The tool refused B: Refused for the test\\.", show_and_approve(s, "two")) &&
       identical(field_slot(s, "b")$status, "proposed"))
  s$chat_log <- list(list(who = "you", text = "Before."), list(who = "chat", text = "Q"))
  fields_restart(s, T8F)
  ok("fields_restart() empties every field and approval, moves chat_from on, raises restarts and logs it",
     all(purrr::map_lgl(s$fields, function(x) identical(x$status, "empty"))) && is.null(s$approvals) && is.null(s$summaries) &&
       identical(s$chat_from, 3L) && identical(s$restarts, 1L) && identical(utils::tail(s$log, 1)[[1]]$label, "(start over)") &&
       sum(purrr::map_lgl(s$log, function(x) identical(x$event, "cleared: start over"))) == 4L && !length(analyst_words(s)))
})

# A field whose proposal waits for Approve is not asked about again (a T8 fix): R's summary shows it.
isolate({
  s = st_new()
  field_set(s, APP_FIELDS, "data", "example.csv"); field_set(s, APP_FIELDS, "context", CONTEXT_TEXT); field_set(s, APP_FIELDS, "weight", "wt")
  on = field_next(APP_FIELDS, s)
  field_confirm(s, APP_FIELDS, "weight")
  s$files <- c(s$files, list(other.csv = example_data(40L)))
  field_set(s, APP_FIELDS, "data", "other.csv", by = "analyst")
  ok("field_next() skips a field whose proposal waits for Approve; a stale one is asked again",
     is.null(on) && identical(field_next(APP_FIELDS, s)$id, "weight"))
})

# The stage's own step, run by the analyst's Approve, is part of that approval (a T8 fix: svysegment's recode
#   empties the next comparison's fields). Fields built here: a gated a, an optional c the step empties.
A2F = list(T6F[[1]], list(id = "c", card = "c", label = "C", ask = "C?", type = "text", check = function(value, state) NULL,
                          gated = FALSE, needs = character(0), required = FALSE, verbatim = FALSE))
a2_drive = function(server, step) {
  out = NULL
  summ = function(state) purrr::keep(state$chat_log, function(m) identical(m$who, "tool") && startsWith(m$text %||% "", SUMMARY_HEAD))
  testServer(server, args = list(state = reactiveValues(fields = fields_init(A2F), log = list(), chat_log = list()), fields = A2F,
                                 facts = function(s) "", ask = replay(list(list(type = "ask", text = "A?", field = "a"))),
                                 approved = function(stage, state) { step(state); "Done." }), {
    session$flushReact()
    field_set(state, A2F, "a", "a1"); field_set(state, A2F, "c", "Some words.")
    session$flushReact()
    n1 = length(summ(state))
    session$setInputs(approve = 1)
    out <<- list(n1 = n1, held = approval_holds(state, A2F, "all"), c = field_value(state, "c"), a = field_value(state, "a"),
                 a_status = field_slot(state, "a")$status, n2 = length(summ(state)), strip = is.null(output$strip$html) || !grepl("chat-approve", output$strip$html))
    field_set(state, A2F, "c", "Other words.")
    out$ended <<- !approval_holds(state, A2F, "all")
    session$flushReact()
    out$n3 <<- length(summ(state))
  })
  out
}
a2_ok = function(server) {
  x = a2_drive(server, function(state) field_clear(state, A2F, "c", "used by the step"))
  x$n1 == 1L && isTRUE(x$held) && is.null(x$c) && identical(x$a, "a1") && x$n2 == 1L && isTRUE(x$strip) && isTRUE(x$ended) && x$n3 == 2L
}
ok("a stage's own step that empties an optional field of its stage leaves the approval holding, with no new summary and no strip; a change after that ends it",
   a2_ok(mod_chat_server))
x = a2_drive(mod_chat_server, function(state) { field_clear(state, A2F, "c", "used by the step"); field_set(state, A2F, "a", "a2") })
ok("a proposal the step leaves waiting is not confirmed by it: the value in use stays, R shows a new summary with it waiting",
   isTRUE(x$held) && identical(x$a, "a1") && identical(x$a_status, "proposed") && x$n2 == 2L)
a2_broken = local({
  e = new.env(parent = globalenv())
  txt = paste(readLines("R/chat.R", warn = FALSE), collapse = "\n")
  new = sub("      if (!failed) approval_keep(state, fields, st)\n", "", txt, fixed = TRUE)
  if (identical(new, txt)) stop("The edit to chat.R changed nothing, so the test would prove nothing.", call. = FALSE)
  eval(parse(text = new), envir = e)
  e$mod_chat_server
})
ok("that check fails on a copy of chat.R that does not keep the values after the stage's own step", !a2_ok(a2_broken))

# The chat as the template's app runs it, with a stub model.
iv_drive = function(body, replies = list(list(type = "ask", text = "Which file?", field = "data")), ask_null = FALSE) {
  stub = replay(replies)
  count = attr(stub, "count")
  testServer(mod_chat_server, args = list(state = st_new(), fields = APP_FIELDS, facts = tool_facts, ask = if (!ask_null) stub,
                                          approved = template_approved, summary_extra = template_summary), {
    session$flushReact()
    body(state, session, count)
  })
}
said = function(state) purrr::map_chr(state$chat_log, function(m) m$text %||% "")
# A box on the page filled by the analyst: R says what it has and asks the next question at once.
iv_drive(function(state, session, calls) {
  nx_before = field_next(APP_FIELDS, state)$id
  own = purrr::detect(APP_FIELDS, field_own_box)
  v = passing_value(own, state)
  field_set(state, APP_FIELDS, own$id, v, by = "analyst")
  session$flushReact()
  last = utils::tail(said(state), 1)
  nx = field_next(APP_FIELDS, state)
  ok("filling an own box brings R's next question at once, with no model call",
     startsWith(last, paste0("The tool has ", own$label)) && calls() == 0L && (is.null(nx) || grepl(nx$ask, last, fixed = TRUE)))
})
# With box_asks saying no, R says what it has and asks nothing.
testServer(mod_chat_server, args = list(state = st_new(), fields = APP_FIELDS, facts = tool_facts, ask = replay(list()),
                                        box_asks = function(state) FALSE), {
  session$flushReact()
  own = purrr::detect(APP_FIELDS, field_own_box)
  field_set(state, APP_FIELDS, own$id, passing_value(own, state), by = "analyst")
  session$flushReact()
  last = utils::tail(said(state), 1)
  nx = field_next(APP_FIELDS, state)
  ok("with box_asks saying no, a filled box brings no question",
     startsWith(last, paste0("The tool has ", own$label)) && !is.null(nx) && !grepl(nx$ask, last, fixed = TRUE))
})
# A typed "approve" is answered by R, with no model call, and approves nothing.
iv_drive(function(state, session, calls) {
  session$setInputs(chat_user_input = "I approve")
  last = utils::tail(said(state), 1)
  ok("a typed approve before the summary: R says what it still needs, with no model call, and approves nothing",
     startsWith(last, APPROVE_NOT_YET) && grepl("Data file", last, fixed = TRUE) && calls() == 0L &&
       is.null((state$approvals %||% list())[["all"]]))
  ok("the APPROVAL line tells the interviewer what R still needs",
     grepl("APPROVAL: not yet; before the summary can be shown the tool needs: Data file", fields_block(APP_FIELDS, state), fixed = TRUE))
  fill_all(state)
  session$flushReact()
  session$setInputs(chat_user_input = "approve")
  ok("a typed approve while the summary waits points to the button and approves nothing",
     identical(utils::tail(said(state), 1), APPROVE_IS_BUTTON) && calls() == 0L && is.null(weighted_count(state)))
  ok("approve_said() takes only a message that just says approve",
     all(purrr::map_lgl(c("approve", "Approved.", "yes, I approve it", "confirm the design"), approve_said)) &&
       !any(purrr::map_lgl(c("I do not approve of this weight", "what does approve do?", "approve if the weight is fine"), approve_said)))
})
iv_drive(ask_null = TRUE, function(state, session, calls) {
  fill_all(state)
  session$flushReact()
  sm = purrr::keep(state$chat_log, function(m) startsWith(m$text, SUMMARY_HEAD))
  ok("with no key and no model call, R posts one summary once the fields are filled: the file as R found it, the weight waiting, R's check",
     length(sm) == 1L && calls() == 0L && grepl("Data file: example.csv, 120 rows and 5 columns", sm[[1]]$text, fixed = TRUE) && !grepl("(set by", sm[[1]]$text, fixed = TRUE) &&
       grepl("Weight column: waiting for your Approve: wt", sm[[1]]$text, fixed = TRUE) &&
       grepl("Found: the weight wt is numeric", sm[[1]]$text, fixed = TRUE) && is.null(weighted_count(state)))
  session$setInputs(approve = 1)
  ok("Approve on the strip confirms the weight, R says the tool's line, and the weighted count is computed",
     identical(field_value(state, "weight"), "wt") && !is.null(weighted_count(state)) &&
       identical(utils::tail(state$chat_log, 1)[[1]]$text, template_approved("all", state)))
  field_set(state, APP_FIELDS, "context", "A made-up web survey of adults, by quota.")
  session$flushReact()
  last = utils::tail(state$chat_log, 1)[[1]]$text
  ok("a change ends the approval: the count is gone, and R's new summary says what changed",
     is.null(weighted_count(state)) && startsWith(last, SUMMARY_HEAD) && grepl("Since your last Approve: Changed: survey context.", last, fixed = TRUE) && !grepl(CONTEXT_TEXT, last, fixed = TRUE))
  session$setInputs(change = 1)
  m = utils::tail(state$chat_log, 1)[[1]]
  ok("Change something asks which value, with the labels as suggestions",
     identical(m$text, CHANGE_ASK) && identical(m$suggestions, c("Data file", "Survey context", "Weight column")) && isTRUE(nzchar(state$change_pending)))
  session$setInputs(chat_user_input = "Start over, please")
  ok("with no key, a start-over phrase brings R's question, not the key message", identical(utils::tail(said(state), 1), RESTART_ASK) && calls() == 0L)
  session$setInputs(restart_yes = 1)
  ok("the strip's Start over clears the fields, and R says Started over and asks the first question again",
     is.null(field_value(state, "data")) && identical(utils::tail(said(state), 1), paste(RESTARTED, APP_FIELDS[[1]]$ask)) &&
       is.null(state$change_pending))
})
iv_drive(replies = list(list(type = "ask", text = "Which value?", field = "context")), function(state, session, calls) {
  fill_all(state)
  session$flushReact()
  session$setInputs(approve = 1)
  session$setInputs(change = 1)
  session$setInputs(chat_user_input = "Survey context")
  p1 = last_prompt
  session$setInputs(chat_user_input = "The context is wrong.")
  ok("after Change something, the next message goes to the interviewer with a CHANGE line in FIELDS, and the one after without",
     calls() == 2L && grepl("CHANGE: the analyst pressed Change something", p1, fixed = TRUE) &&
       !grepl("CHANGE:", last_prompt, fixed = TRUE) && grepl("APPROVAL: approved by the analyst.", p1, fixed = TRUE))
})

# A field the tool writes from the others (composed): the summary shows its sentence, not its
#   text, and an Approve still covers the text.
CF = list(list(id = "a", card = "c", label = "Survey topic", ask = "A?", type = "text", check = function(value, state) NULL,
               gated = FALSE, needs = character(0), required = TRUE, verbatim = FALSE),
          list(id = "w", card = "c", label = "Full text", ask = "W?", type = "text", check = function(value, state) NULL,
               gated = TRUE, holds = FALSE, needs = character(0), required = TRUE, verbatim = FALSE,
               composed = function(state) "The full text is on its card."))
testServer(mod_chat_server, args = list(state = reactiveValues(fields = fields_init(CF), log = list(), chat_log = list()),
                                        fields = CF, facts = function(s) "", ask = replay(list())), {
  summ = function() purrr::keep(state$chat_log, function(m) identical(m$who, "tool") && startsWith(m$text %||% "", SUMMARY_HEAD))
  session$flushReact()
  ok("what is missing does not name a composed field beside another, and does when it is alone",
     identical(approval_missing(CF, state, "all"), "Survey topic") &&
       local({ field_set(state, CF, "a", "a1"); identical(approval_missing(CF, state, "all"), "Full text") }))
  field_set(state, CF, "w", "Long secret wording.", by = "R", why = "a test")
  session$flushReact()
  txt = summ()[[1]]$text
  ok("a composed field's text is not in the summary or in FIELDS; its sentence is in the summary",
     grepl("The full text is on its card.", txt, fixed = TRUE) && !grepl("Long secret wording", txt, fixed = TRUE) &&
       !grepl("Long secret wording", fields_block(CF, state), fixed = TRUE) &&
       grepl("written by the tool from the other fields, awaiting Approve", fields_block(CF, state), fixed = TRUE))
  field_set(state, CF, "w", "Other secret wording.")
  ok("an edit of a composed field still refuses the Approve of the summary shown before it",
     identical(field_approve(state, CF, "all"), APPROVE_CHANGED))
  session$flushReact()
  session$setInputs(approve = 1)
  field_set(state, CF, "w", "Third wording.")
  ok("the change line names a composed field when nothing else changed",
     identical(approval_changes(CF, state, "all"), "Changed: full text."))
  field_set(state, CF, "a", "a2")
  ok("the change line leaves a composed field out when another changed, and lower-cases the label",
     identical(approval_changes(CF, state, "all"), "Changed: survey topic."))
  session$flushReact()
  session$setInputs(change = 1)
  ok("Change something does not offer a composed field",
     identical(utils::tail(state$chat_log, 1)[[1]]$suggestions, "Survey topic"))
})
ok("a composed that is not a function is named",
   identical(fields_problems(list(utils::modifyList(CF[[1]], list(composed = "x")))), "Field 'a' has a composed that is not a function"))

# The strip's button to a tab (go_to): absent unless the tool gives one, drawn after the Approve.
go_drive = function(go_to) {
  out = NULL
  testServer(mod_chat_server, args = list(state = st_new(), fields = APP_FIELDS, facts = tool_facts, ask = replay(list()),
                                          approved = template_approved, summary_extra = template_summary, go_to = go_to), {
    strip = function() paste(output$strip$html, collapse = "")
    session$flushReact()
    fill_all(state)
    session$flushReact()
    before = strip()
    session$setInputs(approve = 1)
    after = strip()
    n = length(state$chat_log)
    session$setInputs(go_to = 1)
    out <<- list(before = before, after = after, quiet = length(state$chat_log) == n)
  })
  out
}
x = go_drive(NULL)
ok("with no go_to the strip draws no button to a tab", !grepl("go_to", paste(x$before, x$after)))
x = go_drive(function(state) if (approval_holds(state, APP_FIELDS, "all")) list(label = "Go to the count", tab = APP_TAB))
ok("with go_to, the button is drawn after the Approve and not while the summary waits, and pressing it says nothing",
   !grepl("app-go-to", x$before) && grepl("app-go-to", x$after) && grepl("Go to the count", x$after, fixed = TRUE) && x$quiet)

# Item 7: the contract test states its one limit.
ok("tests/contract.R states that it cannot prove the computing code uses only applied values",
   any(grepl("ITS ONE LIMIT", readLines("tests/contract.R", warn = FALSE))))

# The gate on what is typed: a run of seven or more digits never leaves R.
gate_drive = function(messages, gate = NULL) {
  ask = replay(list(list(type = "explain", text = "Noted.")))
  out = NULL
  testServer(mod_chat_server, args = list(state = st_new(), fields = APP_FIELDS, facts = tool_facts, ask = ask, gate = gate), {
    session$flushReact()
    purrr::walk(messages, function(m) session$setInputs(chat_user_input = m))
    out <<- list(log = state$chat_log, calls = attr(ask, "count")())
  })
  out
}
d = gate_drive("Case 1234567 is in it.")
typed_entry = d$log[[2]]
ok("a typed run of seven digits reaches the model and the log as [removed]",
   d$calls == 1L && grepl("Case [removed] is in it.", last_prompt, fixed = TRUE) && !grepl("1234567", last_prompt, fixed = TRUE) &&
     identical(typed_entry$text, "Case [removed] is in it.") && !any(grepl("1234567", unlist(d$log), fixed = TRUE)))
ok("R says once that something was taken out, on the analyst's own entry, and the answer follows",
   length(d$log) == 3L && identical(typed_entry$who, "you") && identical(typed_entry$note, CHAT_GATED_NOTE) &&
     identical(typed_entry$shown, md_text(CHAT_GATED_NOTE)) && identical(d$log[[3]]$text, "Noted."))
d = gate_drive(c("About 12,500,000 people.", "Code 123456."))
ok("a total written with commas, and six digits, are left as typed, with no note",
   identical(d$log[[2]]$text, "About 12,500,000 people.") && identical(d$log[[4]]$text, "Code 123456.") &&
     is.null(d$log[[2]]$shown) && is.null(d$log[[4]]$shown) && grepl("Code 123456.", last_prompt, fixed = TRUE))
d = gate_drive("Alameda, case 1234567.", gate = function(text, state) sub("Alameda", "[removed]", text, fixed = TRUE))
ok("a tool's own gate is used in place of the default",
   identical(d$log[[2]]$text, "[removed], case 1234567.") && grepl("[removed], case 1234567.", last_prompt, fixed = TRUE))
d = gate_drive("Alameda", gate = function(text, state) stop("bad ", text))
ok("a gate that fails ends in one message, with nothing of what was typed logged or sent",
   d$calls == 0L && length(d$log) == 2L && !any(grepl("Alameda", unlist(d$log), fixed = TRUE)) &&
     identical(d$log[[2]]$text, paste0(CHAT_R_ERROR, "the message could not be checked.")))
# A value typed on a card, and a line R posted, are in the prompt only as the gate returned them.
card_drive = function(gate = NULL) {
  ask = replay(list(list(type = "explain", text = "Noted.")))
  out = NULL
  testServer(mod_chat_server, args = list(state = st_new(), fields = APP_FIELDS, facts = tool_facts, ask = ask, gate = gate), {
    field_set(state, APP_FIELDS, "context", "Alameda, number 1234567.")
    chat_tell(state, "R read Alameda, number 7654321.")
    session$flushReact()
    session$setInputs(chat_user_input = "What next?")
    out <<- list(log = state$chat_log, calls = attr(ask, "count")())
  })
  out
}
d = card_drive()
ok("a long number typed on a card, or in a line R posted, is not in the prompt",
   d$calls == 1L && grepl("Alameda, number [removed].", last_prompt, fixed = TRUE) && !grepl("1234567|7654321", last_prompt))
d = card_drive(function(text, state) gsub("Alameda", "[removed]", text, fixed = TRUE))
ok("a tool's own gate is applied to FIELDS and LAST as well",
   d$calls == 1L && !grepl("Alameda", last_prompt, fixed = TRUE) && grepl("[removed], number 1234567.", last_prompt, fixed = TRUE))
d = card_drive(function(text, state) if (length(text) > 1L) stop("bad ", text[1]) else text)
ok("a gate that fails on FIELDS stops the call, with one fixed sentence",
   d$calls == 0L && identical(utils::tail(d$log, 1L)[[1]]$text, paste0(CHAT_R_ERROR, "the conversation could not be checked.")))

cat("\nAll checks passed.\n")
