# The reference (Phase T5, step zero): what must not change when chaRt moves onto the shared engine.
#   Built from tests/data/orders.csv only (invented data), with no model call: a stand-in for the model records each request it is
#   given and answers just enough for the code to go on. Nothing of APP_SKILLS_DIR is read (the design call uses www/skills/ only).
#   Saved once from the code before the conversion:
#     Rscript --no-init-file tests/reference.R          (from inside chaRt/; writes tests/reference.rds)
#   After the conversion the fast smoke run calls build_reference() and compares it with the file, identical.
#   This file defines functions only, apart from the block at the end that runs when it is called as a script.

REFERENCE_FILE <- file.path("tests", "reference.rds")
REFERENCE_DATA <- file.path("tests", "data", "orders.csv")

# A stand-in for chart_llm_json(): every request goes on `log` (call, system, user, images sent); the answer is the one `answer` gives for the
#   system prompt, or an error, which the calling code takes as a failed call.
ref_ask <- function(log, answer) {
  function(user, m, system_prompt = NULL, max_tokens = NULL, validate = NULL, images = NULL) {
    log$calls = c(log$calls, list(list(system = system_prompt, user = user, images = length(images))))
    obj = answer(system_prompt)
    if (is.null(obj)) stop("reference: no model is called", call. = FALSE)
    list(obj = obj, raw = "", finish = "stop", tokens = c(NA_real_, NA_real_, NA_real_))
  }
}

# Every request one call made: list(system, user, images) per request, in order.
ref_requests <- function(run) {
  log = new.env()
  log$calls = list()
  run(log)
  log$calls
}

# The orders file as the app reads it: "-99" entered as missing, a row is one order.
ref_orders <- function(path = REFERENCE_DATA) {
  o = reread_data(path, "orders.csv", "-99")
  list(data = o$read$data, cb = utils::modifyList(o$codebook, list(row_is = "one order")), notes = o$notes)
}

# The gold specs drawn on orders.csv: name and spec, in the file's order.
ref_gold_specs <- function(path = file.path("tests", "gold_specs.yaml")) {
  all = yaml::read_yaml(path, fileEncoding = "UTF-8")
  purrr::map(purrr::keep(all, function(en) identical(en$file, "orders.csv")), function(en) list(name = en$name, spec = en$spec))
}

# A table as a data frame, without readr's `problems` attribute: an external pointer, a different address each time the file is read.
ref_table <- function(t) {
  t = as.data.frame(t)
  attr(t, "problems") = NULL
  t
}

# One gold spec: its plotted table, its facts and R's headline, as summary_input() and r_headline() make them.
ref_gold_one <- function(en, o, i) {
  chart = new_chart(paste0("g", i), en$spec)
  pal = chart_palette_default()
  s = spec_defaults(spec_public(chart$spec))
  h = r_headline(chart, o$cb, o$data, pal)
  list(name = en$name, table = ref_table(spec_table(s, o$data, o$cb, pal)),
       facts = h$facts, headline = h[c("text", "source", "problems")])
}

# The chart that is selected in a chat turn and summarised and designed: revenue summed by region, an aggregated chart.
REF_CHART_SPEC <- list(family = "bar", x = "region", y = "revenue", fn = "sum", sort = "value_desc", title = "Revenue by region")

# A summary table with intervals and a group of fewer than five rows: revenue, satisfaction, returned and channel by region, on the
#   47 orders of January 2022, where South has 3 rows. The table and its notes.
ref_small_table <- function(o) {
  sub = o$data[!is.na(o$data$order_month) & o$data$order_month == as.Date("2022-01-01"), ]
  tb = summary_table(sub, o$cb, c("revenue", "satisfaction", "returned", "channel"), "region")
  list(table = as.data.frame(tb), notes = summary_notes(tb))
}

build_reference <- function() {
  o = ref_orders()
  chart = new_chart("c1", REF_CHART_SPEC)
  canvas = list(chart)
  pal = chart_palette_default()
  calls = c("label", "chat", "summarize", "design")
  systems = purrr::set_names(purrr::map(calls, assemble_system), calls)
  chat_answer = function(system) if (identical(system, systems$chat)) list(ask = "Which measure would you like to see?")

  label = ref_requests(function(log) label_columns(o$cb, ask = ref_ask(log, function(s) NULL)))
  chat_none = ref_requests(function(log)
    chat_turn("Show revenue by region", list(), NULL, o$cb, o$data, ask = ref_ask(log, chat_answer), palette = pal))
  chat_selected = ref_requests(function(log)
    chat_turn("Make the bars horizontal", canvas, "c1", o$cb, o$data, ask = ref_ask(log, chat_answer), palette = pal))
  batch = list(chart, new_chart("c2", list(family = "line", x = "order_month", y = "revenue", fn = "sum", title = "Revenue by month")))
  summarize = ref_requests(function(log) summarize_charts(batch, o$cb, o$data, ask = ref_ask(log, function(s) NULL), palette = pal))
  skill = skills_load(SKILLS_DIR, office_dir = NULL)[["editorial"]]
  design = ref_requests(function(log)
    design_chart(chart, skill, o$data, o$cb, pal, ask = ref_ask(log, function(s) NULL), images = "none"))

  gold = purrr::imap(ref_gold_specs(), function(en, i) ref_gold_one(en, o, i))
  small = ref_small_table(o)

  list(systems = systems,
       requests = list(label = label, chat_none = chat_none, chat_selected = chat_selected, summarize = summarize, design = design),
       gold = gold, summary_table = small,
       codebook = o$cb, read_notes = o$notes)
}

# Run as a script: load the app as Connect does, build the reference and save it.
if (sys.nframe() == 0L) {
  stopifnot("Run from inside chaRt/" = file.exists("app.R") && dir.exists("R"))
  options(device = function(...) grDevices::pdf(NULL))   # nothing is drawn to a file (no Rplots.pdf)
  invisible(shiny::shinyAppDir("."))
  ref = build_reference()
  saveRDS(ref, REFERENCE_FILE)
  n = purrr::map_int(ref$requests, length)
  cat("Saved ", REFERENCE_FILE, ": ", length(ref$systems), " system prompts; requests ", paste(names(n), n, sep = " ", collapse = ", "),
      "; ", length(ref$gold), " gold specs; a summary table of ", nrow(ref$summary_table$table), " rows.\n", sep = "")
}
