# pages_check.R: does every card draw, on states the tool really reaches?
# Run from inside svymeasurement/:
#   Rscript --no-init-file tests/pages_check.R
# The page's own server code is run by shiny::testServer() on a state that the fields
#   and meas_approved() filled, as tests/state_check.R does. Every output is read and
#   turned into HTML, and every figure is drawn. No browser, and no model call: the
#   language model is replaced, and a request that reached the real one would stop the test.
# The demonstration survey, six items. About five minutes. Set PAGES_CHECK_OUT to a
#   folder to keep the figures and the cards.

suppressMessages(source("app.R"))
# Built before the language model is replaced below: building it reads the app's files again,
#   and would put the real functions back.
app <- shiny::shinyAppDir(".")
began <- Sys.time()
section <- function(txt) cat(sprintf("\n[%4.0f s] %s\n", as.numeric(difftime(Sys.time(), began, units = "secs")), txt))
MEAS_FIXED$n_pa <- 10L
out_dir <- Sys.getenv("PAGES_CHECK_OUT")

llm_api_key <- function() "not a key"
llm_complete <- function(...) stop("A live call was attempted.")
meas_llm_complete <- function(model, system_prompt, user, ...) {
  factor = str_match(user, "\nFACTOR ([A-Za-z0-9_]+), items")[, 2]
  reply = if (str_detect(user, "DIFFERENCES THE ANALYSIS RESOLVED"))
    '{"finding": "The groups are close.", "caution": "The design changed little."}'
  else paste0('```json\n{"label": "About ', coalesce(factor, "it"), '", "description": "What the items share.", "high_end": "More of it"}\n```')
  structure(reply, provider = "stub", finish = "end_turn")
}

# ---- filling a state ----------------------------------------------------------------
now <- function(expr) shiny::isolate(expr)
put <- function(state, ...) iwalk(list(...), function(v, id) {
  p = field_set(state, APP_FIELDS, id, v, by = "analyst")
  if (length(p)) stop(id, ": ", paste(p, collapse = " "), call. = FALSE)
})
approve <- function(state, stage) {
  approval_shown(state, stage, approval_rows(APP_FIELDS, state, stage, meas_summary))
  p = field_approve(state, APP_FIELDS, stage, meas_summary)
  if (length(p)) stop("Approve of ", stage, " was refused: ", paste(p, collapse = " "), call. = FALSE)
  meas_approved(stage, state)
  approval_keep(state, APP_FIELDS, stage)
}
demo <- fs::path_file(demo_survey_path())
items <- c("b3", "b4", "b6", "b13", "b21", "b31")
documented <- list(kind = "documented", quota = "no", id = "idnum", strata = "estratopri", psu = "upm", weight = "wt")
weight_only <- list(kind = "groups", quota = "no", id = "idnum", weight = "wt")
start <- function(design) now({
  state = new_state()
  .wise$work_dir <- NULL
  put(state, data = demo, survey = "AmericasBarometer 2023", population = "Adults in Ecuador",
      topic = "Trust in institutions", question = "Who trusts institutions?", design = design)
  approve(state, "design")
  put(state, battery = list(items = items, na_codes = detect_na_codes(meas_raw(state), items)$code, complete = "yes"),
      k_range = list(from = "1", to = "3"))
  approve(state, "survey")
  state$hand_open <- TRUE
  state
})
fit <- function(state, value) now({ put(state, model = value); approve(state, "model") })
two_factors <- list(support = c("b3", "b4", "b6"), trust = c("b13", "b21", "b31"))
correlated <- c(list(.type = "correlated"), two_factors)
# b31 is on the general factor alone: with three items on each of two factors, no data could settle it.
bifactor <- list(.type = "bifactor", .general = "g", support = c("b3", "b4", "b6"), trust = c("b13", "b21"))
second_order <- list(.type = "second_order", .general = "g", a = c("b3", "b4"), b = c("b6", "b13"), c = c("b21", "b31"))
impossible <- list(.type = "correlated", s = c("b3", "b13", "b4"), t = c("b6", "b21", "b31"))

# ---- reading a page ------------------------------------------------------------------
html_of <- function(x) if (is.null(x)) "" else if (is.list(x) && !is.null(x$html)) as.character(x$html) else paste(as.character(x), collapse = "")
# An output that waits (req) reads as "". Any other error stops the test, naming the output.
read_out <- function(output, id) tryCatch(html_of(output[[id]]),
  shiny.silent.error = function(e) "", error = function(e) stop(id, ": ", conditionMessage(e), call. = FALSE))
read_plot <- function(output, id) {
  p = tryCatch(output[[id]], shiny.silent.error = function(e) NULL,
               error = function(e) stop(id, ": ", conditionMessage(e), call. = FALSE))
  !is.null(p$src)
}
WS_OUT <- c("gate", "strip", "download", "download_before", "item_names_ui", paste0("card_ui_c", 1:4), paste0("note_c", 1:4), paste0("before_c", 1:4),
            "search_ui", "solutions_ui", "search_ev", "structure_ui", "ed_failed", "model_top", "fit_ui", "model_sections", "items_ui",
            "loadings_box", "diagram_box", "names_plot_box", "names_draft_ui", "names_ui", "names_ev", "add_ui", "recode_ui", "dom_list",
            "reading_draft_ui", "dom_ev")
SETUP_OUT <- c("card_data", "card_context", "card_design", "card_battery", "card_counts", "eta", "scale_note")

# Every output of the working cards on this state, as text; code is then run inside.
draw <- function(state, name, then = function(input, output, session) NULL) {
  got = NULL
  shiny::testServer(mod_workspace_server, args = list(state = state), {
    # The test's own work folder, as this session's.
    .wise$sessions[[session$token]] = .wise$work_dir
    session$flushReact()
    # lapply(): purrr wraps the req() of an output that waits in an error of its own.
    got <<- c(lapply(set_names(WS_OUT), function(id) read_out(output, id)),
              lapply(set_names(c("scree", "loadings", "names_plot")), function(id) read_plot(output, id)))
    then(input, output, session)
  })
  text = unlist(got[WS_OUT])
  bad = str_extract_all(text, ">[^<>]*<[^<>]*>[^<>]*<[^<>]*>\\s*(NA|NaN|Inf|NULL)\\s*<") |> set_names(names(text)) |> compact()
  if (length(bad)) print(bad)
  stopifnot("no missing value is printed" = !any(str_detect(text, ">\\s*(NA|NaN|Inf|NULL)\\s*<")),
            "no software is named" = !any(str_detect(text, regex("lavaan|WLSMV|\\bMLR\\b|segment|Shapiro", ignore_case = TRUE))))
  if (nzchar(out_dir)) {
    fs::dir_create(out_dir)
    writeLines(c("<meta charset='utf-8'>", paste0("<h2>", names(text), "</h2>", text)), fs::path(out_dir, paste0(name, ".html")))
  }
  cat("  ", name, ": ", sum(nzchar(text)), " outputs drawn, figures ",
      paste(names(got)[-seq_along(WS_OUT)][unlist(got[-seq_along(WS_OUT)])], collapse = ", "), "\n", sep = "")
  got
}
save_plot <- function(name, g, h) if (nzchar(out_dir)) {
  fs::dir_create(out_dir)
  ragg::agg_png(fs::path(out_dir, paste0(name, ".png")), width = FIG_WIDTH_IN, height = h, units = "in", res = 110, background = APP_PLOT_BG)
  print(screen_figure(g))
  invisible(grDevices::dev.off())
}
setup_page <- function(state) {
  got = NULL
  shiny::testServer(mod_setup_server, args = list(state = state), {
    session$setInputs(items = items, na_codes = as.character(unlist(field_slot(state, "battery")$value$na_codes)), scale = "auto", k_range = c(1, 3))
    got <<- vapply(set_names(SETUP_OUT), function(id) read_out(output, id), "")
  })
  got
}

# ---- the page itself ------------------------------------------------------------------
section("The app and its page")
page <- as.character(htmltools::renderTags(if (is.function(ui)) ui(list()) else ui)$html)
stopifnot(inherits(app, "shiny.appobj"), nchar(page) > 5000,
          "every working card is on it" = all(str_detect(page, paste0("meas-card-", names(WS_CARD_OF)))),
          "Methodology is on it" = str_detect(page, "Schmid") && str_detect(page, "measurement invariance"),
          "nothing of the other tool is left" = !str_detect(page, regex("segment|latent class", ignore_case = TRUE)))

stopifnot("the language model is still replaced" = identical(llm_api_key(), "not a key"))

section("Nothing chosen yet")
empty <- now(new_state())
now(empty$hand_open <- TRUE)
got <- draw(empty, "empty")
stopifnot(str_detect(got$gate, "Approve the design"), !got$scree)
print(nchar(setup_page(empty)))

section("The structure editor's own functions")
local({
  one = blank_spec(items)
  cor2 = spec_parts(correlated)$spec
  stopifnot(
    "it starts from a structure that can be fitted" = !length(check_spec(one, items)),
    "a new type adds the factors it needs" = map_int(c("correlated", "second_order", "bifactor"),
      function(t) length(retype_spec(one, t, items)$factors)) == c(2, 3, 2),
    "a visit to one factor loses nothing" = local({
      s = spec_parts(c(correlated, list(.free = "support =~ b13")))$spec
      back = retype_spec(retype_spec(s, "one", items), "correlated", items, several = s)
      identical(back$factors, s$factors) && identical(spec_cross(back), spec_cross(s))
    }),
    "one factor takes every item" = identical(retype_spec(cor2, "one", items)$factors[[1]], items),
    "boxes not sent yet leave the structure as drawn" = every(list(correlated, bifactor, second_order), function(v) {
      was = spec_parts(v)$spec
      identical(format_value(spec_value(editor_spec(function(id) NULL, was, items))), format_value(spec_value(was)))
    }),
    "a link is read from its box" = {
      s = editor_spec(function(id) switch(id, ed_pairs = "b3 ~~ b4", ed_cross = "2=~b3", ed_key_2 = "faith"), cor2, items)
      identical(s$free, c("b3 ~~ b4", "faith =~ b3")) && !length(check_spec(s, items)) &&
        identical(spec_cross(s), "2=~b3") && identical(spec_pairs(s, items), "b3 ~~ b4")
    })
})

section("Recode boxes: what is wrong is said first, in words")
local({
  p = cut_problems("-Inf, 29, 44, Inf", "Young, Old", 16:80)
  print(p)
  stopifnot("the number of names is the reason given" = length(p) == 1 && str_detect(p, "4 cut points make 3 bands, and 2 names were given"),
            "good boxes pass" = !length(cut_problems("-Inf, 29, 44, Inf", "Young, Middle, Old", 16:80)),
            "runs are ranges" = identical(value_ranges(as.character(c(16:30, 40)), as.character(16:40)), c("16 to 30", "40")))
  words = recode_words(c(set_names(as.list(rep(c("Young", "Old"), c(14, 51))), 16:80), list(.label = "Age", .ordered = "yes")))
  print(words)
  stopifnot(str_detect(words, fixed("Young (16 to 29); Old (30 to 80)")), !str_detect(words, "[.](label|ordered)"))
})

section("The words of each kind of design")
stopifnot("only a design with strata and units speaks of them" =
            map_lgl(c("documented", "interviewer", "groups"), function(k) any(str_detect(unlist(design_misses(k)), "strata"))) == c(TRUE, FALSE, FALSE),
          "few interviewers are pointed out" = str_detect(design_few_words(2, "interviewers", 1), "2 interviewers"),
          "eighty degrees of freedom are not" = is.null(design_few_words(84, "sampling units", 81)))

section("A documented design: search, then correlated factors")
state <- start(documented)
got <- draw(state, "searched", function(input, output, session) {
  session$setInputs(ed_type = "one")
  session$setInputs(ed_start = "2", ed_use_start = 1)
  stopifnot("the boxes are filled from the search" = str_detect(read_out(output, "structure_ui"), "ed_item_6"))
  session$setInputs(ed_type = "correlated", ed_key_1 = "9bad")
  session$setInputs(ed_check = 1)
  stopifnot("a bad name is refused in words" = nzchar(read_out(output, "ed_failed")), is.null(field_slot(state, "model")$value))
  session$setInputs(ed_key_1 = "politics")
  session$setInputs(ed_check = 2)
  stopifnot("the structure is proposed" = !is.null(field_slot(state, "model")$value))
})
stopifnot(got$scree, !got$loadings, str_detect(got$solutions_ui, "RMSEA"), nzchar(got$search_ev), nzchar(got$structure_ui))
s <- setup_page(state)
raw_words <- "[.](type|label|ordered|general) =|kind = |quota = |, ,"
stopifnot("no raw entry is shown on a setup card" = !any(str_detect(s, raw_words)),
          "the interviewer design would not start on a two-valued column" = now({
            cb = state$codebook %||% meas_codebook(state)
            n = filter(nominate_design(cb), role == "interviewer")$variable
            !any(cb$n_distinct[match(n, cb$variable)] >= DESIGN_MIN_INTERVIEWERS)
          }))
stopifnot("the setup cards draw" = all(nzchar(s)), "the scale is recommended" = str_detect(s[["scale_note"]], "ordered categories"))
now(save_plot("scree", plot_scree(state$search), 3.6))

fit(state, correlated)
got <- draw(state, "correlated_model", function(input, output, session) {
  session$setInputs(keep = 1)
  stopifnot("keeping every item is proposed" = length(field_slot(state, "keep_items")$value) == 6)
  # The box of names for the report: a name is taken, two the same are not.
  its = state$cfg$items
  stopifnot("each item has a box for its name in the report" = str_detect(read_out(output, "item_names_ui"), "item_name_6"))
  do.call(session$setInputs, set_names(as.list(c("Renamed", its[-1])), paste0("item_name_", seq_along(its))))
  session$setInputs(use_item_names = 1)
  stopifnot("a new name is taken" = identical(report_names(state), set_names("Renamed", its[1])),
            "and the page says so" = str_detect(read_out(output, "item_names_note"), "1 variable is renamed"))
  do.call(session$setInputs, set_names(as.list(c("Same", "same", its[-(1:2)])), paste0("item_name_", seq_along(its))))
  session$setInputs(use_item_names = 2)
  stopifnot("two names the same are refused, and the first stays" = identical(report_names(state), set_names("Renamed", its[1])))
  do.call(session$setInputs, set_names(as.list(its), paste0("item_name_", seq_along(its))))
  session$setInputs(use_item_names = 3)
  stopifnot("the file's names can be put back" = !length(report_names(state)))
})
stopifnot(got$loadings, str_detect(got$model_sections, "How the factors relate"), str_detect(got$model_sections, "Reliability"),
          str_detect(got$model_sections, "strata and sampling units"), nzchar(got$items_ui), !nzchar(got$names_ui))
now(save_plot("loadings_correlated", plot_loadings(loading_rows(state$model, state$measure, state$analysis$dictionary)), 4.5))

section("Names and a comparison")
now(approve(state, "items"))
compare <- function(state, label) {
  draw(state, paste0(label, "_names"), function(input, output, session) {
    k = spec_factors(state$spec)
    session$setInputs(draft = 1)
    stopifnot("the drafts fill the boxes" = str_detect(read_out(output, "names_ui"), "About"))
    drawn = 0L
    shiny::observe({ output$names_ui; drawn <<- drawn + 1L })
    session$flushReact()
    was = drawn
    put(state, classification = "INTERNAL"); session$flushReact()
    stopifnot("another field's value does not redraw the names' boxes" = drawn == was)
    do.call(session$setInputs, set_names(as.list(paste("Trust number", seq_along(k))), paste0("lab_", seq_along(k))))
    session$setInputs(accept = 1)
    stopifnot("the names are set" = !is.null(field_slot(state, "names")$value))
  })
  now({ put(state, classification = "UNCLASSIFIED"); approve(state, "groups") })
  draw(state, paste0(label, "_named"), function(input, output, session) {
    choices = compare_choices(state)
    stopifnot("a column with one value is not offered" = !"pais" %in% choices && "q1tc_r" %in% choices)
    before = state$domains_examined
    session$setInputs(var = "q2", hyp = "Older people trust more.")
    session$setInputs(add = 1)
    apply_fields(state)
    session$flushReact()
    stopifnot("there is a way out" = str_detect(read_out(output, "add_ui"), "cancel_add"), "the report is not held back" = meas_report_ready(state))
    session$setInputs(breaks = "-Inf, 29, 44, Inf", bands = "Young, Old", dom_label = "Age groups", ordered = TRUE)
    session$setInputs(check = 1)
    stopifnot("the reason is in words" = str_detect(read_out(output, "recode_failed"), "number of band names is wrong"),
              "the boxes are not drawn again by a refusal" = is.null(field_slot(state, "recode")$value))
    session$setInputs(bands = "Young, Middle, Old")
    stopifnot("the refusal goes when a box is changed" = !nzchar(read_out(output, "recode_failed")))
    session$setInputs(check = 2)
    ui = read_out(output, "recode_ui")
    stopifnot("the cut points and names stay after a proposal" = str_detect(ui, "-Inf, 29, 44, Inf") && str_detect(ui, "Young, Middle, Old") &&
                str_detect(ui, "Age groups"), "in words" = !str_detect(ui, raw_words))
    session$setInputs(cancel_add = 1)
    stopifnot("cancelled" = is.null(field_value(state, "domain")) && is.null(state$domain_draft) && is.null(field_slot(state, "recode")$value),
              "the picker is back" = str_detect(read_out(output, "add_ui"), "Choose a variable"),
              "and nothing is counted" = identical(state$domains_examined, before))
    session$setInputs(var = "q1tc_r", hyp = "Women trust less.")
    session$setInputs(add = 2)
    apply_fields(state)
    session$flushReact()
    v = filter(state$domain_draft$values, !nonresponse)
    do.call(session$setInputs, c(set_names(as.list(v$value), paste0("map_", seq_len(nrow(v)))),
      set_names(as.list(v$n < RECODE_MIN_N), paste0("excl_", seq_len(nrow(v)))), list(dom_label = "Gender", ordered = FALSE)))
    session$setInputs(check = 3)
    stopifnot("the recode is proposed" = !is.null(field_slot(state, "recode")$value),
              nzchar(read_out(output, "recode_ui")))
  })
  now(approve(state, "groups"))
  got = draw(state, paste0(label, "_compared"), function(input, output, session) {
    session$setInputs(read_dom = "q1tc_r")
    stopifnot("the reading is on the card" = str_detect(read_out(output, "dom_list"), "The groups are close"),
              "and in the review" = length(prose_items(state)) == 2)
  })
  now({
    e = state$domains[[1]]
    bad = e; bad$latent$admissible = FALSE; bad$pairs$p_adj = NA_real_
    said = c(as.character(comparison_pairs(bad, NULL)), resolved_pairs(bad, "q1tc_r", NULL))
    stopifnot("one comparison counted" = state$domains_examined == 1L,
              "an unusable model says not tested, everywhere" = all(str_detect(said, "Not tested, because")) && !any(str_detect(said, "None[.]")) &&
                all(pair_table(bad, NULL)$Resolved == "not tested"))
  })
  stopifnot(str_detect(got$dom_list, "was not tested"), str_detect(got$dom_list, "data:image/png"),
            str_detect(got$dom_list, "strongest item"), nzchar(got$dom_ev), nzchar(got$names_ev))
  now({
    e = state$domains[[1]]
    b = ggplot2::ggplot_build(plot_group_means(e$dom, factor_labels(state), e$levels))$data[[3]]
    stopifnot("a point for every mean that is determined" = nrow(b) == sum(!e$dom$undetermined) && !anyNA(b$size) && !anyNA(b$colour))
    save_plot(paste0("groups_", label), plot_group_means(e$dom, factor_labels(state), e$levels), plot_group_means_height(e$dom, factor_labels(state)))
  })
  got
}
got <- compare(state, "correlated")
stopifnot("the edit is on record" = now(isTRUE(state$labels_edited)))

section("Removing a comparison asks first; a start over's cards")
draw(state, "remove_asks", function(input, output, session) {
  session$setInputs(remove_dom = "q1tc_r")
  stopifnot("still there until confirmed" = "q1tc_r" %in% names(state$domains))
}) |> invisible()
local({
  cards = now(meas_snapshot_cards(state))
  cfi = now(sprintf("%.3f", state$model_check$fit$cfi))
  stopifnot("fit indices keep three decimals" = str_detect(paste(unlist(cards), collapse = ""), fixed(cfi)))
})
local({
  s = start(documented)
  now({ fields_restart(s, APP_FIELDS); meas_restarted(s); s$ws_cleared <- set_names(rep(list("you started over"), 4), paste0("c", 1:4)) })
  got = draw(s, "started_over")
  stopifnot("an emptied card says why" = str_detect(got$note_c1, "because you started over[.]"))
  now(s$search <- state$search)
  got = draw(s, "searched_again")
  stopifnot("and stops saying it over a new result" = !nzchar(got$note_c1), nzchar(got$note_c2))
})

section("Drafts from the chat")
draw(state, "chat_drafts", function(input, output, session) {
  # The analyst empties the two boxes for what a high position means; the chat drafts one.
  session$setInputs(high_1 = "", high_2 = "")
  state$chat_last <- list(type = "draft", target = "high:TRUST", value = "More trust")
  session$flushReact()
  stopifnot("a draft for an empty box goes straight into it" = str_detect(read_out(output, "names_ui"), 'value="More trust"'),
            "and does not wait above the boxes" = !nzchar(read_out(output, "names_draft_ui")))
  session$setInputs(high_1 = NULL, high_2 = NULL)
  state$chat_last <- list(type = "draft", target = "high:TRUST", value = "Much more trust")
  session$flushReact()
  stopifnot("a draft for a filled box waits on card 3" = str_detect(read_out(output, "names_draft_ui"), "Much more trust"),
            "and the box keeps its words" = str_detect(read_out(output, "names_ui"), 'value="More trust"'))
  session$setInputs(draft_accept = 1)
  stopifnot("accepting puts it in the box" = str_detect(read_out(output, "names_ui"), 'value="Much more trust"'),
            "and takes it off the card" = !nzchar(read_out(output, "names_draft_ui")))
}) |> invisible()

section("Before a start over, and after")
local({
  h = set_names(rep(list("<p>Earlier</p>"), 4), paste0("c", 1:4))
  s = now(new_state())
  now(s$before_restart <- list(cards = h, time = "10:00", report = NULL))
  got = draw(s, "restarted")
  stopifnot(all(str_detect(unlist(got[paste0("before_c", 1:4)]), "Earlier")))
})

section("A weight alone: bifactor")
state <- start(weight_only)
fit(state, bifactor)
got <- draw(state, "bifactor_model")
stopifnot("its caveats speak of no clusters" = !any(str_detect(now(report_caveats(state)), regex("cluster|sampling unit", ignore_case = TRUE))))
stopifnot(got$loadings, str_detect(got$model_sections, "omega hierarchical"), str_detect(got$model_sections, "ECV"))
now(save_plot("loadings_bifactor", plot_loadings(loading_rows(state$model, state$measure, state$analysis$dictionary)), 5.5))
if (now(isTRUE(state$model_check$ok))) {
  now({ put(state, keep_items = items); approve(state, "items") })
  got <- compare(state, "bifactor")
} else cat("  the bifactor solution is impossible here, so no comparison was drawn\n")

section("Second-order")
state <- start(weight_only)
fit(state, second_order)
got <- draw(state, "second_order_model")
if (now(isTRUE(state$model_check$ok))) stopifnot(str_detect(got$model_sections, "split in two"))
cat("  ", now(if (state$model_check$ok) "accepted as possible" else paste(state$model_check$problems, collapse = " ")), "\n", sep = "")

section("An impossible solution")
fit(state, impossible)
got <- draw(state, "impossible_model")
stopifnot(now(is.null(state$measure)), str_detect(got$model_top, "cannot be accepted"), got$loadings,
          !str_detect(got$items_ui, "Keep every item"))
now(save_plot("loadings_impossible", plot_loadings(loading_rows(state$model, NULL, state$analysis$dictionary)), 4.5))

section("Without the hand route")
now(state$hand_open <- FALSE)
got <- draw(state, "chat_route")
stopifnot("no editor is drawn" = !str_detect(got$structure_ui, "ed_check"), !str_detect(got$items_ui, "refit"))

section("What cannot be settled is not drawn")
local({
  L = now(loading_rows(state$model, NULL, state$analysis$dictionary)) |>
    mutate(lo = loading - 0.1, hi = loading + 0.1, undetermined = row_number() == 1, shown = if_else(undetermined, "not determined", shown))
  g = plot_loadings(L)
  b = ggplot2::ggplot_build(g)
  stopifnot("its bar has no length" = sum(b$data[[1]]$x == 0) == 1, "no interval for it" = nrow(b$data[[2]]) == nrow(L) - 1,
            "only the words" = nrow(b$data[[4]]) == 1)
  spec = now(state$spec)
  dg = ggplot2::ggplot_build(plot_diagram(L, spec))
  stopifnot("the diagram has a line for every loading" = nrow(dg$data[[1]]) == nrow(L),
            "and says which is not determined" = sum(dg$data[[2]]$label == "not determined") == 1)
  save_plot("diagram_undetermined", plot_diagram(L, spec), plot_diagram_height(L))
  save_plot("loadings_undetermined", g, 4.5)
})

section("All pages drawn")
