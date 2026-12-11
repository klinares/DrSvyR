# report.R: the report, the one download. A shared file: the same bytes in
#   template/ and in every tool (tests/contract.R checks it).
#   One HTML file: the classification above and below everything, what the tool
#   computed in the order the tool declares, the decision log, and the limits
#   from the Methodology page. Drawn on white: a report is paper.
#   Function definitions and constants only.

# sections is a list of list(title, body), body any HTML (htmltools tags or a
#   string, which is escaped). log is state$log. limits is the Methodology
#   page's limits, as tags or text.
report_html <- function(file, classification, title, sections, log, limits) {
  mark = tags$div(style = paste("background:#b40404; color:#fff; text-align:center; font-weight:700;",
                                "letter-spacing:0.08em; padding:4px 0; font-size:12px;"), classification)
  lt = log_table(log)
  log_html = if (!nrow(lt)) tags$p("Nothing was set.") else
    tags$table(style = "border-collapse:collapse; font-size:13px; width:100%;",
               tags$thead(tags$tr(purrr::map(names(lt), function(h)
                 tags$th(style = "text-align:left; border-bottom:1px solid #999; padding:3px 6px;", h)))),
               tags$tbody(purrr::pmap(lt, function(...) tags$tr(purrr::map(list(...), function(v)
                 tags$td(style = "border-bottom:1px solid #ddd; padding:3px 6px;", v))))))
  htmltools::save_html(tags$html(
    tags$head(tags$meta(charset = "utf-8"), tags$title(title)),
    tags$body(style = "font-family: system-ui, 'Segoe UI', Arial, sans-serif; margin:0; color:#111; background:#fff;",
              mark,
              tags$main(style = "max-width: 860px; margin: 2rem auto; padding: 0 1rem;",
                        tags$h1(title),
                        purrr::map(sections, function(s) tagList(tags$h2(s$title), s$body)),
                        tags$h2("Decision log"),
                        tags$p("Every value set: who proposed it, and whether and when the analyst confirmed it."),
                        log_html,
                        tags$h2("Limits"),
                        limits),
              mark)), file)
}
