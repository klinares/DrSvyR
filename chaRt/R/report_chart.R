# chaRt's report (T5 Part C): the record of a session, on the shared report_html() (R/report.R). The export zip stays the
#   product; this is the record. It holds the file's name and shape, the fields and who set them, the decision log with the
#   buttons pressed, the charts on the canvas by title with who wrote each headline, the calls and their cost, and the limits
#   (the two sections of www/methodology.md that say them). No row of the file, no office skill's text; the key is scrubbed.
#   Function definitions and constants only.

CHART_REPORT_LIMITS <- c("What chaRt will not do, and why", "What to check yourself")

# The sections of www/methodology.md under the headings named, as HTML (commonmark, as the Methodology page draws them).
chart_report_limits <- function(path = file.path("www", "methodology.md"), headings = CHART_REPORT_LIMITS) {
  txt = readLines(path, warn = FALSE, encoding = "UTF-8")
  starts = grep("^## ", txt)
  parts = purrr::map(headings, function(h) {
    i = match(paste("##", h), txt)
    if (is.na(i)) return(NULL)
    end = c(starts[starts > i], length(txt) + 1L)[1] - 1L
    htmltools::HTML(commonmark::markdown_html(paste(c(paste("###", h), txt[(i + 1L):end]), collapse = "\n")))
  })
  tagList(purrr::compact(parts))
}

# The table of one report section: a data frame as an HTML table, every cell escaped by htmltools.
chart_report_table <- function(df) {
  cell = "border-bottom:1px solid #ddd; padding:3px 6px; text-align:left; vertical-align:top;"
  tags$table(style = "border-collapse:collapse; font-size:13px; width:100%;",
             tags$thead(tags$tr(purrr::map(names(df), function(h) tags$th(style = paste(cell, "border-bottom-color:#999;"), h)))),
             tags$tbody(purrr::pmap(df, function(...) tags$tr(purrr::map(list(...), function(v) tags$td(style = cell, as.character(v)))))))
}

# The fields as they stand: each one's value, whether it is applied, and who set it.
chart_report_fields <- function(state) {
  rows = purrr::map(APP_FIELDS, function(f) {
    s = field_slot(state, f$id)
    # A proposal over a confirmed value in use: the field counts as applied, with the proposal named beside it (T6).
    used = if (identical(s$status, "proposed")) field_value(state, f$id)
    shown = if (is.null(used)) s else c(s$applied, list(status = "confirmed"))
    status = if (!is.null(used)) paste0("confirmed; a proposal waits for Confirm: ", format_value(s$value)) else
      if (identical(s$status, "confirmed") && field_stale(f, state)) "out of date (not applied)" else
      switch(s$status, empty = "not set", proposed = "proposed, not applied", confirmed = if (isTRUE(f$gated)) "confirmed" else "applied", s$status)
    data.frame(Field = f$label, Value = if (is.null(shown$value)) "" else format_value(shown$value), Status = status,
               `Set by` = chart_report_setter(shown), check.names = FALSE)
  })
  dplyr::bind_rows(rows)
}

# Who set a field: who proposed it and, once it is confirmed, that the analyst confirmed it (only the analyst can press Confirm).
chart_report_setter <- function(s) {
  if (is.na(s$by %||% NA_character_)) return("")
  who = if (identical(s$by, "analyst")) "the analyst" else field_setter(s)
  if (identical(s$status, "confirmed") && !identical(s$by, "analyst")) paste0(who, "; confirmed by the analyst") else who
}

# The decision log: the fields' entries (state$log) and the buttons pressed (state$controls), in the order they happened, in the
#   shape of the shared log so report_html() draws them as one table.
chart_report_log <- function(state) {
  controls = purrr::map(state$controls %||% list(), function(e)
    list(time = e$time, field = "control", label = e$what, value = e$detail %||% "", by = "analyst", gated = FALSE,
         event = "pressed", after_results = FALSE))
  all = c(state$log %||% list(), controls)
  all[order(purrr::map_chr(all, "time"), seq_along(all))]
}

# The charts on the canvas, in order, by title, with who wrote the headline shown (shown(id) is the canvas's own made$shown).
chart_report_charts <- function(state, shown) {
  ids = intersect(state$canvas %||% character(0), names(state$charts))   # the charts; a table or a section on the canvas has no headline
  if (!length(ids)) return(NULL)
  dplyr::bind_rows(purrr::imap(ids, function(id, i) {
    ch = state$charts[[id]]
    sh = tryCatch(shown(id), error = function(e) NULL)
    data.frame(`#` = i, Title = ch$spec$title %||% "(no title)", Headline = sh$text %||% "",
               `Headline by` = switch(sh$by %||% "", r = "R", model = "the model, checked", analyst = "the analyst", fallback = "R (its fallback)", ""),
               check.names = FALSE)
  }))
}

# The calls: chaRt's own (state$calls, by kind) and the setup chat's (state$chat_calls), with tokens and, where the profile
#   gives prices per million tokens, the cost.
chart_report_calls <- function(state, prices = APP_MODEL$prices) {
  calls = state$calls
  m = as.integer(state$chat_calls %||% 0L)
  n = if (is.null(calls)) 0L else nrow(calls)
  by_kind = if (n) dplyr::summarise(dplyr::group_by(calls, call), Calls = dplyr::n(), `Tokens in` = sum(tokens_in, na.rm = TRUE),
                                   `From the cache` = sum(tokens_cached, na.rm = TRUE), `Tokens out` = sum(tokens_out, na.rm = TRUE),
                                   Repairs = sum(repair), .groups = "drop")
  cost = if (n && is.numeric(prices$input) && is.numeric(prices$output))
    (sum(calls$tokens_in, na.rm = TRUE) * prices$input + sum(calls$tokens_cached, na.rm = TRUE) * (prices$cached %||% prices$input) +
       sum(calls$tokens_out, na.rm = TRUE) * prices$output) / 1e6
  tagList(
    tags$p(paste0("Model calls this session: ", format_num(n + m), if (m) paste0(", ", format_num(m), " of them the setup chat's (its tokens are not recorded)"),
                  ". ", if (!n) "chaRt made no call of its own." else if (!is.null(cost)) sprintf("chaRt's own calls cost about $%.4f at the profile's prices.", cost)
                  else "No price is set in the profile, so no cost is given.")),
    if (n) chart_report_table(dplyr::rename(by_kind, Call = call)))
}

# The report, written to `file`. shown(id) gives the headline a chart shows and who wrote it; key is the session's pasted key
#   (llm_session_key()), scrubbed from the file should any text have carried it.
chart_report <- function(file, state, shown, key = NULL) {
  cb = state$codebook
  data = state$data
  file_body = if (is.null(cb) || is.null(data)) tags$p("No data file was read.") else
    tags$p(paste0(cb$file, if (is_text1(cb$sheet)) paste0(", sheet ", cb$sheet), ": ", format_num(nrow(data)), " rows and ",
                  format_num(ncol(data)), " columns, read as ", cb$encoding %||% "UTF-8", ". ",
                  if (length(missing_codes(cb))) paste0("Read with ", paste0("'", missing_codes(cb), "'", collapse = ", "), " as missing.")
                  else "No value besides a blank cell or NA was read as missing.",
                  " chaRt applies no weight and no survey design: every chart describes the rows of the file."))
  charts = chart_report_charts(state, shown)
  sections = list(
    list(title = "The file", body = file_body),
    list(title = "The fields", body = chart_report_table(chart_report_fields(state))),
    list(title = "Charts on the canvas", body = if (is.null(charts)) tags$p("No chart is on the canvas.") else chart_report_table(charts)),
    list(title = "Calls and cost", body = chart_report_calls(state)))
  report_html(file, APP_CLASSIFICATION, paste("chaRt report,", format(Sys.time(), "%Y-%m-%d %H:%M")), sections,
              chart_report_log(state), chart_report_limits())
  if (is_text1(key) && nzchar(key)) {
    txt = readLines(file, encoding = "UTF-8", warn = FALSE)
    writeLines(gsub(key, "[key]", txt, fixed = TRUE), file, useBytes = TRUE)
  }
  invisible(file)
}
